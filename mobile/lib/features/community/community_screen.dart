import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:mobile/core/theme/soft_modern_theme.dart';
import 'package:mobile/core/services/community_service.dart' as api;
import 'package:mobile/core/services/auth_service.dart';
import 'package:mobile/features/community/create_post_screen.dart';
import 'package:mobile/features/community/post_details_screen.dart';
import 'package:mobile/features/community/public_profile_screen.dart';
import 'package:mobile/features/auth/login_screen.dart';
import 'package:mobile/features/auth/signup_screen.dart';

// Community palette - delegates to SoftModernTheme
class _Palette {
  static const Color surface = SoftModernTheme.creamBackground;
  static const Color surfaceContainer = Color(
    0xFFEFEEE9,
  ); // subtle warm-gray, no theme equivalent
  static const Color surfaceContainerHigh = Color(0xFFE9E8E3);
  static const Color primary = SoftModernTheme.forestGreen;
  static const Color primaryContainer = SoftModernTheme.textDark;
  static const Color surfaceTint = SoftModernTheme.forestGreen;
  static const Color onPrimary = Colors.white;
  static const Color onSurface = SoftModernTheme.textDark;
  static const Color onSurfaceVariant = SoftModernTheme.textSub;
  static const Color outline = SoftModernTheme.textMuted;
  static const Color outlineVariant = Color(
    0xFFC1C9C1,
  ); // light border, no theme equivalent
  static const Color primaryFixed = SoftModernTheme.sageGreen;
  static const Color error = SoftModernTheme.dangerText;
}

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen>
    with SingleTickerProviderStateMixin {
  final _communityService = api.CommunityService();
  late TabController _tabController;

  // Pagination state — Ask Community
  final List<api.Post> _questionPosts = [];
  String? _questionCursor;
  bool _questionLoading = false;
  bool _questionInitialLoad = true;
  bool _questionHasError = false;
  final ScrollController _questionScrollController = ScrollController();

  // Pagination state — Share Tips
  final List<api.Post> _educationalPosts = [];
  String? _educationalCursor;
  bool _educationalLoading = false;
  bool _educationalInitialLoad = true;
  bool _educationalHasError = false;
  final ScrollController _educationalScrollController = ScrollController();

  // Interaction state
  Set<String> _likedPostIds = {};
  final Map<String, int> _likeCountDeltas = {};

  // Search state
  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;
  List<api.Post> _searchPostResults = [];
  List<api.PublicUser> _searchUserResults = [];
  bool _searchLoading = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadQuestionPosts();
    _loadEducationalPosts();
    _loadUserInteractions();
    _questionScrollController.addListener(_onQuestionScroll);
    _educationalScrollController.addListener(_onEducationalScroll);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _questionScrollController.removeListener(_onQuestionScroll);
    _questionScrollController.dispose();
    _educationalScrollController.removeListener(_onEducationalScroll);
    _educationalScrollController.dispose();
    _searchController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onQuestionScroll() {
    if (_questionScrollController.position.pixels >=
            _questionScrollController.position.maxScrollExtent - 200 &&
        !_questionLoading &&
        _questionCursor != null) {
      _loadMoreQuestionPosts();
    }
  }

  void _onEducationalScroll() {
    if (_educationalScrollController.position.pixels >=
            _educationalScrollController.position.maxScrollExtent - 200 &&
        !_educationalLoading &&
        _educationalCursor != null) {
      _loadMoreEducationalPosts();
    }
  }

  Future<void> _loadUserInteractions() async {
    final user = AuthService().currentUser;
    if (user == null) return;
    try {
      final interactions = await _communityService.getUserInteractions();
      final liked = interactions['liked'] ?? {};
      final favorited = interactions['favorited'] ?? {};
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList('saved_posts')?.toSet() ?? {};

      if (mounted) {
        setState(() {
          _likedPostIds = liked;
        });
      }

      final toMigrate = {
        ...saved,
        ...favorited,
      }.where((postId) => postId.isNotEmpty && !liked.contains(postId)).toSet();
      if (saved.isNotEmpty || favorited.isNotEmpty) {
        unawaited(
          _migrateSavedAndFavoritesToLikes(saved, favorited, toMigrate),
        );
      }
    } catch (_) {
      // Interaction migration is best-effort and should never block the feed.
    }
  }

  Future<void> _migrateSavedAndFavoritesToLikes(
    Set<String> saved,
    Set<String> favorited,
    Set<String> toMigrate,
  ) async {
    try {
      final migrated = <String>{};
      final failed = <String>{};

      for (final postId in toMigrate) {
        final success = await _communityService.interactPost(postId, 'LIKE');
        if (success) {
          migrated.add(postId);
          if (mounted) {
            setState(() {
              _likedPostIds.add(postId);
              _likeCountDeltas[postId] = (_likeCountDeltas[postId] ?? 0) + 1;
            });
          }
        } else {
          failed.add(postId);
        }
      }

      final prefs = await SharedPreferences.getInstance();
      final remainingSaved = saved.where(failed.contains).toList();
      if (remainingSaved.isEmpty) {
        await prefs.remove('saved_posts');
      } else {
        await prefs.setStringList('saved_posts', remainingSaved);
      }

      for (final postId in favorited) {
        if (_likedPostIds.contains(postId) || migrated.contains(postId)) {
          await _communityService.interactPost(postId, 'UNFAVORITE');
        }
      }
    } catch (_) {}
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    if (query.trim().length < 2) {
      setState(() {
        _isSearching = false;
        _searchPostResults = [];
        _searchUserResults = [];
      });
      return;
    }
    _debounceTimer = Timer(
      const Duration(milliseconds: 400),
      () => _runSearch(query.trim()),
    );
  }

  Future<void> _runSearch(String query) async {
    setState(() {
      _isSearching = true;
      _searchLoading = true;
    });
    final results = await Future.wait([
      _communityService.searchPosts(query),
      _communityService.searchUsers(query),
    ]);
    if (mounted) {
      setState(() {
        _searchPostResults = results[0] as List<api.Post>;
        _searchUserResults = results[1] as List<api.PublicUser>;
        _searchLoading = false;
      });
    }
  }

  int _displayLikeCount(api.Post post) {
    final count = post.likesCount + (_likeCountDeltas[post.id] ?? 0);
    return count < 0 ? 0 : count;
  }

  // Question Posts
  Future<void> _loadQuestionPosts() async {
    setState(() {
      _questionLoading = true;
      _questionHasError = false;
      _questionInitialLoad = _questionPosts.isEmpty;
    });
    try {
      final page = await _communityService.getPostsPaginated();
      if (mounted) {
        setState(() {
          _questionPosts.clear();
          _questionPosts.addAll(
            page.posts.where((p) => p.postType != 'EDUCATIONAL'),
          );
          _questionCursor = page.nextCursor;
          _questionLoading = false;
          _questionInitialLoad = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _questionLoading = false;
          _questionHasError = true;
          _questionInitialLoad = false;
        });
      }
    }
  }

  Future<void> _loadMoreQuestionPosts() async {
    if (_questionLoading || _questionCursor == null) return;
    setState(() => _questionLoading = true);
    try {
      final page = await _communityService.getPostsPaginated(
        cursor: _questionCursor,
      );
      if (mounted) {
        setState(() {
          _questionPosts.addAll(
            page.posts.where((p) => p.postType != 'EDUCATIONAL'),
          );
          _questionCursor = page.nextCursor;
          _questionLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _questionLoading = false);
    }
  }

  // Educational Posts
  Future<void> _loadEducationalPosts() async {
    setState(() {
      _educationalLoading = true;
      _educationalHasError = false;
      _educationalInitialLoad = _educationalPosts.isEmpty;
    });
    try {
      final page = await _communityService.getPostsPaginated(
        type: 'EDUCATIONAL',
      );
      if (mounted) {
        setState(() {
          _educationalPosts.clear();
          _educationalPosts.addAll(page.posts);
          _educationalCursor = page.nextCursor;
          _educationalLoading = false;
          _educationalInitialLoad = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _educationalLoading = false;
          _educationalHasError = true;
          _educationalInitialLoad = false;
        });
      }
    }
  }

  Future<void> _loadMoreEducationalPosts() async {
    if (_educationalLoading || _educationalCursor == null) return;
    setState(() => _educationalLoading = true);
    try {
      final page = await _communityService.getPostsPaginated(
        type: 'EDUCATIONAL',
        cursor: _educationalCursor,
      );
      if (mounted) {
        setState(() {
          _educationalPosts.addAll(page.posts);
          _educationalCursor = page.nextCursor;
          _educationalLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _educationalLoading = false);
    }
  }

  // Interactions
  Future<void> _toggleLike(String postId) async {
    final isLiked = _likedPostIds.contains(postId);
    final delta = isLiked ? -1 : 1;
    setState(() {
      if (isLiked) {
        _likedPostIds.remove(postId);
      } else {
        _likedPostIds.add(postId);
      }
      _likeCountDeltas[postId] = (_likeCountDeltas[postId] ?? 0) + delta;
    });

    final success = await _communityService.interactPost(
      postId,
      isLiked ? 'UNLIKE' : 'LIKE',
    );

    if (!success && mounted) {
      setState(() {
        if (isLiked) {
          _likedPostIds.add(postId);
        } else {
          _likedPostIds.remove(postId);
        }
        _likeCountDeltas[postId] = (_likeCountDeltas[postId] ?? 0) - delta;
      });
    }
  }

  Future<void> _toggleTipEndorse(String postId) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await _communityService.endorseTip(postId);
    if (!mounted) return;
    if (result['success'] == true) {
      await _loadEducationalPosts();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            result['message']?.toString() ?? 'Tip endorsement updated.',
          ),
          backgroundColor: SoftModernTheme.forestGreen,
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            result['message']?.toString() ?? 'Failed to endorse tip.',
          ),
          backgroundColor: SoftModernTheme.dangerRed,
        ),
      );
    }
  }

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
                  Icons.forum_outlined,
                  size: 56,
                  color: _Palette.primary,
                ),
                const SizedBox(height: 20),
                Text(
                  "Community Feed",
                  style: GoogleFonts.bitter(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: _Palette.onSurface,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Connect with botanists, local researchers, and fellow foragers to discuss plant safety.",
                  textAlign: TextAlign.center,
                  style: GoogleFonts.lexend(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: _Palette.onSurfaceVariant,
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
                      color: _Palette.outlineVariant.withValues(alpha: 0.5),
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
                      _buildCommunityBenefitRow(
                        Icons.photo_library_outlined,
                        "Share Sightings & Queries",
                        "Post plant photos to ask the community for identification help.",
                      ),
                      const Divider(height: 20, thickness: 0.8),
                      _buildCommunityBenefitRow(
                        Icons.verified_outlined,
                        "Expert Toxicity Assessments",
                        "Receive verified feedback from PRC-accredited botanists.",
                      ),
                      const Divider(height: 20, thickness: 0.8),
                      _buildCommunityBenefitRow(
                        Icons.shield_outlined,
                        "Hazard Alerts",
                        "Get timely warnings about poisonous species in your region.",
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
                      backgroundColor: _Palette.primary,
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
                        color: _Palette.primary.withValues(alpha: 0.4),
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
                        color: _Palette.primary,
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

  Widget _buildCommunityBenefitRow(IconData icon, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 20, color: _Palette.primary),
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
                  color: _Palette.onSurface,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: GoogleFonts.lexend(
                  fontSize: 12,
                  color: _Palette.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService().isAuthenticated) {
      return Scaffold(
        backgroundColor: _Palette.surface,
        body: _buildLoginPrompt(context),
      );
    }
    final onExpertTab = _tabController.index == 1;
    final showFab = AuthService().isAuthenticated;

    return Scaffold(
      backgroundColor: _Palette.surface,
      floatingActionButton: showFab
          ? Padding(
              padding: const EdgeInsets.only(bottom: 100),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_Palette.primary, _Palette.primaryContainer],
                  ),
                  borderRadius: BorderRadius.circular(9999),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x2614422C),
                      blurRadius: 40,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9999),
                    onTap: () async {
                      final authService = AuthService();
                      if (!authService.isAuthenticated) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text("Please log in to post."),
                              backgroundColor: SoftModernTheme.dangerRed,
                            ),
                          );
                        }
                        return;
                      }
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => CreatePostScreen(
                            initialIsEducational: onExpertTab,
                          ),
                        ),
                      );
                      if (result == true) {
                        _loadQuestionPosts();
                        _loadEducationalPosts();
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 18,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.local_florist,
                            color: _Palette.onPrimary,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            onExpertTab ? "SHARE TIP" : "ASK COMMUNITY",
                            style: GoogleFonts.lexend(
                              color: _Palette.onPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                              letterSpacing: 2.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ).animate().scale(delay: 200.ms, curve: Curves.elasticOut),
            )
          : null,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          // Editorial Header
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 60, 28, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Community\nFeed",
                    style: GoogleFonts.lexend(
                      fontSize: 42,
                      fontWeight: FontWeight.w400,
                      color: _Palette.primary,
                      height: 1.05,
                      letterSpacing: -1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Search bar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 20, 28, 8),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                style: GoogleFonts.lexend(
                  fontSize: 14,
                  color: _Palette.onSurface,
                ),
                decoration: InputDecoration(
                  hintText: 'Search posts or people...',
                  hintStyle: GoogleFonts.lexend(
                    color: _Palette.outline,
                    fontSize: 14,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: _Palette.onSurfaceVariant,
                    size: 20,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.clear_rounded,
                            color: _Palette.onSurfaceVariant,
                            size: 18,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            _onSearchChanged('');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: _Palette.surfaceContainer,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: _Palette.surfaceTint,
                      width: 2,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 0),
                ),
              ),
            ),
          ),

          // Tab bar
          SliverPersistentHeader(
            pinned: true,
            delegate: _StickyTabBarDelegate(
              TabBar(
                controller: _tabController,
                onTap: (_) => setState(() {}), // update FAB label
                indicatorColor: _Palette.primary,
                indicatorWeight: 3,
                indicatorSize: TabBarIndicatorSize.label,
                labelColor: _Palette.primary,
                unselectedLabelColor: _Palette.onSurfaceVariant.withValues(
                  alpha: 0.5,
                ),
                labelStyle: GoogleFonts.lexend(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  letterSpacing: 2.0,
                ),
                unselectedLabelStyle: GoogleFonts.lexend(
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                  letterSpacing: 2.0,
                ),
                dividerColor: _Palette.outlineVariant.withValues(alpha: 0.25),
                tabs: const [
                  Tab(text: "ASK COMMUNITY"),
                  Tab(text: "SHARE TIPS"),
                ],
              ),
            ),
          ),
        ],
        body: _isSearching
            ? _buildSearchResults()
            : TabBarView(
                controller: _tabController,
                children: [
                  // Tab 1: Ask Community (Questions)
                  RefreshIndicator(
                    onRefresh: _loadQuestionPosts,
                    color: _Palette.primary,
                    child: _buildFeedList(
                      posts: _questionPosts,
                      isLoading: _questionLoading,
                      hasError: _questionHasError,
                      initialLoad: _questionInitialLoad,
                      nextCursor: _questionCursor,
                      scrollController: _questionScrollController,
                      onRefresh: _loadQuestionPosts,
                      emptyMessage: "No questions yet. Ask one!",
                    ),
                  ),

                  // Tab 2: Share Tips (Educational)
                  RefreshIndicator(
                    onRefresh: _loadEducationalPosts,
                    color: _Palette.primary,
                    child: _buildFeedList(
                      posts: _educationalPosts,
                      isLoading: _educationalLoading,
                      hasError: _educationalHasError,
                      initialLoad: _educationalInitialLoad,
                      nextCursor: _educationalCursor,
                      scrollController: _educationalScrollController,
                      onRefresh: _loadEducationalPosts,
                      emptyMessage: "No shared tips yet.",
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildFeedList({
    required List<api.Post> posts,
    required bool isLoading,
    required bool hasError,
    required bool initialLoad,
    required String? nextCursor,
    required ScrollController scrollController,
    required Future<void> Function() onRefresh,
    required String emptyMessage,
  }) {
    if (initialLoad && isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: _Palette.primary),
      );
    }

    if (hasError && posts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 48,
              color: _Palette.outline.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Failed to load posts',
              style: GoogleFonts.lexend(color: _Palette.outline),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_Palette.primary, _Palette.primaryContainer],
                ),
                borderRadius: BorderRadius.circular(9999),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(9999),
                  onTap: onRefresh,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    child: Text(
                      'RETRY',
                      style: GoogleFonts.lexend(
                        color: _Palette.onPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                        letterSpacing: 2.0,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (posts.isEmpty) {
      return Center(
        child: Text(
          emptyMessage,
          style: GoogleFonts.lexend(
            color: _Palette.onSurfaceVariant,
            fontSize: 15,
          ),
        ),
      );
    }

    return ListView.builder(
      controller: scrollController,
      addAutomaticKeepAlives: false,
      addRepaintBoundaries: true,
      padding: const EdgeInsets.only(top: 8, bottom: 120),
      itemCount: posts.length + (nextCursor != null ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == posts.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: CircularProgressIndicator(color: _Palette.primary),
            ),
          );
        }
        final post = posts[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _PostCard(
            post: post,
            onRefresh: onRefresh,
            isLiked: _likedPostIds.contains(post.id),
            likeCount: _displayLikeCount(post),
            onToggleLike: () => _toggleLike(post.id),
            onEndorseTip: () => _toggleTipEndorse(post.id),
          ),
        );
      },
    );
  }

  Widget _buildSearchResults() {
    if (_searchLoading) {
      return const Center(
        child: CircularProgressIndicator(color: _Palette.primary),
      );
    }

    final hasUsers = _searchUserResults.isNotEmpty;
    final hasPosts = _searchPostResults.isNotEmpty;

    if (!hasUsers && !hasPosts) {
      return Center(
        child: Text(
          'No results for "${_searchController.text}"',
          style: GoogleFonts.lexend(
            color: _Palette.onSurfaceVariant,
            fontSize: 15,
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 120),
      children: [
        // Users row
        if (hasUsers) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 20, 28, 10),
            child: Text(
              'PEOPLE',
              style: GoogleFonts.lexend(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: _Palette.onSurfaceVariant,
                letterSpacing: 2.0,
              ),
            ),
          ),
          SizedBox(
            height: 96,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _searchUserResults.length,
              itemBuilder: (context, index) {
                final u = _searchUserResults[index];
                return Semantics(
                  label: 'View ${u.name} profile',
                  button: true,
                  child: GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PublicProfileScreen(userId: u.userId),
                      ),
                    ),
                    child: Container(
                      width: 72,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: _Palette.primaryFixed,
                            backgroundImage: u.profilePictureUrl != null
                                ? NetworkImage(u.profilePictureUrl!)
                                : null,
                            child: u.profilePictureUrl == null
                                ? Text(
                                    u.name.isNotEmpty
                                        ? u.name[0].toUpperCase()
                                        : '?',
                                    style: GoogleFonts.lexend(
                                      color: _Palette.primary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            u.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.lexend(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _Palette.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Posts
        if (hasPosts) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 8, 28, 10),
            child: Text(
              'POSTS',
              style: GoogleFonts.lexend(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: _Palette.onSurfaceVariant,
                letterSpacing: 2.0,
              ),
            ),
          ),
          ...List.generate(_searchPostResults.length, (index) {
            final post = _searchPostResults[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 48),
              child: _PostCard(
                post: post,
                onRefresh: () => _runSearch(_searchController.text),
                isLiked: _likedPostIds.contains(post.id),
                likeCount: _displayLikeCount(post),
                onToggleLike: () => _toggleLike(post.id),
                onEndorseTip: () => _toggleTipEndorse(post.id),
              ),
            );
          }),
        ],
      ],
    );
  }
}

