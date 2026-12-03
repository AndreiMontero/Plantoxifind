import 'dart:convert';
import 'dart:developer' as developer;
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import 'auth_service.dart';

class VerificationService {
  static const String _baseUrl = AppConfig.apiBaseUrl;

  Future<void> submitVerificationRequest({
    required String fullName,
    required String prcIdNumber,
    required String profession,
    required XFile prcIdImage,
  }) async {
    final idToken = AuthService().idToken;

    if (idToken == null) {
      throw Exception('User not authenticated');
    }

    try {
      // 1. Encode Image to Base64
      final prcBytes = await prcIdImage.readAsBytes();

      final base64PrcImage = base64Encode(prcBytes);
      if (base64PrcImage.isEmpty) {
        throw Exception('Image encoding failed');
      }

      // 2. Prepare Body
      final body = jsonEncode({
        'full_name': fullName,
        'prc_id_number': prcIdNumber,
        'profession': profession,
        'prc_id_image': base64PrcImage,
      });

      // 3. Send Request
      final response = await http.post(
        Uri.parse('$_baseUrl/expert/verification/submit'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': idToken, // Cognito ID Token
        },
        body: body,
      );

      // 4. Handle Response
      if (response.statusCode == 201) {
        developer.log(
          'Verification submitted successfully: ${response.body}',
          name: 'VerificationService',
        );
      } else {
        developer.log(
          'Failed to submit verification: ${response.body}',
          name: 'VerificationService',
        );
        throw Exception(
          'Failed to submit: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      developer.log(
        'Error submitting verification: $e',
        name: 'VerificationService',
      );
      rethrow;
    }
  }
}
