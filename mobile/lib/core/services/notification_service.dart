import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../config/app_config.dart';
import 'auth_service.dart';

class ModerationNotification {
  final String notificationId;
  final String userId;
  final String type; // FLAGGED_FOR_EDIT | PERMANENTLY_DELETED | LIKE | COMMENT | EXPERT_OPINION | ENDORSEMENT | EXPERT_VERIFIED | COMMENT_LIKE
  final String submissionId;
  final String adminMessage;
  final String postTitle;
  final String postImageUrl;
  final String actorId;
  final String actorName;
  final String actorPhoto;
  final int actorCount;
  final String commentText;
  final String commentId;
  final String expertRole;
  final String verifiedLabel;
  final bool isRead;
  final String timestamp;

  ModerationNotification({
    required this.notificationId,
    required this.userId,
    required this.type,
    required this.submissionId,
    required this.adminMessage,
    required this.postTitle,
    required this.postImageUrl,
    this.actorId = '',
    this.actorName = '',
    this.actorPhoto = '',
    this.actorCount = 1,
    this.commentText = '',
    this.commentId = '',
    this.expertRole = '',
    this.verifiedLabel = '',
    required this.isRead,
    required this.timestamp,
  });

  factory ModerationNotification.fromJson(Map<String, dynamic> json) {
    return ModerationNotification(
      notificationId: json['notification_id'] ?? '',
      userId: json['user_id'] ?? '',
      type: json['type'] ?? '',
      submissionId: json['submission_id'] ?? '',
      adminMessage: json['admin_message'] ?? '',
      postTitle: json['post_title'] ?? 'Plant Post',
      postImageUrl: json['post_image_url'] ?? '',
      actorId: json['actor_id'] ?? '',
      actorName: json['actor_name'] ?? '',
      actorPhoto: json['actor_photo'] ?? '',
      actorCount: (json['actor_count'] is num) ? (json['actor_count'] as num).toInt() : 1,
      commentText: json['comment_text'] ?? '',
      commentId: json['comment_id'] ?? '',
      expertRole: json['expert_role'] ?? '',
      verifiedLabel: json['verified_label'] ?? '',
      isRead: json['is_read'] == true,
      timestamp: json['timestamp']?.toString() ?? '',
    );
  }

  bool get isFlagged => type == 'FLAGGED_FOR_EDIT';
  bool get isDeleted => type == 'PERMANENTLY_DELETED';
  bool get isModeration => isFlagged || isDeleted;
  bool get isLike => type == 'LIKE';
  bool get isComment => type == 'COMMENT';
  bool get isExpertOpinion => type == 'EXPERT_OPINION';
  bool get isEndorsement => type == 'ENDORSEMENT';
  bool get isExpertVerified => type == 'EXPERT_VERIFIED';
  bool get isCommentLike => type == 'COMMENT_LIKE';
  bool get isExpertApplicationApproved => type == 'EXPERT_APPLICATION_APPROVED';
  bool get isExpertApplicationRejected => type == 'EXPERT_APPLICATION_REJECTED';
  bool get isActivity => !isModeration;

  /// Returns user-friendly summary text for activity cards
  String get summaryText {
    final name = actorName.isNotEmpty ? actorName : 'Someone';
    switch (type) {
      case 'LIKE':
        if (actorCount > 2) {
          return '$name and ${actorCount - 1} others liked your post.';
        } else if (actorCount == 2) {
          return '$name and 1 other liked your post.';
        }
        return '$name liked your post.';
      case 'COMMENT':
        return '$name commented on your post.';
      case 'EXPERT_OPINION':
        final role = expertRole.isNotEmpty ? expertRole : 'Expert';
        return '$role $name posted an identification opinion.';
      case 'ENDORSEMENT':
        final role = expertRole.isNotEmpty ? expertRole : 'Expert';
        return '$role $name endorsed your plant identification!';
      case 'EXPERT_VERIFIED':
        return 'An expert verified your plant submission!';
      case 'COMMENT_LIKE':
        return '$name liked your comment.';
      case 'FLAGGED_FOR_EDIT':
        return 'Your post has been flagged by a moderator.';
      case 'PERMANENTLY_DELETED':
        return 'Your post was permanently removed.';
      case 'EXPERT_APPLICATION_APPROVED':
        return 'Congratulations! Your application to become a verified Expert has been approved! You now have Expert privileges.';
      case 'EXPERT_APPLICATION_REJECTED':
        return adminMessage.isNotEmpty
            ? 'Your expert application was not approved: $adminMessage'
            : 'Your application to become an Expert was not approved. Please verify your credentials and feel free to reapply.';
      default:
        return 'New activity on your post.';
    }
  }
}

