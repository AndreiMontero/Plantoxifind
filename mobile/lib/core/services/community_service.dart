import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'auth_service.dart' as import_auth;
import '../config/app_config.dart';
import 'submission_service.dart';

class Post {
  final String id;
  final String userId;
  final String imageUrl;
  final List<String> imageUrls;
  final String notes; // Question/description
  final String location;
  final double? latitude;
  final double? longitude;
  final bool isOutsideNcr;
  final DateTime timestamp;
  final String status; // PENDING, CANDIDATE, VERIFIED, REJECTED
  final String? finalLabel; // Plant name from consensus
  final bool isInTrainingBatch;
  final int verificationApprovals;
  final int verificationRejections;
  final List<String> verificationVoters;
  final String postType; // QUESTION or EDUCATIONAL
  final String? title; // Title for EDUCATIONAL posts
  final int likesCount;
  final String? tipStatus;
  final int expertTipEndorsements;
  final List<String> expertTipEndorsedBy;
  final Map<String, dynamic>? aiInsight;

  Post({
    required this.id,
    required this.userId,
    required this.imageUrl,
    this.imageUrls = const [],
    required this.notes,
    required this.location,
    this.latitude,
    this.longitude,
    this.isOutsideNcr = false,
    required this.timestamp,
    required this.status,
    this.finalLabel,
    this.isInTrainingBatch = false,
    this.verificationApprovals = 0,
    this.verificationRejections = 0,
    this.verificationVoters = const [],
    this.userName,
    this.userPhotoUrl,
    this.userRole,
    this.postType = 'QUESTION',
    this.title,
    this.likesCount = 0,
    this.tipStatus,
    this.expertTipEndorsements = 0,
    this.expertTipEndorsedBy = const [],
    this.aiInsight,
  });

  final String? userName;
  final String? userPhotoUrl;
  final String? userRole;

