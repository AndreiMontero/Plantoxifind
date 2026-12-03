import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'auth_service.dart';
import '../config/app_config.dart';

class SubmissionService {
  // AWS API Gateway URL
  static const String _baseUrl = AppConfig.apiBaseUrl;

  Future<bool> submitPlant({
    required String userId,
    required String notes,
    required String location,
    double? latitude,
    double? longitude,
    bool? isOutsideNcr,
    required int imageCount,
    required List<XFile> imageFiles,
    String? userName,
    String? userPhotoUrl,
    String postType = 'QUESTION',
    String? title,
    String? predictedSpecies,
    double? predictedConfidence,
  }) async {
    final url = Uri.parse('$_baseUrl/submit');

    // 0. Generate lightweight preview for server-side AI moderation
    String? previewBase64;
    if (imageFiles.isNotEmpty) {
      try {
        final rawBytes = await imageFiles.first.readAsBytes();
        final image = img.decodeImage(rawBytes);
        if (image != null) {
          const int maxDim = 512;
          img.Image resized;
          if (image.width > image.height && image.width > maxDim) {
            resized = img.copyResize(image, width: maxDim);
          } else if (image.height > maxDim) {
            resized = img.copyResize(image, height: maxDim);
          } else {
            resized = image;
          }
          final compressedBytes = img.encodeJpg(resized, quality: 75);
          previewBase64 = base64Encode(compressedBytes);
        } else {
          previewBase64 = base64Encode(rawBytes);
        }
      } catch (e) {
        debugPrint('Error generating preview for AI moderation: $e');
      }
    }

    try {
      // 1. Submit Metadata & AI Moderation Check
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': AuthService().idToken ?? '',
        },
        body: jsonEncode({
          'user_id': userId,
          'notes': notes,
          'location': location,
          'location_latitude': latitude,
          'location_longitude': longitude,
          'is_outside_ncr': isOutsideNcr,
          'image_count': imageCount,
          'user_name': userName ?? 'Unknown User',
          'user_photo': userPhotoUrl,
          'post_type': postType,
          if (title != null) 'title': title,
          if (previewBase64 != null) 'image_preview': previewBase64,
          if (predictedSpecies != null) 'predicted_species': predictedSpecies,
          if (predictedConfidence != null) 'predicted_confidence': predictedConfidence,
        }),
      );

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final List<dynamic>? uploadUrls = data['upload_urls'];
        final String? singleUploadUrl = data['upload_url']; // Fallback for old API

        // 2. Upload Images to S3
        if (uploadUrls != null && uploadUrls.isNotEmpty) {
          for (int i = 0; i < uploadUrls.length; i++) {
            if (i < imageFiles.length) {
              final imageResponse = await http.put(
                Uri.parse(uploadUrls[i]),
                headers: {'Content-Type': 'image/jpeg'},
                body: await imageFiles[i].readAsBytes(),
              );
              if (imageResponse.statusCode != 200) {
                debugPrint('Failed to upload image $i to S3: ${imageResponse.body}');
                return false;
              }
            }
          }
        } else if (singleUploadUrl != null && imageFiles.isNotEmpty) {
          final imageResponse = await http.put(
            Uri.parse(singleUploadUrl),
            headers: {'Content-Type': 'image/jpeg'},
            body: await imageFiles.first.readAsBytes(),
          );
          if (imageResponse.statusCode != 200) {
            debugPrint('Failed to upload image to S3: ${imageResponse.body}');
            return false;
          }
        }
        return true;
      } else {
        String errorMsg = 'Failed to post';
        try {
          final data = jsonDecode(response.body);
          if (data is Map && data['error'] != null) {
            errorMsg = data['error'].toString();
          }
        } catch (_) {}
        debugPrint('Submission failed: ${response.body}');
        throw Exception(errorMsg);
      }
    } catch (e) {
      debugPrint('Error submitting plant: $e');
      rethrow;
    }
  }
}
