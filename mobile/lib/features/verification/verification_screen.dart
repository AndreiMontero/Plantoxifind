import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/community_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/soft_modern_theme.dart';

class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  final _communityService = CommunityService();
  List<Post> _candidates = [];
  int _currentIndex = 0;
  bool _isLoading = true;
  bool _isVoting = false;
  String? _errorMessage;
  _FeedbackType? _feedback;

  @override
  void initState() {
    super.initState();
    _fetchCandidates();
    _showOnboardingIfNeeded();
  }

  Future<void> _showOnboardingIfNeeded() async {
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool('verification_onboarding_seen') ?? false;
    if (seen || !mounted) return;

    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: SoftModernTheme.forestGreen.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.eco_rounded, color: SoftModernTheme.forestGreen, size: 32),
            ),
            const SizedBox(height: 16),
            Text(
              'Welcome, Expert!',
              style: GoogleFonts.lexend(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: SoftModernTheme.textDark,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'As a verified expert, your reviews help us build a better plant identification system.\n\n'
              'Look at each photo and confirm if it clearly shows the labeled plant. '
              'Your input directly improves our AI training data.',
              textAlign: TextAlign.center,
              style: GoogleFonts.lexend(
                fontSize: 14,
                color: SoftModernTheme.textSub,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx),
                style: FilledButton.styleFrom(
                  backgroundColor: SoftModernTheme.forestGreen,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  'Got It, Let\'s Review!',
                  style: GoogleFonts.lexend(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    await prefs.setBool('verification_onboarding_seen', true);
  }

  Future<void> _fetchCandidates() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentIndex = 0;
    });

    try {
      final candidates = await _communityService.getVerificationCandidates();
      // Filter out already-voted posts client-side as safety net
      final userId = AuthService().currentUser?.id ?? '';
      final unvoted = candidates
          .where((p) => !p.verificationVoters.contains(userId))
          .toList();
      setState(() {
        _candidates = unvoted;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = "Failed to load reviews";
        _isLoading = false;
      });
    }
  }

  Future<void> _vote(bool approve) async {
    if (_isVoting || _currentIndex >= _candidates.length) return;

    final post = _candidates[_currentIndex];
    setState(() => _isVoting = true);

    final success = approve
        ? await _communityService.approveCandidate(post.id)
        : await _communityService.rejectCandidate(post.id);

    if (!mounted) return;

    if (success) {
      setState(() {
        _feedback = approve ? _FeedbackType.approved : _FeedbackType.rejected;
      });
      await Future.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      _advance();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Already voted on this one.")),
      );
      _advance();
    }
  }

  void _skip() {
    if (_currentIndex >= _candidates.length) return;
    _advance();
  }

  void _advance() {
    setState(() {
      _isVoting = false;
      _feedback = null;
      _currentIndex++;
    });
  }

  void _showFullImage(String imageUrl) {
    if (imageUrl.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Center(
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.contain,
                  placeholder: (context, url) => const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                ),
              ),
            ),
            Positioned(
              top: MediaQuery.of(ctx).padding.top + 8,
              right: 8,
              child: IconButton(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService().isExpert) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock, size: 80, color: Colors.grey),
              const SizedBox(height: 16),
              Text(
                "Access Restricted",
                style: GoogleFonts.lexend(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Only verified experts can access this area.",
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: SoftModernTheme.forestGreen))
            : _errorMessage != null
                ? _buildError()
                : _currentIndex >= _candidates.length
                    ? _buildEmpty()
                    : _buildReviewCard(),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 56, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              style: GoogleFonts.lexend(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _fetchCandidates,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text("Try Again"),
              style: FilledButton.styleFrom(backgroundColor: SoftModernTheme.forestGreen),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: SoftModernTheme.forestGreen.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_rounded, size: 44, color: SoftModernTheme.forestGreen),
            ),
            const SizedBox(height: 20),
            Text(
              "All Caught Up!",
              style: GoogleFonts.lexend(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: SoftModernTheme.textDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "Thanks for helping improve our AI.\nCheck back later for new submissions.",
              textAlign: TextAlign.center,
              style: GoogleFonts.lexend(
                fontSize: 14,
                color: Colors.grey,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _fetchCandidates,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text("Refresh"),
              style: OutlinedButton.styleFrom(
                foregroundColor: SoftModernTheme.forestGreen,
                side: const BorderSide(color: SoftModernTheme.forestGreen),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReviewCard() {
    final post = _candidates[_currentIndex];
    final total = _candidates.length;
    final progress = (_currentIndex + 1) / total;

    return Column(
      children: [
        // Header + progress
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.eco_rounded, color: SoftModernTheme.forestGreen, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    "Plant Review",
                    style: GoogleFonts.lexend(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: SoftModernTheme.textDark,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    "${_currentIndex + 1} of $total",
                    style: GoogleFonts.lexend(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor: Colors.grey.shade200,
                  valueColor: const AlwaysStoppedAnimation(SoftModernTheme.forestGreen),
                  minHeight: 4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "Help improve our plant identification AI",
                style: GoogleFonts.lexend(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Card content
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Image — takes all remaining space
                      Expanded(
                        child: GestureDetector(
                          onTap: () => _showFullImage(post.imageUrls.isNotEmpty ? post.imageUrls.first : post.imageUrl),
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                (post.imageUrls.isNotEmpty ? post.imageUrls.first : post.imageUrl).isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: post.imageUrls.isNotEmpty ? post.imageUrls.first : post.imageUrl,
                                        fit: BoxFit.cover,
                                        placeholder: (context, url) => Container(
                                            color: Colors.grey.shade100,
                                            child: const Center(child: CircularProgressIndicator()),
                                          ),
                                        errorWidget: (_, __, ___) => Container(
                                          color: Colors.grey.shade100,
                                          child: const Center(
                                            child: Icon(Icons.broken_image, size: 48, color: Colors.grey),
                                          ),
                                        ),
                                      )
                                    : Container(
                                        color: Colors.grey.shade100,
                                        child: const Center(
                                          child: Icon(Icons.image, size: 48, color: Colors.grey),
                                        ),
                                      ),
                                // Zoom hint
                                Positioned(
                                  bottom: 10,
                                  right: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.zoom_in, size: 14, color: Colors.white),
                                        SizedBox(width: 4),
                                        Text("Tap to zoom", style: TextStyle(color: Colors.white, fontSize: 11)),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Question + Plant info + Buttons — fixed height
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              "Is this a clear & correct photo of this plant?",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.lexend(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: SoftModernTheme.textDark,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 10),
                            // Plant label
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: SoftModernTheme.forestGreen.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.eco_rounded, size: 16, color: SoftModernTheme.forestGreen),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      post.finalLabel ?? post.notes,
                                      style: GoogleFonts.lexend(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: SoftModernTheme.forestGreen,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (post.notes.isNotEmpty && post.finalLabel != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                post.notes,
                                style: GoogleFonts.lexend(fontSize: 11, color: Colors.grey),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                            const SizedBox(height: 14),
                            // Action buttons
                            Row(
                              children: [
                                // No button
                                Expanded(
                                  child: SizedBox(
                                    height: 46,
                                    child: OutlinedButton(
                                      onPressed: _isVoting ? null : () => _vote(false),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.red.shade400,
                                        side: BorderSide(color: Colors.red.shade200),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                      ),
                                      child: Text(
                                        "No",
                                        style: GoogleFonts.lexend(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Skip button
                                SizedBox(
                                  height: 46,
                                  width: 64,
                                  child: OutlinedButton(
                                    onPressed: _isVoting ? null : _skip,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.grey,
                                      side: BorderSide(color: Colors.grey.shade300),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      padding: EdgeInsets.zero,
                                    ),
                                    child: Text(
                                      "Skip",
                                      style: GoogleFonts.lexend(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Yes button
                                Expanded(
                                  child: SizedBox(
                                    height: 46,
                                    child: FilledButton(
                                      onPressed: _isVoting ? null : () => _vote(true),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: SoftModernTheme.forestGreen,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                      ),
                                      child: Text(
                                        "Yes",
                                        style: GoogleFonts.lexend(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Feedback overlay
                if (_feedback != null)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: _feedback == _FeedbackType.approved
                            ? SoftModernTheme.forestGreen.withValues(alpha: 0.85)
                            : Colors.red.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _feedback == _FeedbackType.approved
                                  ? Icons.check_circle_rounded
                                  : Icons.cancel_rounded,
                              color: Colors.white,
                              size: 56,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _feedback == _FeedbackType.approved
                                  ? "Looks Good!"
                                  : "Marked as No",
                              style: GoogleFonts.lexend(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 80),
      ],
    );
  }
}

enum _FeedbackType { approved, rejected }