  factory Post.fromJson(Map<String, dynamic> json) {
    return Post(
      id: json['submission_id'] ?? '',
      userId: json['user_id'] ?? '',
      imageUrl: json['image_url'] ?? '',
      imageUrls:
          (json['image_urls'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          (json['image_url'] != null ? [json['image_url']] : []),
      notes: json['notes'] ?? '',
      location: json['location'] ?? '',
      latitude: (json['location_latitude'] as num?)?.toDouble(),
      longitude: (json['location_longitude'] as num?)?.toDouble(),
      isOutsideNcr: json['is_outside_ncr'] ?? false,
      timestamp: DateTime.parse(
        json['timestamp'] ?? DateTime.now().toIso8601String(),
      ),
      status: json['status'] ?? 'PENDING',
      finalLabel: json['final_label'],
      isInTrainingBatch: json['is_in_training_batch'] ?? false,
      verificationApprovals: json['verification_approvals'] ?? 0,
      verificationRejections: json['verification_rejections'] ?? 0,
      verificationVoters:
          (json['verification_voters'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      userName: json['user_name'],
      userPhotoUrl: json['user_photo'],
      userRole: json['user_role'],
      postType: json['post_type'] ?? 'QUESTION',
      title: json['title'],
      likesCount: json['likes_count'] ?? 0,
      tipStatus: json['tip_status'],
      expertTipEndorsements: json['expert_tip_endorsements'] ?? 0,
      expertTipEndorsedBy:
          (json['expert_tip_endorsed_by'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      aiInsight: json['ai_insight'] is Map ? (json['ai_insight'] as Map).cast<String, dynamic>() : null,
    );
  }
}

class Comment {
  final String id;
  final String submissionId;
  final String expertName;
  final String? expertPhotoUrl;
  final String? expertRole;
  final String? expertId;
  final String text;
  final String? proposedLabel;
  final String commentType;
  final int endorsements;
  final List<String> endorsedBy;
  final int likesCount;
  final DateTime timestamp;

  Comment({
    required this.id,
    required this.submissionId,
    required this.expertName,
    this.expertPhotoUrl,
    this.expertRole,
    this.expertId,
    required this.text,
    this.proposedLabel,
    this.commentType = 'COMMUNITY',
    required this.endorsements,
    this.endorsedBy = const [],
    this.likesCount = 0,
    required this.timestamp,
  });

  bool hasEndorsed(String userId) => endorsedBy.contains(userId);
  bool get isExpertOpinion => commentType == 'EXPERT_OPINION';

  factory Comment.fromJson(Map<String, dynamic> json) {
    return Comment(
      id: json['comment_id'] ?? '',
      submissionId: json['submission_id'] ?? '',
      expertName: json['expert_name'] ?? 'Anonymous',
      expertPhotoUrl: json['expert_photo'],
      expertRole: json['expert_role'],
      expertId: json['user_id'],
      text: json['comment_text'] ?? '',
      proposedLabel: json['proposed_label'],
      commentType: json['comment_type'] ?? 'EXPERT_OPINION',
      endorsements: json['endorsements'] ?? 0,
      endorsedBy:
          (json['endorsed_by'] as List?)?.map((e) => e.toString()).toList() ??
          [],
      likesCount: json['likes_count'] ?? 0,
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        int.parse(json['timestamp'] ?? '0') * 1000,
      ),
    );
  }
}

/// Holds a page of posts and the cursor for the next page.
class PostsPage {
  final List<Post> posts;
  final String? nextCursor;

  PostsPage({required this.posts, required this.nextCursor});
}

class CommunityService {
  static const String _baseUrl = AppConfig.apiBaseUrl;

  /// Returns headers with Authorization token for protected endpoints.
  Map<String, String> _authHeaders({String contentType = 'application/json'}) {
    return {
      'Content-Type': contentType,
      'Authorization': import_auth.AuthService().idToken ?? '',
    };
  }

  // Get authenticated user's own posts via /user/posts (UserTimestampIndex GSI)
  Future<List<Post>> getUserPosts() async {
    List<Post> allPosts = [];
    String? cursor;

    do {
      final queryParams = <String, String>{'limit': '50'};
      if (cursor != null) queryParams['cursor'] = cursor;

      final url = Uri.parse(
        '$_baseUrl/user/posts',
      ).replace(queryParameters: queryParams);

      try {
        final response = await http.get(url, headers: _authHeaders());

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final List submissions = data['submissions'] ?? [];
          allPosts.addAll(submissions.map((json) => Post.fromJson(json)));
          cursor = data['next_cursor'];
        } else {
          debugPrint('Failed to fetch user posts: ${response.body}');
          break;
        }
      } catch (e) {
        debugPrint('Error fetching user posts: $e');
        break;
      }
    } while (cursor != null);

    return allPosts;
  }

  // Get posts with cursor-based pagination (used by community feed)
  Future<PostsPage> getPostsPaginated({
    int limit = 20,
    String? cursor,
    String? type,
  }) async {
    final queryParams = <String, String>{'limit': limit.toString()};
    if (cursor != null) queryParams['cursor'] = cursor;
    if (type != null) queryParams['type'] = type;

    final url = Uri.parse(
      '$_baseUrl/expert/submissions',
    ).replace(queryParameters: queryParams);

    try {
      final response = await http.get(url, headers: _authHeaders());

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List submissions = data['submissions'] ?? [];
        final posts = submissions.map((json) => Post.fromJson(json)).toList();
        return PostsPage(posts: posts, nextCursor: data['next_cursor']);
      } else {
        debugPrint('Failed to fetch posts: ${response.body}');
        return PostsPage(posts: [], nextCursor: null);
      }
    } catch (e) {
      debugPrint('Error fetching posts: $e');
      return PostsPage(posts: [], nextCursor: null);
    }
  }

  // Create a new post (submission) - Delegates to SubmissionService
  Future<bool> createPost({
    required String userId,
    required List<XFile> images,
    required String question,
    required String location,
    double? latitude,
    double? longitude,
    bool? isOutsideNcr,
    String? userName,
    String? userPhotoUrl,
    String postType = 'QUESTION',
    String? title,
    String? predictedSpecies,
    double? predictedConfidence,
  }) async {
    return SubmissionService().submitPlant(
      userId: userId,
      notes: question,
      location: location,
      latitude: latitude,
      longitude: longitude,
      isOutsideNcr: isOutsideNcr,
      imageCount: images.length,
      imageFiles: images,
      userName: userName,
      userPhotoUrl: userPhotoUrl,
      postType: postType,
      title: title,
      predictedSpecies: predictedSpecies,
      predictedConfidence: predictedConfidence,
    );
  }

  // Get comments for a specific submission
  Future<List<Comment>> getComments(String submissionId) async {
    final url = Uri.parse('$_baseUrl/comments/$submissionId');

    try {
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List comments = data['comments'] ?? [];
        return comments.map((json) => Comment.fromJson(json)).toList();
      } else {
        debugPrint('Failed to fetch comments: ${response.body}');
        return [];
      }
    } catch (e) {
      debugPrint('Error fetching comments: $e');
      return [];
    }
  }

  // Add a discussion comment. Experts/Admins may attach a proposed label.
  Future<bool> addComment({
    required String submissionId,
    required String expertName,
    required String commentText,
    String? proposedLabel,
    String commentType = 'COMMUNITY',
  }) async {
    final url = Uri.parse('$_baseUrl/comments');

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': import_auth.AuthService().idToken ?? '',
        },
        body: jsonEncode({
          'submission_id': submissionId,
          'expert_name': expertName,
          'comment_text': commentText,
          'proposed_label': proposedLabel,
          'comment_type': commentType,
        }),
      );

      if (response.statusCode == 200) {
        return true;
      } else {
        debugPrint('Failed to add comment: ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('Error adding comment: $e');
      return false;
    }
  }

  Future<void> reportSubmission(
    String submissionId,
    String reporterId,
    String reason,
  ) async {
    final url = Uri.parse('$_baseUrl/report');
    try {
      final response = await http.post(
        url,
        headers: _authHeaders(),
        body: jsonEncode({
          'submission_id': submissionId,
          'reporter_id': reporterId,
          'reason': reason,
        }),
      );

      if (response.statusCode == 409) {
        throw Exception('You have already reported this post.');
      }
      if (response.statusCode != 200) {
        throw Exception('Failed to report submission: ${response.statusCode}');
      }
    } catch (e) {
      if (e is Exception &&
          e.toString().contains('You have already reported')) {
        rethrow;
      }
      throw Exception('Error reporting submission: $e');
    }
  }

  Future<void> reportComment(String commentId, String reason) async {
    final url = Uri.parse('$_baseUrl/comment/$commentId/report');
    try {
      final response = await http.post(
        url,
        headers: _authHeaders(),
        body: jsonEncode({'reason': reason}),
      );

      if (response.statusCode == 409) {
        throw Exception('You have already reported this comment.');
      }
      if (response.statusCode != 200) {
        throw Exception('Failed to report comment: ${response.statusCode}');
      }
    } catch (e) {
      if (e is Exception && e.toString().contains('already reported')) {
        rethrow;
      }
      throw Exception('Error reporting comment: $e');
    }
  }

  // Endorse a comment (Expert only)
  Future<Map<String, dynamic>> endorseComment({
    required String commentId,
    required String submissionId,
  }) async {
    final url = Uri.parse('$_baseUrl/comments/endorse');

    try {
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': import_auth.AuthService().idToken ?? '',
        },
        body: jsonEncode({
          'comment_id': commentId,
          'submission_id': submissionId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'success': true,
          'message': data['message'],
          'endorsements': data['endorsements'],
        };
      } else {
        debugPrint('Failed to endorse comment: ${response.body}');
        return {'success': false, 'message': 'Failed to endorse'};
      }
    } catch (e) {
      debugPrint('Error endorsing comment: $e');
      return {'success': false, 'message': 'Error: $e'};
    }
  }

