import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/community_service.dart';
import '../../core/theme/soft_modern_theme.dart';
import 'post_details_screen.dart';

class PublicProfileScreen extends StatefulWidget {
  final String userId;

  const PublicProfileScreen({super.key, required this.userId});

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _service = CommunityService();

  PublicProfile? _profile;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadProfile();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final profile = await _service.getUserProfile(widget.userId);
    if (mounted) {
      setState(() {
        _profile = profile;
        _isLoading = false;
        if (profile == null) _error = 'Could not load profile.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                color: SoftModernTheme.forestGreen,
              ),
            )
          : _error != null
          ? _buildError()
          : _buildProfile(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.person_off_outlined, size: 56, color: Colors.grey),
          const SizedBox(height: 16),
          Text(
            _error!,
            style: GoogleFonts.lexend(
              color: SoftModernTheme.textSub,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: _loadProfile,
            child: Text(
              'Retry',
              style: GoogleFonts.lexend(color: SoftModernTheme.forestGreen),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfile() {
    final p = _profile!;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            // Back button bar
            SliverAppBar(
              backgroundColor: SoftModernTheme.creamBackground,
              elevation: 0,
              floating: true,
              leading: IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: SoftModernTheme.textDark,
                  size: 20,
                ),
                onPressed: () => Navigator.pop(context),
              ),
            ),

            // Profile header
            SliverToBoxAdapter(child: _buildHeader(p)),

            // Pinned tab bar
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyTabDelegate(
                TabBar(
                  controller: _tabController,
                  indicatorColor: SoftModernTheme.forestGreen,
                  indicatorWeight: 3,
                  labelColor: SoftModernTheme.textDark,
                  unselectedLabelColor: SoftModernTheme.textSub,
                  labelStyle: GoogleFonts.lexend(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                  tabs: [
                    Tab(text: 'Posts (${p.postsCount})'),
                    Tab(text: 'Liked (${p.likedPosts.length})'),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            controller: _tabController,
            children: [_buildPostList(p.posts), _buildPostList(p.likedPosts)],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(PublicProfile p) {
    final user = p.user;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        children: [
          // Avatar
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: [
                BoxShadow(
                  color: SoftModernTheme.forestGreen.withValues(alpha: 0.2),
                  blurRadius: 20,
                  spreadRadius: 0,
                ),
              ],
            ),
            child: ClipOval(
              child: user.profilePictureUrl != null
                  ? CachedNetworkImage(
                      imageUrl: user.profilePictureUrl!,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) =>
                          _buildInitialsAvatar(user.name),
                    )
                  : _buildInitialsAvatar(user.name),
            ),
          ),

          const SizedBox(height: 12),

          // Expert badge
          if (user.isExpert)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: SoftModernTheme.sageGreen,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.verified,
                    size: 14,
                    color: SoftModernTheme.forestGreen,
                  ),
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

          // Name
          Text(
            user.name,
            style: GoogleFonts.lexend(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: SoftModernTheme.textDark,
              letterSpacing: -0.5,
            ),
          ),

          // Username
          if (user.username.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              '@${user.username}',
              style: GoogleFonts.lexend(
                fontSize: 13,
                color: SoftModernTheme.textSub,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],

          // Bio
          if (user.bio.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              user.bio,
              textAlign: TextAlign.center,
              style: GoogleFonts.lexend(
                fontSize: 13,
                color: SoftModernTheme.textSub,
                height: 1.4,
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Stats row
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildStat('${_profile!.postsCount}', 'Posts'),
              Container(
                height: 24,
                width: 1,
                color: SoftModernTheme.sageGreen,
                margin: const EdgeInsets.symmetric(horizontal: 16),
              ),
              _buildStat('${_profile!.likesReceived}', 'Likes Received'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInitialsAvatar(String name) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Container(
      color: SoftModernTheme.sageGreen,
      alignment: Alignment.center,
      child: Text(
        initial,
        style: GoogleFonts.lexend(
          fontSize: 36,
          fontWeight: FontWeight.bold,
          color: SoftModernTheme.forestGreen,
        ),
      ),
    );
  }

  Widget _buildStat(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.lexend(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: SoftModernTheme.textDark,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.lexend(
            fontSize: 11,
            color: SoftModernTheme.textSub,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildPostList(List<Post> posts) {
    if (posts.isEmpty) {
      return Center(
        child: Text(
          'No posts yet.',
          style: GoogleFonts.lexend(
            color: SoftModernTheme.textSub,
            fontSize: 15,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 120),
      itemCount: posts.length,
      itemBuilder: (context, index) => _PublicPostCard(post: posts[index]),
    );
  }
}

// Post card (read-only)
class _PublicPostCard extends StatelessWidget {
  final Post post;
  const _PublicPostCard({required this.post});

  @override
  Widget build(BuildContext context) {
    final displayName = post.userName ?? 'Plant Lover';

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PostDetailsScreen(post: post)),
      ),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image
              Container(
                width: double.infinity,
                height: 220,
                color: Colors.grey.shade100,
                child: CachedNetworkImage(
                  imageUrl: post.imageUrls.isNotEmpty
                      ? post.imageUrls.first
                      : post.imageUrl,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => const Center(
                    child: Icon(Icons.image_not_supported, color: Colors.grey),
                  ),
                ),
              ),

            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title for educational posts
                  if (post.postType == 'EDUCATIONAL' &&
                      post.title != null &&
                      post.title!.isNotEmpty) ...[
                    Text(
                      post.title!,
                      style: GoogleFonts.lexend(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: SoftModernTheme.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],

                  // Author + caption
                  RichText(
                    text: TextSpan(
                      style: GoogleFonts.lexend(
                        color: SoftModernTheme.textDark,
                        fontSize: 13,
                        height: 1.4,
                      ),
                      children: [
                        TextSpan(
                          text: '$displayName ',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        TextSpan(text: post.notes),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Footer: likes + timestamp
                  Row(
                    children: [
                      const Icon(
                        Icons.favorite_border,
                        size: 14,
                        color: SoftModernTheme.textSub,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${post.likesCount}',
                        style: GoogleFonts.lexend(
                          fontSize: 12,
                          color: SoftModernTheme.textSub,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      if (post.postType == 'EDUCATIONAL')
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: SoftModernTheme.sageGreen,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Shared Tip',
                            style: GoogleFonts.lexend(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: SoftModernTheme.forestGreen,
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
    ),
  );
}
}

// Sticky tab bar delegate
class _StickyTabDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  const _StickyTabDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(color: SoftModernTheme.creamBackground, child: tabBar);
  }

  @override
  bool shouldRebuild(_StickyTabDelegate old) => tabBar != old.tabBar;
}
