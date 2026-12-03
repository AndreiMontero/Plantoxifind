import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/services/community_service.dart';
import '../../core/services/auth_service.dart';
import '../auth/login_screen.dart' as import_auth;
import '../auth/signup_screen.dart' as import_signup;
import 'edit_profile_screen.dart';
import 'legal_text_screen.dart';
import 'legal_content.dart';
import '../community/post_details_screen.dart';
import '../verification/apply_expert_screen.dart';
import 'settings_screen.dart';
import 'help_support_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      body: ListenableBuilder(
        listenable: AuthService(),
        builder: (context, _) {
          final user = AuthService().currentUser;
          final isAuthenticated = AuthService().isAuthenticated;

          if (!isAuthenticated) return _buildLoginPrompt(context);

          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  children: [
                    _buildHeader(context, user),
                    const SizedBox(height: 32),

                    _ProfilePostsSection(userId: user?.id ?? ''),

                    const SizedBox(height: 32),

                    // Settings Section
                    _buildSettingsSection(context),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context, dynamic user) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 36, 24, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              "PROFILE",
              style: GoogleFonts.lexend(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: SoftModernTheme.forestGreen.withValues(alpha: 0.8),
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 28),
            Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3.5),
                boxShadow: [
                  BoxShadow(
                    color: SoftModernTheme.forestGreen.withValues(alpha: 0.15),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipOval(
                child: _getAvatarImage(user) != null
                    ? Image(image: _getAvatarImage(user)!, fit: BoxFit.cover)
                    : Container(
                        color: SoftModernTheme.sageGreen,
                        alignment: Alignment.center,
                        child: Text(
                          _getInitials(user?.name ?? 'U'),
                          style: GoogleFonts.lexend(
                            fontSize: 34,
                            fontWeight: FontWeight.bold,
                            color: SoftModernTheme.forestGreen,
                          ),
                        ),
                      ),
              ),
            ),
            if (AuthService().isExpert) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: SoftModernTheme.sageGreen,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.verified, size: 14, color: SoftModernTheme.forestGreen),
                    const SizedBox(width: 6),
                    Text(
                      'EXPERT',
                      style: GoogleFonts.lexend(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: SoftModernTheme.forestGreen,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              user?.name ?? 'Plant Lover',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.lexend(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: SoftModernTheme.textDark,
                letterSpacing: 0,
              ),
            ),
            Text(
              user?.email ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: GoogleFonts.lexend(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: SoftModernTheme.textSub,
              ),
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(50),
                  boxShadow: [
                    BoxShadow(
                      color: SoftModernTheme.forestGreen.withValues(alpha: 0.08),
                      blurRadius: 30,
                      offset: const Offset(0, 8),
                    ),
                  ],
                  border: Border.all(
                    color: SoftModernTheme.forestGreen.withValues(alpha: 0.1),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.edit_rounded,
                      size: 18,
                      color: SoftModernTheme.forestGreen,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "Edit Profile",
                      style: GoogleFonts.lexend(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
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
    );
  }

  Widget _buildSettingsSection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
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
            _buildSettingItem(
              Icons.settings_rounded,
              "Settings",
              true,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ),
            Divider(
              height: 1,
              color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
            ),
            _buildSettingItem(
              Icons.help_rounded,
              "Help & Support",
              true,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HelpSupportScreen()),
              ),
            ),
            Divider(
              height: 1,
              color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
            ),
            _buildSettingItem(
              Icons.description_rounded,
              "Terms of Service",
              false,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => LegalTextScreen(
                    title: 'Terms of Service',
                    sections: getTermsOfService(),
                  ),
                ),
              ),
            ),
            Divider(
              height: 1,
              color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
            ),
            _buildSettingItem(
              Icons.privacy_tip_rounded,
              "Privacy Policy",
              false,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => LegalTextScreen(
                    title: 'Privacy Policy',
                    sections: getPrivacyPolicy(),
                  ),
                ),
              ),
            ),
            if (!AuthService().isExpert) ...[
              Divider(
                height: 1,
                color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
              ),
              _buildSettingItem(
                Icons.verified_user_rounded,
                "Apply for Expert",
                false,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ApplyExpertScreen()),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSettingItem(
    IconData icon,
    String title,
    bool showChevron, {
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        // Need container for tap target size
        padding: const EdgeInsets.all(20),
        color: Colors.transparent,
        child: Row(
          children: [
            Icon(icon, size: 22, color: SoftModernTheme.forestGreen),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.lexend(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: SoftModernTheme.textDark,
                ),
              ),
            ),
            if (showChevron)
              Icon(
                Icons.chevron_right_rounded,
                color: SoftModernTheme.textMuted.withValues(alpha: 0.5),
                size: 24,
              ),
          ],
        ),
      ),
    );
  }

  // Helpers
  ImageProvider? _getAvatarImage(dynamic user) {
    if (user?.photoUrl != null &&
        user!.photoUrl!.isNotEmpty &&
        !user.photoUrl!.contains('pravatar')) {
      return NetworkImage(user.photoUrl!);
    }
    return null;
  }

  String _getInitials(String name) {
    if (name.isEmpty) return '?';
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return parts[0][0].toUpperCase();
  }

  // --- Login Prompt ---
  Widget _buildLoginPrompt(BuildContext context) {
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
                  Icons.person_outline_rounded,
                  size: 56,
                  color: SoftModernTheme.forestGreen,
                ),
                const SizedBox(height: 20),
                Text(
                  "Your Botanical Profile",
                  style: GoogleFonts.bitter(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: SoftModernTheme.textDark,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Sign in to track your scans, manage plant bookmarks, and contribute to toxic flora safety.",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.lexend(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: SoftModernTheme.textSub,
                    height: 1.5,
                  ),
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
                      _buildBenefitRow(
                        Icons.history_rounded,
                        "Scan History & Logs",
                        "Keep full records of all your online and offline plant scans.",
                      ),
                      const Divider(height: 20, thickness: 0.8),
                      _buildBenefitRow(
                        Icons.bookmark_border_rounded,
                        "Bookmarked Species",
                        "Save dangerous or medicinal plant profiles for quick reference.",
                      ),
                      const Divider(height: 20, thickness: 0.8),
                      _buildBenefitRow(
                        Icons.verified_user_outlined,
                        "Botanist Verification",
                        "Apply for expert credentials to review community sightings.",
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
                      MaterialPageRoute(
                        builder: (_) => const import_auth.LoginScreen(),
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: SoftModernTheme.forestGreen,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      "Log In",
                      style: GoogleFonts.lexend(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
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
                      MaterialPageRoute(
                        builder: (_) => const import_signup.SignupScreen(),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: BorderSide(
                        color: SoftModernTheme.forestGreen.withValues(alpha: 0.4),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      "Create Account",
                      style: GoogleFonts.lexend(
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

  Widget _buildBenefitRow(IconData icon, String title, String subtitle) {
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
                style: GoogleFonts.lexend(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: SoftModernTheme.textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: GoogleFonts.lexend(
                  fontSize: 12,
                  color: SoftModernTheme.textSub,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfilePostsSection extends StatefulWidget {
  final String userId;

  const _ProfilePostsSection({required this.userId});

  @override
  State<_ProfilePostsSection> createState() => _ProfilePostsSectionState();
}

class _ProfilePostsSectionState extends State<_ProfilePostsSection> {
  late Future<List<Post>> _myPostsFuture;
  late Future<List<Post>> _likedPostsFuture;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadFutures();
  }

  @override
  void didUpdateWidget(covariant _ProfilePostsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _loadFutures();
    }
  }

  void _loadFutures() {
    _myPostsFuture = CommunityService().getUserPosts();
    _likedPostsFuture = widget.userId.isEmpty
        ? Future.value(<Post>[])
        : CommunityService()
              .getUserProfile(widget.userId)
              .then((profile) => profile?.likedPosts ?? <Post>[]);
  }

  Future<List<Post>> get _selectedFuture =>
      _selectedIndex == 0 ? _myPostsFuture : _likedPostsFuture;

  String get _selectedTitle => _selectedIndex == 0 ? 'My Posts' : 'Liked Posts';

  IconData get _selectedIcon =>
      _selectedIndex == 0 ? Icons.grid_view_rounded : Icons.favorite_rounded;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    _selectedIcon,
                    color: SoftModernTheme.forestGreen,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _selectedTitle,
                    style: GoogleFonts.lexend(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: SoftModernTheme.textDark,
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => _AllPostsScreen(
                      title: _selectedTitle,
                      future: _selectedFuture,
                      emptyMessage: _selectedIndex == 0
                          ? 'No posts yet.'
                          : 'No liked posts yet.',
                    ),
                  ),
                ),
                child: Text(
                  "View All",
                  style: GoogleFonts.lexend(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: SoftModernTheme.forestGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: SoftModernTheme.sageGreen.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                _ProfilePostsSegment(
                  label: 'My Posts',
                  icon: Icons.grid_view_rounded,
                  isSelected: _selectedIndex == 0,
                  onTap: () => setState(() => _selectedIndex = 0),
                ),
                _ProfilePostsSegment(
                  label: 'Liked',
                  icon: Icons.favorite_rounded,
                  isSelected: _selectedIndex == 1,
                  onTap: () => setState(() => _selectedIndex = 1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          FutureBuilder<List<Post>>(
            future: _selectedFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(
                    color: SoftModernTheme.forestGreen,
                  ),
                );
              }

              final posts = (snapshot.data ?? []).take(4).toList();
              if (posts.isEmpty) {
                return Center(
                  child: Text(
                    _selectedIndex == 0
                        ? "No posts yet."
                        : "No liked posts yet.",
                    style: GoogleFonts.lexend(
                      color: SoftModernTheme.textSub,
                    ),
                  ),
                );
              }

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.85,
                ),
                itemCount: posts.length,
                itemBuilder: (context, index) {
                  final post = posts[index];
                  return _PostGridCard(
                    post: post,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PostDetailsScreen(post: post),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ProfilePostsSegment extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _ProfilePostsSegment({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? SoftModernTheme.forestGreen
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected ? Colors.white : SoftModernTheme.textSub,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.lexend(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isSelected
                      ? Colors.white
                      : SoftModernTheme.textSub,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Shared helpers

Widget _buildStatusBadge(String? status) {
  Color color = SoftModernTheme.cautionText;
  String label = "Pending";
  if (status?.toUpperCase() == 'VERIFIED') {
    color = SoftModernTheme.forestGreen;
    label = "Verified";
  } else if (status?.toUpperCase() == 'REJECTED') {
    color = SoftModernTheme.dangerRed;
    label = "Rejected";
  }
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.lexend(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: color,
            letterSpacing: 0.4,
          ),
        ),
      ],
    ),
  );
}

String _formatDate(DateTime dt) => "${dt.day}/${dt.month}/${dt.year}";

// Grid card (2-column profile preview)

class _PostGridCard extends StatelessWidget {
  final Post post;
  final VoidCallback onTap;
  const _PostGridCard({required this.post, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: SoftModernTheme.forestGreen.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                child:
                    (post.imageUrls.isNotEmpty
                            ? post.imageUrls.first
                            : post.imageUrl)
                        .isNotEmpty
                    ? Image.network(
                        post.imageUrls.isNotEmpty
                            ? post.imageUrls.first
                            : post.imageUrl,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, err, stack) => Container(
                          color: SoftModernTheme.sageGreen.withValues(
                            alpha: 0.3,
                          ),
                          child: const Icon(
                            Icons.image_not_supported_outlined,
                            color: SoftModernTheme.textMuted,
                          ),
                        ),
                      )
                    : Container(
                        color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
                        child: const Icon(
                          Icons.eco_outlined,
                          color: SoftModernTheme.textMuted,
                        ),
                      ),
              ),
            ),
            // Info
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.notes.isNotEmpty ? post.notes : "Plant Post",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.lexend(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: SoftModernTheme.textDark,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildStatusBadge(post.status),
                      Text(
                        _formatDate(post.timestamp),
                        style: GoogleFonts.lexend(
                          fontSize: 9,
                          color: SoftModernTheme.textMuted,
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
    );
  }
}

// All Posts Screen

class _AllPostsScreen extends StatefulWidget {
  final String title;
  final Future<List<Post>> future;
  final String emptyMessage;

  const _AllPostsScreen({
    required this.title,
    required this.future,
    required this.emptyMessage,
  });

  @override
  State<_AllPostsScreen> createState() => _AllPostsScreenState();
}

class _AllPostsScreenState extends State<_AllPostsScreen> {
  late Future<List<Post>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.future;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      appBar: AppBar(
        backgroundColor: SoftModernTheme.creamBackground,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: SoftModernTheme.textDark,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.title,
          style: GoogleFonts.bitter(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: SoftModernTheme.textDark,
          ),
        ),
      ),
      body: FutureBuilder<List<Post>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(
                color: SoftModernTheme.forestGreen,
              ),
            );
          }
          final posts = snapshot.data ?? [];
          if (posts.isEmpty) {
            return Center(
              child: Text(
                widget.emptyMessage,
                style: GoogleFonts.lexend(color: SoftModernTheme.textSub),
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.85,
            ),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index];
              return _PostGridCard(
                post: post,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PostDetailsScreen(post: post),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
