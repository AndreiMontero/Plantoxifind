import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/community_service.dart';
import '../../core/services/auth_service.dart' as import_auth;
import '../../core/services/notification_service.dart';
import '../../core/theme/soft_modern_theme.dart';
import 'public_profile_screen.dart';

class PostDetailsScreen extends StatefulWidget {
  final Post post;

  const PostDetailsScreen({super.key, required this.post});

  @override
  State<PostDetailsScreen> createState() => _PostDetailsScreenState();
}

class _PostDetailsScreenState extends State<PostDetailsScreen> {
  final TextEditingController _commentController = TextEditingController();
  final TextEditingController _labelController = TextEditingController();
  final _communityService = CommunityService();
  final ScrollController _scrollController = ScrollController();

  List<Comment> _comments = [];
  final Set<String> _likedCommentIds = {};
  final Map<String, int> _commentLikeDeltas = {};
  bool _isLoadingComments = false;
  bool _isSubmitting = false;
  bool _hasRemovedContent = false;
  bool _showDiscussionNotice = true;
  bool _showRemovedContentWarning = true;

  @override
  void initState() {
    super.initState();
    _loadComments();
    _loadCommentInteractions();
    _checkRemovedContent();
  }

  Future<void> _loadCommentInteractions() async {
    final authService = import_auth.AuthService();
    if (!authService.isAuthenticated) return;
    final interactions = await _communityService.getUserInteractions();
    if (!mounted) return;
    setState(() {
      _likedCommentIds
        ..clear()
        ..addAll(interactions['liked_comments'] ?? {});
    });
  }

  Future<void> _checkRemovedContent() async {
    try {
      final result = await NotificationService().getNotifications();
      final notifications =
          result['notifications'] as List<ModerationNotification>? ?? [];
      if (mounted) {
        setState(() {
          _hasRemovedContent = notifications.any((n) => n.isDeleted);
        });
      }
    } catch (_) {}
  }

  Future<void> _loadComments() async {
    setState(() => _isLoadingComments = true);
    try {
      final comments = await _communityService.getComments(widget.post.id);
      setState(() {
        _comments = comments;
        _isLoadingComments = false;
      });
    } catch (e) {
      if (mounted) setState(() => _isLoadingComments = false);
    }
  }

  Future<void> _submitComment() async {
    final authService = import_auth.AuthService();
    if (!authService.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please sign in to join the discussion.")),
      );
      return;
    }

    final text = _commentController.text.trim();
    final proposedLabel = _labelController.text.trim();
    if (text.isEmpty) return;

    setState(() => _isSubmitting = true);

