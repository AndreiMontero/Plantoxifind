import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'auth_service.dart';
import '../config/app_config.dart';

class ProfileService {
  static const String _baseUrl = AppConfig.apiBaseUrl;

  final AuthService _authService = AuthService();

  Future<void> updateProfile({
    required String name,
    required String username,
    String? bio,
    String? profilePictureUrl,
  }) async {
    final user = _authService.currentUser;
    if (user == null) throw Exception('User not authenticated');

    final response = await http.post(
      Uri.parse('$_baseUrl/api/profile/update'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': _authService.idToken ?? '',
      },
      body: jsonEncode({
        'user_id': user.id,
        'name': name,
        'username': username,
        'bio': bio,
        'profile_picture_url': profilePictureUrl,
      }),
    );

    if (response.statusCode != 200) {
      final error =
          jsonDecode(response.body)['error'] ?? 'Failed to update profile';
      throw Exception(error);
    }

    // Update local user state if needed (handled by AuthService update)
  }

  Future<String> uploadProfilePicture(XFile imageFile) async {
    final user = _authService.currentUser;
    if (user == null) throw Exception('User not authenticated');

    final fileName = imageFile.path.split('/').last;
    var fileExtension = fileName.split('.').last.toLowerCase();
    const allowedExtensions = ['jpg', 'jpeg', 'png', 'webp'];

    if (!allowedExtensions.contains(fileExtension)) {
      debugPrint('Unknown file extension: $fileExtension. Defaulting to jpg.');
      fileExtension = 'jpg';
    }

    // 1. Get presigned URL
    final urlResponse = await http.get(
      Uri.parse(
        '$_baseUrl/api/profile/upload-url?user_id=${user.id}&file_type=$fileExtension',
      ),
      headers: {'Authorization': _authService.idToken ?? ''},
    );

    if (urlResponse.statusCode != 200) {
      throw Exception(
        'Failed to get upload URL: ${urlResponse.statusCode} - ${urlResponse.body}',
      );
    }

    final data = jsonDecode(urlResponse.body);
    final uploadUrl = data['upload_url'];
    final publicUrl = data['public_url'];

    // 2. Upload to S3
    final uploadResponse = await http.put(
      Uri.parse(uploadUrl),
      body: await imageFile.readAsBytes(),
      headers: {'Content-Type': 'image/$fileExtension'},
    );

    if (uploadResponse.statusCode != 200) {
      throw Exception('Failed to upload image to S3');
    }

    return publicUrl;
  }
}