  Future<bool> interactComment(String commentId, String action) async {
    final url = Uri.parse('$_baseUrl/comment/$commentId/interact');
    try {
      final response = await http.post(
        url,
        headers: _authHeaders(),
        body: jsonEncode({'action': action}),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error interacting with comment: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>> endorseTip(String submissionId) async {
    final url = Uri.parse('$_baseUrl/tips/$submissionId/endorse');
    try {
      final response = await http.post(url, headers: _authHeaders());
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {'success': true, ...data};
      }

      final data = jsonDecode(response.body);
      return {
        'success': false,
        'message': data['error'] ?? 'Failed to endorse tip',
      };
    } catch (e) {
      debugPrint('Error endorsing tip: $e');
      return {'success': false, 'message': 'Error: $e'};
    }
  }

  // Get verification candidates (Expert only)
  Future<List<Post>> getVerificationCandidates() async {
    final url = Uri.parse('$_baseUrl/expert/verification/candidates');

    try {
      final response = await http.get(
        url,
        headers: {'Authorization': import_auth.AuthService().idToken ?? ''},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List candidates = data['candidates'] ?? [];
        return candidates.map((json) => Post.fromJson(json)).toList();
      } else {
        debugPrint('Failed to fetch candidates: ${response.body}');
        return [];
      }
    } catch (e) {
      debugPrint('Error fetching candidates: $e');
      return [];
    }
  }

  // Approve a candidate (Expert only)
  Future<bool> approveCandidate(String submissionId) async {
    final url = Uri.parse('$_baseUrl/expert/verification/approve');

    try {
      final response = await http.post(
        url,
        headers: _authHeaders(),
        body: jsonEncode({'submission_id': submissionId}),
      );

      if (response.statusCode == 200) {
        return true;
      } else {
        debugPrint('Failed to approve candidate: ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('Error approving candidate: $e');
      return false;
    }
  }

  // Reject a candidate (Expert only)
  Future<bool> rejectCandidate(String submissionId) async {
    final url = Uri.parse('$_baseUrl/expert/verification/reject');

    try {
      final response = await http.post(
        url,
        headers: _authHeaders(),
        body: jsonEncode({'submission_id': submissionId}),
      );

      if (response.statusCode == 200) {
        return true;
      } else {
        debugPrint('Failed to reject candidate: ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('Error rejecting candidate: $e');
      return false;
    }
  }

  // Delete a submission (Admin only)
  Future<bool> deleteSubmission(String submissionId) async {
    final url = Uri.parse('$_baseUrl/submit/$submissionId');

    try {
      final response = await http.delete(url, headers: _authHeaders());

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error deleting submission: $e');
      return false;
    }
  }

  // Delete a comment (Admin only)
  Future<bool> deleteComment(String commentId) async {
    final url = Uri.parse('$_baseUrl/admin/comments/$commentId');

    try {
      final response = await http.delete(url, headers: _authHeaders());

      if (response.statusCode == 200) {
        return true;
      } else {
        debugPrint('Failed to delete comment: ${response.body}');
        return false;
      }
    } catch (e) {
      debugPrint('Error deleting comment: $e');
      return false;
    }
  }

  // Post Interactions

  /// Like or unlike a post
  Future<bool> interactPost(String submissionId, String action) async {
    final url = Uri.parse('$_baseUrl/submit/$submissionId/interact');
    try {
      final response = await http.post(
        url,
        headers: _authHeaders(),
        body: jsonEncode({'action': action}),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Error interacting with post: $e');
      return false;
    }
  }

  /// Fetch the current user's liked and favorited post IDs
  Future<Map<String, Set<String>>> getUserInteractions() async {
    final url = Uri.parse('$_baseUrl/user/interactions');
    try {
      final response = await http.get(url, headers: _authHeaders());
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'liked':
              (data['liked'] as List?)?.map((e) => e.toString()).toSet() ?? {},
          'favorited':
              (data['favorited'] as List?)?.map((e) => e.toString()).toSet() ??
              {},
          'liked_comments':
              (data['liked_comments'] as List?)
                  ?.map((e) => e.toString())
                  .toSet() ??
              {},
        };
      }
    } catch (e) {
      debugPrint('Error fetching interactions: $e');
    }
    return {'liked': {}, 'favorited': {}, 'liked_comments': {}};
  }

  /// Fetch full post data for all user's favorites
  Future<List<Post>> getUserFavorites() async {
    final url = Uri.parse('$_baseUrl/user/favorites');
    try {
      final response = await http.get(url, headers: _authHeaders());
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List submissions = data['submissions'] ?? [];
        return submissions.map((json) => Post.fromJson(json)).toList();
      }
    } catch (e) {
      debugPrint('Error fetching favorites: $e');
    }
    return [];
  }

  // Community Search
  Future<List<Post>> searchPosts(String query) async {
    final url = Uri.parse(
      '$_baseUrl/api/community/search',
    ).replace(queryParameters: {'q': query});
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List submissions = data['submissions'] ?? [];
        return submissions.map((json) => Post.fromJson(json)).toList();
      }
    } catch (e) {
      debugPrint('Error searching posts: $e');
    }
    return [];
  }

  // User Search
  Future<List<PublicUser>> searchUsers(String query) async {
    final url = Uri.parse(
      '$_baseUrl/api/users/search',
    ).replace(queryParameters: {'q': query});
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final List users = data['users'] ?? [];
        return users.map((json) => PublicUser.fromJson(json)).toList();
      }
    } catch (e) {
      debugPrint('Error searching users: $e');
    }
    return [];
  }