// Sticky Tab Bar
class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  _StickyTabBarDelegate(this.tabBar);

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
    return Container(color: _Palette.surface, child: tabBar);
  }

  @override
  bool shouldRebuild(_StickyTabBarDelegate oldDelegate) =>
      tabBar != oldDelegate.tabBar;
}

// Post Card - Editorial Botanical Style
class _PostCard extends StatelessWidget {
  final api.Post post;
  final VoidCallback onRefresh;
  final bool isLiked;
  final int likeCount;
  final VoidCallback onToggleLike;
  final VoidCallback onEndorseTip;

  const _PostCard({
    required this.post,
    required this.onRefresh,
    required this.isLiked,
    required this.likeCount,
    required this.onToggleLike,
    required this.onEndorseTip,
  });

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;
    final canDelete = (user?.role == 'Admin') || (user?.id == post.userId);
    final displayName = (post.userId == user?.id)
        ? (user?.name ?? 'You')
        : (post.userName ?? 'Plant Lover');
    final isTip = post.postType == 'EDUCATIONAL';
    final isExpertVerifiedTip =
        post.tipStatus == 'EXPERT_VERIFIED' ||
        post.tipStatus == 'EXPERT_AUTHORED';
    final canEndorseTip =
        isTip &&
        post.userId != user?.id &&
        !isExpertVerifiedTip &&
        (AuthService().isExpert || user?.role == 'Admin');
    final hasEndorsedTip =
        user != null && post.expertTipEndorsedBy.contains(user.id);