typedef AppNotification = ModerationNotification;

class NotificationService {
  static const String _baseUrl = AppConfig.apiBaseUrl;

  /// Fetch all moderation & activity notifications for the current user.
  Future<Map<String, dynamic>> getNotifications() async {
    final token = AuthService().idToken;
    if (token == null) return {'notifications': <ModerationNotification>[], 'unread_count': 0};

    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/notifications'),
        headers: {
          'Authorization': token,
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List<dynamic> rawNotifs = data['notifications'] ?? [];
        final notifications = rawNotifs
            .map((json) => ModerationNotification.fromJson(json))
            .toList();
        final unreadCount = data['unread_count'] ?? 0;
        return {'notifications': notifications, 'unread_count': unreadCount};
      } else {
        debugPrint('Error fetching notifications: ${response.statusCode}');
        return {'notifications': <ModerationNotification>[], 'unread_count': 0};
      }
    } catch (e) {
      debugPrint('Error fetching notifications: $e');
      return {'notifications': <ModerationNotification>[], 'unread_count': 0};
    }
  }

  /// Mark a notification as read.
  Future<bool> markAsRead(String notificationId) async {
    final token = AuthService().idToken;
    if (token == null) return false;

    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/notifications/read'),
        headers: {
          'Authorization': token,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'notification_id': notificationId}),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
      return false;
    }
  }

  /// Mark all notifications as read for current user.
  Future<bool> markAllAsRead() async {
    final token = AuthService().idToken;
    if (token == null) return false;

    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/notifications/read-all'),
        headers: {
          'Authorization': token,
          'Content-Type': 'application/json',
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error marking all notifications as read: $e');
      return false;
    }
  }

  /// Permanently dismiss (delete) a notification.
  Future<bool> dismissNotification(String notificationId) async {
    final token = AuthService().idToken;
    if (token == null) return false;

    try {
      final response = await http.delete(
        Uri.parse('$_baseUrl/notifications/$notificationId'),
        headers: {
          'Authorization': token,
          'Content-Type': 'application/json',
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error dismissing notification: $e');
      return false;
    }
  }

  /// Fetch a user's own submission (even if FLAGGED/hidden).
  Future<Map<String, dynamic>?> getOwnSubmission(String submissionId) async {
    final token = AuthService().idToken;
    if (token == null) return null;

    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/submit/$submissionId/mine'),
        headers: {
          'Authorization': token,
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['submission'] as Map<String, dynamic>?;
      }
      return null;
    } catch (e) {
      debugPrint('Error fetching own submission: $e');
      return null;
    }
  }

  /// Edit a submission's notes/location and optionally replace the image.
  /// Restores it to VERIFIED status.
  Future<bool> editSubmission(
    String submissionId,
    String notes,
    String location, {
    double? latitude,
    double? longitude,
    bool? isOutsideNcr,
    XFile? newImage,
  }) async {
    final token = AuthService().idToken;
    if (token == null) return false;

    try {
      final response = await http.put(
        Uri.parse('$_baseUrl/submit/$submissionId/edit'),
        headers: {
          'Authorization': token,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'notes': notes,
          'location': location.isNotEmpty ? location : null,
          'location_latitude': latitude,
          'location_longitude': longitude,
          'is_outside_ncr': isOutsideNcr,
          'replace_image': newImage != null,
        }),
      );

      if (response.statusCode != 200) return false;

      // Upload new image if provided
      if (newImage != null) {
        final data = jsonDecode(response.body);
        final uploadUrl = data['upload_url'] as String?;
        if (uploadUrl != null) {
          final imageResponse = await http.put(
            Uri.parse(uploadUrl),
            headers: {'Content-Type': 'image/jpeg'},
            body: await newImage.readAsBytes(),
          );
          if (imageResponse.statusCode != 200) return false;
        }
      }

      return true;
    } catch (e) {
      debugPrint('Error editing submission: $e');
      return false;
    }
  }
}