    try {
      final success = await _communityService.addComment(
        submissionId: widget.post.id,
        expertName: authService.currentUser?.name ?? 'Anonymous',
        commentText: text,
        proposedLabel: authService.isExpert && proposedLabel.isNotEmpty
            ? proposedLabel
            : null,
        commentType: authService.isExpert && proposedLabel.isNotEmpty
            ? 'EXPERT_OPINION'
            : 'COMMUNITY',
      );

      if (success) {
        _commentController.clear();
        _labelController.clear();
        await _loadComments();
        // Scroll to bottom
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent + 200,
            duration: 500.ms,
            curve: Curves.easeOut,
          );
        }
      }
    } catch (e) {
      // Handle error
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  Future<void> _endorseComment(String commentId) async {
    try {
      await _communityService.endorseComment(
        commentId: commentId,
        submissionId: widget.post.id,
      );
      _loadComments();
    } catch (e) {
      // ignore
    }
  }

  int _displayCommentLikeCount(Comment comment) {
    final count = comment.likesCount + (_commentLikeDeltas[comment.id] ?? 0);
    return count < 0 ? 0 : count;
  }

  Future<void> _toggleCommentLike(Comment comment) async {
    final authService = import_auth.AuthService();
    if (!authService.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please sign in to like comments.")),
      );
      return;
    }

    final isLiked = _likedCommentIds.contains(comment.id);
    final delta = isLiked ? -1 : 1;
    setState(() {
      if (isLiked) {
        _likedCommentIds.remove(comment.id);
      } else {
        _likedCommentIds.add(comment.id);
      }
      _commentLikeDeltas[comment.id] =
          (_commentLikeDeltas[comment.id] ?? 0) + delta;
    });

    final success = await _communityService.interactComment(
      comment.id,
      isLiked ? 'UNLIKE' : 'LIKE',
    );
    if (!success && mounted) {
      setState(() {
        if (isLiked) {
          _likedCommentIds.add(comment.id);
        } else {
          _likedCommentIds.remove(comment.id);
        }
        _commentLikeDeltas[comment.id] =
            (_commentLikeDeltas[comment.id] ?? 0) - delta;
      });
    }
  }

  Future<void> _showReportCommentDialog(Comment comment) async {
    final authService = import_auth.AuthService();
    if (!authService.isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please sign in to report comments.")),
      );
      return;
    }

    final reasons = [
      'False information',
      'Spam',
      'Harassment',
      'Unsafe advice',
      'Something else',
    ];

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Report Comment',
          style: GoogleFonts.lexend(fontWeight: FontWeight.bold),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: reasons.length,
            itemBuilder: (context, index) => ListTile(
              title: Text(reasons[index], style: GoogleFonts.lexend()),
              onTap: () async {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                try {
                  await _communityService.reportComment(
                    comment.id,
                    reasons[index],
                  );
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Thanks for reporting this comment.'),
                      backgroundColor: SoftModernTheme.forestGreen,
                    ),
                  );
                } catch (e) {
                  final msg = e.toString();
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        msg.contains('already reported')
                            ? 'You have already reported this comment.'
                            : 'Failed to report comment.',
                      ),
                    ),
                  );
                }
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(color: SoftModernTheme.textSub),
            ),
          ),
        ],
      ),
    );
  }

  void _deleteComment(Comment comment) async {
    try {
      await _communityService.deleteComment(comment.id);
      _loadComments();
    } catch (e) {
      // ignore
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = import_auth.AuthService();
    final user = authService.currentUser;
    final canDelete =
        (user?.role == 'Admin') || (user?.id == widget.post.userId);

    final imageUrls = widget.post.imageUrls.isNotEmpty
        ? widget.post.imageUrls
        : (widget.post.imageUrl != null && widget.post.imageUrl!.isNotEmpty
              ? [widget.post.imageUrl!]
              : <String>[]);

    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      body: Stack(
        children: [
          // Main Scrollable Content
          Positioned.fill(
            child: SingleChildScrollView(
              controller: _scrollController,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    children: [
                  // Image Carousel (inline, swipeable, tappable for full-screen)
                  SizedBox(
                    height: 360,
                    child: Stack(
                      children: [
                        _DetailsImageCarousel(
                          imageUrls: imageUrls,
                          heroTagPrefix: 'post_image_${widget.post.id}',
                        ),
                        // Gradient overlay for top nav readability
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          height: 120,
                          child: IgnorePointer(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.5),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    constraints: BoxConstraints(
                      minHeight: MediaQuery.of(context).size.height - 300,
                    ),
                    decoration: const BoxDecoration(
                      color: SoftModernTheme.creamBackground,
                    ),
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header Row with Verified Badge & Time
                        Row(
                          children: [
                            if (widget.post.status?.toUpperCase() == 'VERIFIED')
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      SoftModernTheme.forestGreen,
                                      const Color(0xFF40916C),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(
                                        0xFF2D6A4F,
                                      ).withValues(alpha: 0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  "VERIFIED",
                                  style: GoogleFonts.lexend(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ),
                            const Spacer(),
                            if (widget.post.location.isNotEmpty &&
                                widget.post.location != 'Unknown') ...[
                              Icon(
                                Icons.place,
                                size: 14,
                                color: SoftModernTheme.textSub,
                              ),
                              const SizedBox(width: 2),
                              Text(
                                widget.post.location,
                                style: GoogleFonts.lexend(
                                  color: SoftModernTheme.textSub,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '·',
                                style: TextStyle(
                                  color: SoftModernTheme.textSub,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              _formatTimestamp(widget.post.timestamp),
                              style: GoogleFonts.lexend(
                                color: SoftModernTheme.textSub,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Title / Notes
                        Text(
                          widget.post.notes ?? "No description",
                          style: GoogleFonts.lexend(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: SoftModernTheme.textDark,
                            height: 1.2,
                          ),
                        ),

                        const SizedBox(height: 24),

                        // AI Botanical Insight Card
                        if (widget.post.aiInsight != null) ...[
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 20),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: SoftModernTheme.forestGreen.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.auto_awesome,
                                      size: 14,
                                      color: SoftModernTheme.forestGreen,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        "BOTANICAL AI INSIGHT",
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.lexend(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: SoftModernTheme.forestGreen,
                                          letterSpacing: 1.0,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (widget.post.aiInsight!['found_in_database'] == true)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                        decoration: BoxDecoration(
                                          color: SoftModernTheme.forestGreen.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          "In Catalog",
                                          style: GoogleFonts.lexend(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: SoftModernTheme.forestGreen,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  "${widget.post.aiInsight!['common_name'] ?? widget.post.aiInsight!['scientific_name'] ?? 'Identified Plant'}",
                                  style: GoogleFonts.bitter(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: SoftModernTheme.textDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "${widget.post.aiInsight!['scientific_name'] ?? ''} • Danger Level: ${(widget.post.aiInsight!['danger_level'] ?? 'unknown').toString().toUpperCase()}",
                                  style: GoogleFonts.lexend(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: SoftModernTheme.textSub,
                                  ),
                                ),
                                if ((widget.post.aiInsight!['description'] ?? '').toString().isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    widget.post.aiInsight!['description'],
                                    style: GoogleFonts.lexend(
                                      fontSize: 13,
                                      color: SoftModernTheme.textDark,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                                if ((widget.post.aiInsight!['symptoms'] ?? '').toString().isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Icon(Icons.warning_amber_rounded, size: 15, color: Color(0xFFDC2626)),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: RichText(
                                          text: TextSpan(
                                            style: GoogleFonts.lexend(fontSize: 12.5, color: SoftModernTheme.textDark, height: 1.4),
                                            children: [
                                              TextSpan(
                                                text: "Symptoms & Toxicity: ",
                                                style: GoogleFonts.lexend(fontWeight: FontWeight.bold, color: const Color(0xFFDC2626)),
                                              ),
                                              TextSpan(text: widget.post.aiInsight!['symptoms']),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if ((widget.post.aiInsight!['first_aid'] ?? '').toString().isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Icon(Icons.medical_services_outlined, size: 15, color: SoftModernTheme.forestGreen),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: RichText(
                                          text: TextSpan(
                                            style: GoogleFonts.lexend(fontSize: 12.5, color: SoftModernTheme.textDark, height: 1.4),
                                            children: [
                                              TextSpan(
                                                text: "First Aid Protocol: ",
                                                style: GoogleFonts.lexend(fontWeight: FontWeight.bold, color: SoftModernTheme.forestGreen),
                                              ),
                                              TextSpan(text: widget.post.aiInsight!['first_aid']),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if ((widget.post.aiInsight!['primary_uses'] ?? '').toString().isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Icon(Icons.eco_outlined, size: 15, color: SoftModernTheme.forestGreen),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: RichText(
                                          text: TextSpan(
                                            style: GoogleFonts.lexend(fontSize: 12.5, color: SoftModernTheme.textDark, height: 1.4),
                                            children: [
                                              TextSpan(
                                                text: "Notable Uses: ",
                                                style: GoogleFonts.lexend(fontWeight: FontWeight.bold, color: SoftModernTheme.forestGreen),
                                              ),
                                              TextSpan(text: widget.post.aiInsight!['primary_uses']),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if ((widget.post.aiInsight!['edibility_status'] ?? '').toString().isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(Icons.restaurant_outlined, size: 14, color: SoftModernTheme.textSub),
                                      const SizedBox(width: 6),
                                      Text(
                                        "Edibility: ${(widget.post.aiInsight!['edibility_status']).toString().toUpperCase()}",
                                        style: GoogleFonts.lexend(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: SoftModernTheme.textSub,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],

                        // Expert Consensus Box
                        if (widget.post.finalLabel != null)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: SoftModernTheme.sageGreen.withValues(
                                alpha: 0.3,
                              ),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: SoftModernTheme.sageGreen,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "EXPERTS IDENTIFY IT AS",
                                  style: GoogleFonts.lexend(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: SoftModernTheme.forestGreen,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.post.finalLabel!,
                                  style: GoogleFonts.lexend(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: SoftModernTheme.textDark,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        const SizedBox(height: 32),

                        // Discussion Header
                        Row(
                          children: [
                            Text(
                              "Discussion",
                              style: GoogleFonts.lexend(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: SoftModernTheme.textDark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              "(${_comments.length})",
                              style: GoogleFonts.lexend(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: SoftModernTheme.textSub,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        if (_showDiscussionNotice) ...[
                          _CompactNoticeChip(
                            icon: Icons.verified_rounded,
                            text:
                                "Discussion is open. Expert endorsements verify expert opinions only.",
                            iconColor: SoftModernTheme.forestGreen,
                            backgroundColor: SoftModernTheme.sageGreen
                                .withValues(alpha: 0.16),
                            borderColor: SoftModernTheme.sageGreen.withValues(
                              alpha: 0.55,
                            ),
                            textColor: SoftModernTheme.textSub,
                            onDismiss: () =>
                                setState(() => _showDiscussionNotice = false),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Comments List
                        if (_isLoadingComments)
                          const Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: SoftModernTheme.forestGreen,
                              ),
                            ),
                          )
                        else if (_comments.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            child: Center(
                              child: Text(
                                authService.isExpert
                                    ? "No comments yet.\nShare an expert opinion or join the discussion."
                                    : "No comments yet.\nStart the discussion.",
                                textAlign: TextAlign.center,
                                style: GoogleFonts.lexend(
                                  color: SoftModernTheme.textSub,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          )
                        else
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _comments.length,
                            separatorBuilder: (c, i) =>
                                const SizedBox(height: 16),
                            itemBuilder: (context, index) {
                              final comment = _comments[index];
                              return _CommentCard(
                                comment: comment,
                                onEndorse: () => _endorseComment(comment.id),
                                currentUserId: user?.id ?? '',
                                isAdmin: user?.role == 'Admin',
                                onDelete: () => _deleteComment(comment),
                                isExpert: authService.isExpert,
                                isLiked: _likedCommentIds.contains(comment.id),
                                likeCount: _displayCommentLikeCount(comment),
                                onLike: () => _toggleCommentLike(comment),
                                onReport: () =>
                                    _showReportCommentDialog(comment),
                                canReport: user?.id != comment.expertId,
                              );
                            },
                          ),

                        const SizedBox(
                          height: 120,
                        ), // Bottom padding for input bar
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),

      // 3. Custom App Bar Actions
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _BlurButton(
                          icon: Icons.arrow_back_rounded,
                          onTap: () => Navigator.pop(context),
                        ),
                        Text(
                          "Discussion",
                          style: GoogleFonts.lexend(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.5),
                                blurRadius: 10,
                              ),
                            ],
                          ),
                        ),
                        if (canDelete)
                          _BlurButton(
                            icon: Icons.more_horiz_rounded,
                            onTap: () => _showDeletePostDialog(context),
                          )
                        else
                          const SizedBox(width: 40), // Balance
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 4. Input Area (Fixed)
          if (authService.isAuthenticated)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                  if (_hasRemovedContent && _showRemovedContentWarning)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: _CompactNoticeChip(
                        icon: Icons.warning_amber_rounded,
                        text:
                            'Content removed before. Follow community guidelines.',
                        iconColor: SoftModernTheme.dangerRed,
                        backgroundColor: SoftModernTheme.dangerBg.withValues(
                          alpha: 0.88,
                        ),
                        borderColor: SoftModernTheme.dangerRed.withValues(
                          alpha: 0.22,
                        ),
                        textColor: SoftModernTheme.dangerText,
                        onDismiss: () =>
                            setState(() => _showRemovedContentWarning = false),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        top: BorderSide(color: Colors.grey.shade200),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 20,
                          offset: const Offset(0, -4),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (authService.isExpert)
                            Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.psychology_rounded,
                                    color: SoftModernTheme.forestGreen,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextField(
                                      controller: _labelController,
                                      decoration: InputDecoration(
                                        hintText:
                                            "Proposed plant name (optional)",
                                        hintStyle: GoogleFonts.lexend(
                                          fontSize: 14,
                                          color: Colors.grey,
                                        ),
                                        border: InputBorder.none,
                                      ),
                                      style: GoogleFonts.lexend(fontSize: 14),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Comment Input
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Colors.grey.shade200,
                                    ),
                                  ),
                                  child: TextField(
                                    controller: _commentController,
                                    decoration: InputDecoration(
                                      hintText: authService.isExpert
                                          ? "Share an opinion or comment..."
                                          : "Join the discussion...",
                                      hintStyle: GoogleFonts.lexend(
                                        fontSize: 14,
                                        color: Colors.grey,
                                      ),
                                      border: InputBorder.none,
                                    ),
                                    style: GoogleFonts.lexend(fontSize: 14),
                                    onTap: () => setState(() {}),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              GestureDetector(
                                onTap: _isSubmitting ? null : _submitComment,
                                child: Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: SoftModernTheme.forestGreen,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: SoftModernTheme.forestGreen
                                            .withValues(alpha: 0.3),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: _isSubmitting
                                      ? const Center(
                                          child: SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.send_rounded,
                                          color: Colors.white,
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  ),
);
  }

  void _showDeletePostDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Delete Post?',
          style: GoogleFonts.lexend(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'This will permanently delete this post.',
          style: GoogleFonts.lexend(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(color: Colors.grey),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              final success = await _communityService.deleteSubmission(
                widget.post.id,
              );
              if (mounted && success) {
                Navigator.pop(context, true);
              }
            },
            child: Text(
              'Delete',
              style: GoogleFonts.lexend(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final diff = now.difference(timestamp);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }
}

class _BlurButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _BlurButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 20),
      ),
    );
  }
}

class _CompactNoticeChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color iconColor;
  final Color backgroundColor;
  final Color borderColor;
  final Color textColor;
  final VoidCallback onDismiss;

  const _CompactNoticeChip({
    required this.icon,
    required this.text,
    required this.iconColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.textColor,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: iconColor),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                text,
                style: GoogleFonts.lexend(
                  fontSize: 10.5,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ),
            const SizedBox(width: 4),
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onDismiss,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.close_rounded, size: 16, color: iconColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentCard extends StatelessWidget {
  final Comment comment;
  final VoidCallback onEndorse;
  final String currentUserId;
  final bool isAdmin;
  final VoidCallback onDelete;
  final bool isExpert;
  final bool isLiked;
  final int likeCount;
  final VoidCallback onLike;
  final VoidCallback onReport;
  final bool canReport;

  const _CommentCard({
    required this.comment,
    required this.onEndorse,
    required this.currentUserId,
    required this.isAdmin,
    required this.onDelete,
    required this.isExpert,
    required this.isLiked,
    required this.likeCount,
    required this.onLike,
    required this.onReport,
    required this.canReport,
  });

  @override
  Widget build(BuildContext context) {
    final hasEndorsed = comment.hasEndorsed(currentUserId);
    final isExpertOpinion = comment.isExpertOpinion;
    final canEndorse =
        isExpertOpinion &&
        isExpert &&
        currentUserId.isNotEmpty &&
        currentUserId != comment.expertId;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar — tappable to view public profile
              GestureDetector(
                onTap: comment.expertId != null
                    ? () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              PublicProfileScreen(userId: comment.expertId!),
                        ),
                      )
                    : null,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: [
                          BoxShadow(color: Colors.black12, blurRadius: 4),
                        ],
                        image: comment.expertPhotoUrl != null
                            ? DecorationImage(
                                image: NetworkImage(comment.expertPhotoUrl!),
                                fit: BoxFit.cover,
                              )
                            : null,
                        color: SoftModernTheme.sageGreen,
                      ),
                      child: comment.expertPhotoUrl == null
                          ? Center(
                              child: Text(
                                comment.expertName[0].toUpperCase(),
                                style: GoogleFonts.lexend(
                                  color: SoftModernTheme.forestGreen,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            )
                          : null,
                    ),
                    if (isExpertOpinion)
                      Positioned(
                        bottom: -2,
                        right: -2,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.verified,
                            size: 14,
                            color: SoftModernTheme.forestGreen,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      comment.expertName,
                      style: GoogleFonts.lexend(
                        fontWeight: FontWeight.bold,
                        color: SoftModernTheme.textDark,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      "${isExpertOpinion ? 'Expert opinion' : 'Community comment'} • ${_formatTimestamp(comment.timestamp)}",
                      style: GoogleFonts.lexend(
                        color: SoftModernTheme.textSub,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (isAdmin)
                GestureDetector(
                  onTap: onDelete,
                  child: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: Colors.red,
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            comment.text,
            style: GoogleFonts.lexend(
              color: SoftModernTheme.textSub,
              height: 1.5,
              fontSize: 14,
            ),
          ),

          if (isExpertOpinion &&
              comment.proposedLabel != null &&
              comment.proposedLabel!.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: SoftModernTheme.creamBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.psychology,
                    size: 18,
                    color: SoftModernTheme.forestGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        text: "Proposed: ",
                        style: GoogleFonts.lexend(
                          fontSize: 13,
                          color: SoftModernTheme.textDark,
                        ),
                        children: [
                          TextSpan(
                            text: comment.proposedLabel!,
                            style: GoogleFonts.lexend(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: SoftModernTheme.forestGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: _CommentActionButton(
                  icon: isLiked
                      ? Icons.thumb_up_alt_rounded
                      : Icons.thumb_up_alt_outlined,
                  label: 'Like ($likeCount)',
                  isActive: isLiked,
                  onTap: onLike,
                ),
              ),
              if (canEndorse) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: _CommentActionButton(
                    icon: hasEndorsed
                        ? Icons.verified_rounded
                        : Icons.verified_outlined,
                    label: hasEndorsed
                        ? "Endorsed (${comment.endorsements})"
                        : "Endorse (${comment.endorsements})",
                    isActive: hasEndorsed,
                    onTap: onEndorse,
                  ),
                ),
              ],
              if (canReport) ...[
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: onReport,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.flag_outlined,
                      size: 18,
                      color: SoftModernTheme.textSub,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final diff = now.difference(timestamp);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }
}

class _CommentActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback? onTap;

  const _CommentActionButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: isActive ? SoftModernTheme.forestGreen : Colors.transparent,
          border: Border.all(
            color: isActive
                ? SoftModernTheme.forestGreen
                : Colors.grey.shade300,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: isActive ? Colors.white : SoftModernTheme.textDark,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.lexend(
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  color: isActive ? Colors.white : SoftModernTheme.textDark,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen zoomable image viewer
class _FullScreenImageViewer extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;

  const _FullScreenImageViewer({
    required this.imageUrls,
    this.initialIndex = 0,
  });

  @override
  State<_FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<_FullScreenImageViewer> {
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Zoomable image carousel
          PageView.builder(
            controller: _pageController,
            itemCount: widget.imageUrls.length,
            itemBuilder: (context, index) {
              return Center(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: CachedNetworkImage(
                    imageUrl: widget.imageUrls[index],
                    fit: BoxFit.contain,
                    errorWidget: (_, __, ___) => const Center(
                      child: Icon(
                        Icons.broken_image,
                        color: Colors.white54,
                        size: 64,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          // Close button
          Positioned(
            top: MediaQuery.of(context).padding.top + 16,
            left: 16,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, color: Colors.white, size: 24),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailsImageCarousel extends StatefulWidget {
  final List<String> imageUrls;
  final String heroTagPrefix;

  const _DetailsImageCarousel({
    required this.imageUrls,
    required this.heroTagPrefix,
  });

  @override
  State<_DetailsImageCarousel> createState() => _DetailsImageCarouselState();
}

class _DetailsImageCarouselState extends State<_DetailsImageCarousel> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.imageUrls.isEmpty) {
      return Container(color: SoftModernTheme.forestGreen);
    }
    return Stack(
      children: [
        PageView.builder(
          itemCount: widget.imageUrls.length,
          onPageChanged: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          itemBuilder: (context, index) {
            return GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  PageRouteBuilder(
                    opaque: false,
                    pageBuilder: (_, __, ___) => _FullScreenImageViewer(
                      imageUrls: widget.imageUrls,
                      initialIndex: index,
                    ),
                    transitionsBuilder: (_, animation, __, child) {
                      return FadeTransition(opacity: animation, child: child);
                    },
                  ),
                );
              },
              child: Hero(
                tag: '${widget.heroTagPrefix}_$index',
                child: CachedNetworkImage(
                  imageUrl: widget.imageUrls[index],
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) =>
                      Container(color: SoftModernTheme.forestGreen),
                ),
              ),
            );
          },
        ),
        if (widget.imageUrls.length > 1)
          Positioned(
            bottom: 20, // slightly higher because of gradient overlay
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.imageUrls.length, (index) {
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: _currentIndex == index ? 8 : 6,
                  height: _currentIndex == index ? 8 : 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _currentIndex == index
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.5),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}