    // Determine overlay title — use plantName or title if available
    final overlayTitle = post.title ?? '';

    final card = Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _Palette.outlineVariant.withValues(alpha: 0.3),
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
            // 1. Editorial Header Row
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  // Avatar — tappable to view public profile
                  Semantics(
                    label: 'View ${post.userName ?? 'user'} profile',
                    button: true,
                    child: GestureDetector(
                      onTap: post.userId.isNotEmpty
                          ? () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    PublicProfileScreen(userId: post.userId),
                              ),
                            )
                          : null,
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: _Palette.surfaceContainer,
                        backgroundImage: post.userPhotoUrl != null
                            ? NetworkImage(post.userPhotoUrl!)
                            : null,
                        child: post.userPhotoUrl == null
                            ? Text(
                                (displayName)[0].toUpperCase(),
                                style: GoogleFonts.lexend(
                                  color: _Palette.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),

                  // Name + time
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                displayName.toUpperCase(),
                                style: GoogleFonts.lexend(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  color: _Palette.onSurface,
                                  letterSpacing: 1.2,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (post.userRole == 'Expert' ||
                                post.userRole == 'Admin')
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Icon(
                                  Icons.verified,
                                  size: 14,
                                  color: _Palette.primary.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          _formatDate(post.timestamp),
                          style: GoogleFonts.lexend(
                            fontSize: 10,
                            color: _Palette.onSurfaceVariant.withValues(
                              alpha: 0.7,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Three-dot menu
                  Semantics(
                    label: 'Post options',
                    button: true,
                    child: GestureDetector(
                      onTap: () => _showOptions(context, canDelete),
                      child: Icon(
                        Icons.more_horiz,
                        color: _Palette.primary.withValues(alpha: 0.4),
                        size: 22,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Caption / Question / Notes text (Above image, like Facebook)
            if (post.notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  post.notes,
                  style: GoogleFonts.lexend(
                    color: _Palette.onSurface,
                    fontSize: 13,
                    height: 1.4,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

            // 3. Compact Image with gradient overlay
            Stack(
              children: [
                // Image Carousel (swipeable)
                _PostImageCarousel(
                  imageUrls: post.imageUrls.isNotEmpty
                      ? post.imageUrls
                      : [post.imageUrl],
                ),

                // Gradient + title — IgnorePointer so swipes pass through to PageView
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.center,
                          colors: [
                            Colors.black.withValues(alpha: 0.4),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Title overlay at bottom-left
                if (overlayTitle.isNotEmpty)
                  Positioned(
                    bottom: 12,
                    left: 14,
                    right: 14,
                    child: IgnorePointer(
                      child: Text(
                        overlayTitle,
                        style: GoogleFonts.lexend(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          fontStyle: FontStyle.italic,
                          color: Colors.white,
                          height: 1.1,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            ),

            // 3b. AI Botanical Insight Badge (Ask Community & Specimen Insight)
            if (post.aiInsight != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: SoftModernTheme.forestGreen.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.auto_awesome,
                            size: 13,
                            color: SoftModernTheme.forestGreen,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'BOTANICAL AI INSIGHT',
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.lexend(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: SoftModernTheme.forestGreen,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (post.aiInsight!['found_in_database'] == true)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: SoftModernTheme.forestGreen.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'In Catalog',
                                style: GoogleFonts.lexend(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: SoftModernTheme.forestGreen,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${post.aiInsight!['common_name'] ?? post.aiInsight!['scientific_name'] ?? 'Identified Plant'}',
                        style: GoogleFonts.bitter(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: SoftModernTheme.textDark,
                        ),
                      ),
                      Text(
                        '${post.aiInsight!['scientific_name'] ?? ''} • Danger: ${(post.aiInsight!['danger_level'] ?? 'unknown').toString().toUpperCase()}',
                        style: GoogleFonts.lexend(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: SoftModernTheme.textSub,
                        ),
                      ),
                      if ((post.aiInsight!['description'] ?? '').toString().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          post.aiInsight!['description'],
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.lexend(
                            fontSize: 11.5,
                            color: SoftModernTheme.textDark.withValues(alpha: 0.85),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

            // 4. Action row below image
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  // Comment count
                  Semantics(
                    label: 'View comments',
                    button: true,
                    child: GestureDetector(
                      onTap: () => _navigateToDetails(context),
                      child: Row(
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 17,
                            color: _Palette.onSurface.withValues(alpha: 0.7),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'COMMENTS',
                            style: GoogleFonts.lexend(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                              color: _Palette.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 18),
                  // Like button
                  Semantics(
                    label: isLiked ? 'Unlike post' : 'Like post',
                    button: true,
                    child: GestureDetector(
                      onTap: onToggleLike,
                      child: Row(
                        children: [
                          Icon(
                            isLiked ? Icons.favorite : Icons.favorite_border,
                            color: isLiked
                                ? Colors.redAccent
                                : _Palette.onSurface.withValues(alpha: 0.7),
                            size: 17,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$likeCount',
                            style: GoogleFonts.lexend(
                              color: _Palette.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                              fontSize: 10,
                              letterSpacing: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (isTip && post.tipStatus != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isExpertVerifiedTip
                            ? _Palette.primaryFixed
                            : _Palette.surfaceContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isExpertVerifiedTip
                            ? 'EXPERT VERIFIED'
                            : 'COMMUNITY TIP',
                        style: GoogleFonts.lexend(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: isExpertVerifiedTip
                              ? _Palette.primary
                              : _Palette.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            if (canEndorseTip)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Semantics(
                  label: hasEndorsedTip
                      ? 'Remove expert endorsement from tip'
                      : 'Endorse tip as expert',
                  button: true,
                  child: GestureDetector(
                    onTap: onEndorseTip,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: hasEndorsedTip
                            ? _Palette.primary
                            : _Palette.primaryFixed.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _Palette.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            hasEndorsedTip
                                ? Icons.verified_rounded
                                : Icons.verified_outlined,
                            size: 16,
                            color: hasEndorsedTip
                                ? Colors.white
                                : _Palette.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            hasEndorsedTip
                                ? 'Endorsed (${post.expertTipEndorsements})'
                                : 'Expert Endorse (${post.expertTipEndorsements})',
                            style: GoogleFonts.lexend(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: hasEndorsedTip
                                  ? Colors.white
                                  : _Palette.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // 5. Location footer
            if (post.location.isNotEmpty && post.location != 'Unknown')
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Row(
                  children: [
                    Icon(Icons.place, size: 11, color: _Palette.outline),
                    const SizedBox(width: 3),
                    Text(
                      post.location.toUpperCase(),
                      style: GoogleFonts.lexend(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: _Palette.outline,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );

    if (kIsWeb) return card;
    return card
        .animate()
        .fadeIn(duration: 400.ms)
        .slideY(begin: 0.08, end: 0, curve: Curves.easeOut);
  }

  void _navigateToDetails(BuildContext context) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => PostDetailsScreen(post: post)),
    );
    if (result == true) {
      onRefresh();
    }
  }

  void _showOptions(BuildContext context, bool canDelete) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _Palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: _Palette.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              if (canDelete)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    color: _Palette.error,
                  ),
                  title: Text(
                    'Delete Post',
                    style: GoogleFonts.lexend(
                      color: _Palette.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _showDeleteDialog(context, post);
                  },
                ),
              if (!canDelete)
                ListTile(
                  leading: const Icon(
                    Icons.flag_outlined,
                    color: SoftModernTheme.cautionText,
                  ),
                  title: Text(
                    'Report Post',
                    style: GoogleFonts.lexend(
                      fontWeight: FontWeight.w600,
                      color: _Palette.onSurface,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _showReportDialog(context, post);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showReportDialog(BuildContext context, api.Post post) async {
    final reasons = [
      'It\'s spam',
      'Nudity or sexual activity',
      'Hate speech or symbols',
      'Violence or dangerous organizations',
      'Bullying or harassment',
      'False information',
      'Scam or fraud',
      'Something else',
    ];

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Report Post',
          style: GoogleFonts.lexend(
            fontWeight: FontWeight.w700,
            color: _Palette.onSurface,
          ),
        ),
        backgroundColor: _Palette.surface,
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: reasons.length,
            itemBuilder: (context, index) {
              return ListTile(
                title: Text(
                  reasons[index],
                  style: GoogleFonts.lexend(
                    fontSize: 14,
                    color: _Palette.onSurface,
                  ),
                ),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  Navigator.pop(context);
                  try {
                    final user = AuthService().currentUser;
                    if (user == null) return;

                    await api.CommunityService().reportSubmission(
                      post.id,
                      user.id,
                      reasons[index],
                    );

                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('Thanks for reporting this post.'),
                        backgroundColor: SoftModernTheme.forestGreen,
                      ),
                    );
                  } catch (e) {
                    final msg = e.toString();
                    if (msg.contains('already reported')) {
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('You have already reported this post.'),
                          backgroundColor: SoftModernTheme.cautionText,
                        ),
                      );
                    } else {
                      messenger.showSnackBar(
                        SnackBar(content: Text('Failed to report post.')),
                      );
                    }
                  }
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(color: _Palette.outline),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays > 7) {
      return "${date.day}/${date.month}/${date.year}";
    } else if (diff.inDays > 0) {
      return '${diff.inDays}d ago';
    } else if (diff.inHours > 0) {
      return '${diff.inHours}h ago';
    } else if (diff.inMinutes > 0) {
      return '${diff.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  void _showDeleteDialog(BuildContext context, api.Post post) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _Palette.surface,
        title: Text(
          'Delete Post?',
          style: GoogleFonts.lexend(
            fontWeight: FontWeight.w700,
            color: _Palette.onSurface,
          ),
        ),
        content: Text(
          'This will permanently delete this post and all its comments. This action cannot be undone.',
          style: GoogleFonts.lexend(
            color: _Palette.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(color: _Palette.outline),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Deleting post...'),
                  duration: Duration(seconds: 1),
                ),
              );

              final service = api.CommunityService();
              final success = await service.deleteSubmission(post.id);

              if (context.mounted) {
                if (success) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Post deleted successfully'),
                      backgroundColor: SoftModernTheme.forestGreen,
                    ),
                  );
                  onRefresh();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Failed to delete post'),
                      backgroundColor: SoftModernTheme.dangerRed,
                    ),
                  );
                }
              }
            },
            style: TextButton.styleFrom(foregroundColor: _Palette.error),
            child: Text(
              'Delete',
              style: GoogleFonts.lexend(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

// Post Image Carousel
class _PostImageCarousel extends StatefulWidget {
  final List<String> imageUrls;

  const _PostImageCarousel({required this.imageUrls});

  @override
  State<_PostImageCarousel> createState() => _PostImageCarouselState();
}

class _PostImageCarouselState extends State<_PostImageCarousel> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 280,
      width: double.infinity,
      color: _Palette.surfaceContainerHigh,
      child: Stack(
        children: [
          PageView.builder(
            itemCount: widget.imageUrls.length,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            itemBuilder: (context, index) {
              return CachedNetworkImage(
                imageUrl: widget.imageUrls[index],
                fit: BoxFit.cover,
                width: double.infinity,
                height: 280,
                memCacheWidth: 700,
                memCacheHeight: 500,
                maxWidthDiskCache: 1000,
                maxHeightDiskCache: 1000,
                errorWidget: (c, u, e) => Container(
                  color: _Palette.surfaceContainerHigh,
                  child: const Center(
                    child: Icon(
                      Icons.image_not_supported,
                      color: _Palette.outline,
                      size: 40,
                    ),
                  ),
                ),
              );
            },
          ),
          if (widget.imageUrls.length > 1)
            Positioned(
              bottom: 12,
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
      ),
    );
  }
}
