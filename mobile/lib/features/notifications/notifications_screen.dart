import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/community_service.dart';
import '../community/edit_post_screen.dart';
import '../community/post_details_screen.dart';
import '../auth/login_screen.dart';
import '../auth/signup_screen.dart';

enum NotificationFilter { all, activity, moderation }

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final NotificationService _notificationService = NotificationService();
  final CommunityService _communityService = CommunityService();
  List<ModerationNotification> _notifications = [];
  bool _loading = true;
  NotificationFilter _selectedFilter = NotificationFilter.all;

  @override
  void initState() {
    super.initState();
    _fetchNotifications();
  }

  Future<void> _fetchNotifications() async {
    setState(() => _loading = true);
    final result = await _notificationService.getNotifications();
    if (mounted) {
      setState(() {
        _notifications =
            result['notifications'] as List<ModerationNotification>;
        _loading = false;
      });
    }
  }

  Future<void> _markAllAsRead() async {
    final success = await _notificationService.markAllAsRead();
    if (success && mounted) {
      setState(() {
        _notifications = _notifications.map((n) {
          return ModerationNotification(
            notificationId: n.notificationId,
            userId: n.userId,
            type: n.type,
            submissionId: n.submissionId,
            adminMessage: n.adminMessage,
            postTitle: n.postTitle,
            postImageUrl: n.postImageUrl,
            actorId: n.actorId,
            actorName: n.actorName,
            actorPhoto: n.actorPhoto,
            actorCount: n.actorCount,
            commentText: n.commentText,
            commentId: n.commentId,
            expertRole: n.expertRole,
            verifiedLabel: n.verifiedLabel,
            isRead: true,
            timestamp: n.timestamp,
          );
        }).toList();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All notifications marked as read.'),
          backgroundColor: SoftModernTheme.forestGreen,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _dismiss(ModerationNotification notif) async {
    final success = await _notificationService.dismissNotification(
      notif.notificationId,
    );
    if (success && mounted) {
      setState(() => _notifications.remove(notif));
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to dismiss notification.'),
          backgroundColor: SoftModernTheme.dangerRed,
        ),
      );
    }
  }

  Future<void> _clearMissingPostNotification(
    ModerationNotification notif,
  ) async {
    await _notificationService.dismissNotification(notif.notificationId);
    if (!mounted) return;
    setState(
      () => _notifications.removeWhere(
        (item) => item.notificationId == notif.notificationId,
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'This post no longer exists. The notification was removed.',
        ),
        backgroundColor: SoftModernTheme.forestGreen,
      ),
    );
  }

  Future<void> _markAsRead(ModerationNotification notif) async {
    if (notif.isRead) return;
    final success = await _notificationService.markAsRead(notif.notificationId);
    if (success && mounted) {
      setState(() {
        final index = _notifications.indexOf(notif);
        if (index != -1) {
          _notifications[index] = ModerationNotification(
            notificationId: notif.notificationId,
            userId: notif.userId,
            type: notif.type,
            submissionId: notif.submissionId,
            adminMessage: notif.adminMessage,
            postTitle: notif.postTitle,
            postImageUrl: notif.postImageUrl,
            actorId: notif.actorId,
            actorName: notif.actorName,
            actorPhoto: notif.actorPhoto,
            actorCount: notif.actorCount,
            commentText: notif.commentText,
            commentId: notif.commentId,
            expertRole: notif.expertRole,
            verifiedLabel: notif.verifiedLabel,
            isRead: true,
            timestamp: notif.timestamp,
          );
        }
      });
    }
  }

  Future<void> _onTapActivityNotification(ModerationNotification notif) async {
    _markAsRead(notif);

    if (notif.submissionId.isEmpty) return;

    // Fetch submission details to view post
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    final submissionData = await _notificationService.getOwnSubmission(
      notif.submissionId,
    );

    if (!mounted) return;
    Navigator.pop(context); // Dismiss loading dialog

    if (submissionData == null) {
      await _clearMissingPostNotification(notif);
      return;
    }

    try {
      final post = Post.fromJson(submissionData);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PostDetailsScreen(post: post)),
      );
    } catch (e) {
      debugPrint('Error parsing post for notification: $e');
    }
  }

  String _formatTimestamp(String timestamp) {
    try {
      final intSec = int.tryParse(timestamp);
      final dt = intSec != null
          ? DateTime.fromMillisecondsSinceEpoch(intSec * 1000)
          : DateTime.parse(timestamp);
      final now = DateTime.now();
      final diff = now.difference(dt);

      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.month}/${dt.day}/${dt.year}';
    } catch (_) {
      return timestamp;
    }
  }

  List<ModerationNotification> get _filteredNotifications {
    switch (_selectedFilter) {
      case NotificationFilter.activity:
        return _notifications.where((n) => n.isActivity).toList();
      case NotificationFilter.moderation:
        return _notifications.where((n) => n.isModeration).toList();
      case NotificationFilter.all:
        return _notifications;
    }
  }

  int get _unreadCount => _notifications.where((n) => !n.isRead).length;

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = AuthService().isAuthenticated;

    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      appBar: AppBar(
        title: Text('Notifications', style: SoftModernTheme.display(fontSize: 22)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (isLoggedIn && _unreadCount > 0)
            IconButton(
              icon: const Icon(Icons.done_all, color: SoftModernTheme.forestGreen),
              tooltip: 'Mark all as read',
              onPressed: _markAllAsRead,
            ),
        ],
      ),
      body: !isLoggedIn
          ? _buildLoginPrompt()
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  children: [
                    _buildFilterTabs(),
                    Expanded(
                      child: _loading
                          ? const Center(child: CircularProgressIndicator())
                          : _filteredNotifications.isEmpty
                          ? _buildEmptyState()
                          : RefreshIndicator(
                              onRefresh: _fetchNotifications,
                              child: ListView.builder(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                itemCount: _filteredNotifications.length,
                                itemBuilder: (context, index) {
                                  final notif = _filteredNotifications[index];
                                  if (notif.isActivity) {
                                    return _buildActivityCard(notif);
                                  }
                                  return _buildModerationCard(notif);
                                },
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildFilterTabs() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: SoftModernTheme.textMuted.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        children: [
          _buildFilterButton('All', NotificationFilter.all),
          _buildFilterButton('Activity', NotificationFilter.activity),
          _buildFilterButton('Moderation', NotificationFilter.moderation),
        ],
      ),
    );
  }

  Widget _buildFilterButton(String label, NotificationFilter filter) {
    final isSelected = _selectedFilter == filter;
    int count = 0;
    if (filter == NotificationFilter.all) {
      count = _notifications.length;
    } else if (filter == NotificationFilter.activity) {
      count = _notifications.where((n) => n.isActivity).length;
    } else {
      count = _notifications.where((n) => n.isModeration).length;
    }

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedFilter = filter),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? SoftModernTheme.forestGreen : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? Colors.white : SoftModernTheme.textDark,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.25)
                        : SoftModernTheme.textMuted.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? Colors.white : SoftModernTheme.textMuted,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActivityCard(ModerationNotification notif) {
    IconData actionIcon = Icons.notifications;
    Color actionColor = SoftModernTheme.forestGreen;

    if (notif.isLike || notif.isCommentLike) {
      actionIcon = Icons.favorite;
      actionColor = Colors.redAccent;
    } else if (notif.isComment) {
      actionIcon = Icons.chat_bubble_outline;
      actionColor = Colors.blue;
    } else if (notif.isExpertOpinion) {
      actionIcon = Icons.science;
      actionColor = Colors.teal;
    } else if (notif.isEndorsement) {
      actionIcon = Icons.verified;
      actionColor = Colors.amber.shade800;
    } else if (notif.isExpertVerified) {
      actionIcon = Icons.check_circle;
      actionColor = SoftModernTheme.forestGreen;
    } else if (notif.isExpertApplicationApproved) {
      actionIcon = Icons.workspace_premium_rounded;
      actionColor = SoftModernTheme.forestGreen;
    } else if (notif.isExpertApplicationRejected) {
      actionIcon = Icons.cancel_outlined;
      actionColor = SoftModernTheme.dangerRed;
    }

    return Dismissible(
      key: Key(notif.notificationId),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _dismiss(notif),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: SoftModernTheme.dangerRed.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_outline, color: SoftModernTheme.dangerRed),
      ),
      child: GestureDetector(
        onTap: () => _onTapActivityNotification(notif),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: notif.isRead ? Colors.white : const Color(0xFFF2F8F4),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: notif.isRead
                  ? SoftModernTheme.textMuted.withValues(alpha: 0.15)
                  : SoftModernTheme.forestGreen.withValues(alpha: 0.3),
              width: notif.isRead ? 1 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar + Badge
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
                    backgroundImage: notif.actorPhoto.isNotEmpty
                        ? CachedNetworkImageProvider(notif.actorPhoto)
                        : null,
                    child: notif.actorPhoto.isEmpty
                        ? Text(
                            notif.actorName.isNotEmpty
                                ? notif.actorName[0].toUpperCase()
                                : 'P',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: SoftModernTheme.forestGreen,
                            ),
                          )
                        : null,
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: actionColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Icon(actionIcon, size: 10, color: Colors.white),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),

              // Notification content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 13,
                          color: SoftModernTheme.textDark,
                          height: 1.35,
                        ),
                        children: [
                          TextSpan(
                            text: notif.summaryText,
                            style: TextStyle(
                              fontWeight:
                                  notif.isRead ? FontWeight.normal : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (notif.commentText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        '"${notif.commentText}"',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: SoftModernTheme.textMuted,
                        ),
                      ),
                    ],
                    if (notif.verifiedLabel.isNotEmpty && notif.isExpertVerified) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: SoftModernTheme.forestGreen.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Verified: ${notif.verifiedLabel}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: SoftModernTheme.forestGreen,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      _formatTimestamp(notif.timestamp),
                      style: TextStyle(
                        fontSize: 11,
                        color: SoftModernTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),

              // Post Thumbnail (if available)
              if (notif.postImageUrl.isNotEmpty) ...[
                const SizedBox(width: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(
                    imageUrl: notif.postImageUrl,
                    width: 44,
                    height: 44,
                    fit: BoxFit.cover,
                    errorWidget: (context, url, error) => const SizedBox.shrink(),
                  ),
                ),
              ],

              if (!notif.isRead) ...[
                const SizedBox(width: 8),
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 6),
                  decoration: const BoxDecoration(
                    color: SoftModernTheme.forestGreen,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModerationCard(ModerationNotification notif) {
    final isFlagged = notif.isFlagged;
    final accentColor =
        isFlagged ? SoftModernTheme.cautionText : SoftModernTheme.dangerRed;

    return GestureDetector(
      onTap: () => _markAsRead(notif),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: notif.isRead
                ? SoftModernTheme.textMuted.withValues(alpha: 0.25)
                : accentColor.withValues(alpha: 0.4),
            width: notif.isRead ? 1 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: notif.isRead
                  ? Colors.black.withValues(alpha: 0.03)
                  : accentColor.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.06),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      isFlagged ? Icons.flag_outlined : Icons.delete_outline,
                      color: accentColor,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isFlagged
                              ? 'Post Flagged for Review'
                              : 'Post Permanently Removed',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: accentColor,
                          ),
                        ),
                        Text(
                          _formatTimestamp(notif.timestamp),
                          style: TextStyle(
                            fontSize: 11,
                            color: SoftModernTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!notif.isRead)
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),

            // Body
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (notif.postImageUrl.isNotEmpty)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(
                            imageUrl: notif.postImageUrl,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                            errorWidget: (context, url, error) => Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: SoftModernTheme.textMuted.withValues(
                                  alpha: 0.25,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.image,
                                color: SoftModernTheme.textMuted,
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                      if (notif.postImageUrl.isNotEmpty)
                        const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '"${notif.postTitle}"',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            fontStyle: FontStyle.italic,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Admin message
                  if (notif.adminMessage.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: SoftModernTheme.creamBackground,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: SoftModernTheme.textMuted.withValues(
                            alpha: 0.25,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Message from Admin',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: SoftModernTheme.textMuted,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            notif.adminMessage,
                            style: const TextStyle(fontSize: 13, height: 1.4),
                          ),
                        ],
                      ),
                    ),

                  // Edit & Delete buttons for flagged posts
                  if (isFlagged) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            _markAsRead(notif);
                            final submission = await _notificationService
                                .getOwnSubmission(notif.submissionId);
                            if (!mounted) return;
                            if (submission == null) {
                              await _clearMissingPostNotification(notif);
                              return;
                            }
                            final edited = await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => EditPostScreen(
                                  submissionId: notif.submissionId,
                                ),
                              ),
                            );
                            if (edited == true) {
                              _fetchNotifications();
                            }
                          },
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: Colors.white,
                          ),
                          label: const Text(
                            'Edit Post',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SoftModernTheme.cautionText,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Delete Post'),
                                content: const Text(
                                  'Are you sure you want to delete this post? This cannot be undone.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.red,
                                    ),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed == true) {
                              final success = await _communityService
                                  .deleteSubmission(notif.submissionId);
                              if (mounted) {
                                if (success) {
                                  await _notificationService
                                      .dismissNotification(
                                        notif.notificationId,
                                      );
                                  if (!mounted) return;
                                  setState(
                                    () => _notifications.removeWhere(
                                      (item) =>
                                          item.notificationId ==
                                          notif.notificationId,
                                    ),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Post deleted.'),
                                      backgroundColor:
                                          SoftModernTheme.forestGreen,
                                    ),
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Failed to delete post.'),
                                      backgroundColor:
                                          SoftModernTheme.dangerRed,
                                    ),
                                  );
                                }
                              }
                            }
                          },
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red,
                          ),
                          label: const Text(
                            'Delete Post',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.red,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.red),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: () => _dismiss(notif),
                          icon: const Icon(
                            Icons.close,
                            size: 18,
                            color: SoftModernTheme.textMuted,
                          ),
                          label: Text(
                            'Dismiss',
                            style: SoftModernTheme.body(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: SoftModernTheme.textMuted,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: SoftModernTheme.textMuted.withValues(
                                alpha: 0.4,
                              ),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],

                  // Warning + dismiss for deleted posts
                  if (notif.isDeleted) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: SoftModernTheme.dangerBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: SoftModernTheme.dangerRed.withValues(
                              alpha: 0.3,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber,
                              size: 16,
                              color: SoftModernTheme.dangerText,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'This is a warning. Repeated violations may result in account suspension.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: SoftModernTheme.dangerText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: () => _dismiss(notif),
                          icon: const Icon(
                            Icons.close,
                            size: 18,
                            color: SoftModernTheme.textMuted,
                          ),
                          label: Text(
                            'Dismiss',
                            style: SoftModernTheme.body(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: SoftModernTheme.textMuted,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: SoftModernTheme.textMuted.withValues(
                                alpha: 0.4,
                              ),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoginPrompt() {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.notifications_none_rounded,
                  size: 56,
                  color: SoftModernTheme.forestGreen,
                ),
                const SizedBox(height: 20),
                Text(
                  'Notifications & Alerts',
                  style: SoftModernTheme.display(fontSize: 26),
                ),
                const SizedBox(height: 8),
                Text(
                  'Sign in to receive updates on your plant identification requests, expert reviews, and hazard alerts.',
                  textAlign: TextAlign.center,
                  style: SoftModernTheme.body(fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _buildNotificationBenefitRow(
                        Icons.rate_review_outlined,
                        'Expert Verification Alerts',
                        'Notifies you the moment a botanist reviews your scanned specimen.',
                      ),
                      const Divider(height: 20, thickness: 0.8),
                      _buildNotificationBenefitRow(
                        Icons.forum_outlined,
                        'Discussion & Answers',
                        'Track responses, upvotes, and comments on your community inquiries.',
                      ),
                      const Divider(height: 20, thickness: 0.8),
                      _buildNotificationBenefitRow(
                        Icons.warning_amber_rounded,
                        'Toxic Flora Advisories',
                        'Receive immediate regional alerts for newly discovered poisonous species.',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: SoftModernTheme.forestGreen,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      'Log In',
                      style: SoftModernTheme.body(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SignupScreen()),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: BorderSide(
                        color: SoftModernTheme.forestGreen.withValues(
                          alpha: 0.4,
                        ),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      'Create Account',
                      style: SoftModernTheme.body(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: SoftModernTheme.forestGreen,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationBenefitRow(IconData icon, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 20, color: SoftModernTheme.forestGreen),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: SoftModernTheme.textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: SoftModernTheme.textMuted,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    String emptyMessage = 'You\'re all caught up! No new notifications.';
    if (_selectedFilter == NotificationFilter.activity) {
      emptyMessage = 'No activity notifications yet.';
    } else if (_selectedFilter == NotificationFilter.moderation) {
      emptyMessage = 'No moderation notices or alerts.';
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.notifications_none_rounded,
            size: 52,
            color: SoftModernTheme.textMuted,
          ),
          const SizedBox(height: 16),
          const Text(
            'No notifications',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: SoftModernTheme.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            emptyMessage,
            style: const TextStyle(fontSize: 14, color: SoftModernTheme.textMuted),
          ),
        ],
      ),
    );
  }
}