  // Public Profile
  Future<PublicProfile?> getUserProfile(String userId) async {
    final url = Uri.parse('$_baseUrl/api/users/$userId');
    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return PublicProfile.fromJson(data);
      }
    } catch (e) {
      debugPrint('Error fetching user profile: $e');
    }
    return null;
  }
}

// Public User Model (for search results)
class PublicUser {
  final String userId;
  final String name;
  final String username;
  final String? profilePictureUrl;
  final String bio;
  final bool isExpert;

  PublicUser({
    required this.userId,
    required this.name,
    required this.username,
    this.profilePictureUrl,
    required this.bio,
    required this.isExpert,
  });

  factory PublicUser.fromJson(Map<String, dynamic> json) {
    return PublicUser(
      userId: json['user_id'] ?? '',
      name: json['name'] ?? 'Unknown',
      username: json['username'] ?? '',
      profilePictureUrl: json['profile_picture_url'],
      bio: json['bio'] ?? '',
      isExpert: json['is_expert'] ?? false,
    );
  }
}

// Public Profile Model (full profile + posts)
class PublicProfile {
  final PublicUser user;
  final List<Post> posts;
  final List<Post> likedPosts;
  final int postsCount;
  final int likesReceived;

  PublicProfile({
    required this.user,
    required this.posts,
    required this.likedPosts,
    required this.postsCount,
    required this.likesReceived,
  });

  factory PublicProfile.fromJson(Map<String, dynamic> json) {
    final profileJson = json['profile'] ?? {};
    final stats = json['stats'] ?? {};
    return PublicProfile(
      user: PublicUser.fromJson(profileJson),
      posts: (json['posts'] as List? ?? [])
          .map((p) => Post.fromJson(p))
          .toList(),
      likedPosts: (json['liked_posts'] as List? ?? [])
          .map((p) => Post.fromJson(p))
          .toList(),
      postsCount: stats['posts_count'] ?? 0,
      likesReceived: stats['likes_received'] ?? 0,
    );
  }
}
