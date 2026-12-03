import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../dashboard/dashboard_screen.dart';
import '../community/community_screen.dart';
import '../verification/verification_screen.dart';
import '../profile/profile_screen.dart';
import '../camera/camera_screen.dart';
import '../notifications/notifications_screen.dart';
import '../tflite/classifier.dart';
import '../tflite/result_screen.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/soft_modern_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  int _unreadCount = 0;
  bool get _isExpert => AuthService().isExpert;

  List<Widget> get _screens => [
    DashboardScreen(
      key: ValueKey(_dashboardRefreshKey),
      onProfileTap: () => switchTab(_isExpert ? 4 : 3),
    ),
    const CommunityScreen(),
    const SizedBox(), // Placeholder for Camera
    if (_isExpert) const VerificationScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showDisclaimerIfNeeded();
      _fetchUnreadCount();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AuthService().checkBanStatus();
      _fetchUnreadCount();
    }
  }

  Future<void> _fetchUnreadCount() async {
    if (!AuthService().isAuthenticated) return;
    try {
      final result = await NotificationService().getNotifications();
      if (mounted) {
        setState(() {
          _unreadCount = result['unread_count'] as int? ?? 0;
        });
      }
    } catch (_) {}
  }

  Future<void> _showDisclaimerIfNeeded() async {
    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: SoftModernTheme.creamBackground,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: SoftModernTheme.forestGreen,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Disclaimer',
                  style: GoogleFonts.lexend(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: SoftModernTheme.textDark,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'PlanToxiFind is designed for educational purposes only.\n\n'
            'The plant identification and toxicity information provided by this app should not be considered medical or professional advice. '
            'Results may not always be accurate.\n\n'
            'Please consult qualified professionals (e.g., doctors, botanists, or toxicologists) before making any decisions related to plant toxicity or health concerns.\n\n'
            'By continuing, you acknowledge that you have read and agree to our Terms of Service and Privacy Policy.',
            style: GoogleFonts.lexend(
              fontSize: 13,
              color: SoftModernTheme.textSub,
              height: 1.5,
            ),
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  if (context.mounted) Navigator.pop(context);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: SoftModernTheme.forestGreen,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  'I Understand & Agree',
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
  }

  /// Public method for child widgets to switch tabs
  void switchTab(int index) {
    _onTabSelected(index);
  }

  int _dashboardRefreshKey = 0;
  bool _isNavigatingToCamera = false;

  void _onTabSelected(int index) {
    final cameraIndex = 2;
    if (index == cameraIndex) {
      if (_isNavigatingToCamera) return; // Prevent double-tap race condition
      if (kIsWeb) {
        _startWebCapture(context);
        return;
      }
      _isNavigatingToCamera = true;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const CameraScreen()),
      ).then((_) {
        _isNavigatingToCamera = false;
        // Force dashboard rebuild to reload recent scans
        if (mounted) setState(() => _dashboardRefreshKey++);
      });
    } else {
      setState(() => _currentIndex = index);
    }
  }

  Future<void> _startWebCapture(BuildContext context) async {
    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
      );
      if (image == null || !context.mounted) return;

      final classifier = Classifier();
      await classifier.loadModel();
      final result = await classifier.predict(image.path);
      if (!context.mounted) return;

      final rawConf = (result['confidence'] as num?)?.toDouble() ?? 0.0;
      final top3 = (result['top3'] as List?)?.cast<Map<String, dynamic>>();

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ResultScreen(
            imagePath: image.path,
            tfliteLabel: result['label'] ?? 'Unknown',
            tfliteConfidence: rawConf,
            tfliteTop3: top3,
          ),
        ),
      );
      if (mounted) setState(() => _dashboardRefreshKey++);
    } catch (e) {
      debugPrint('Error during web camera capture: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 800;

    if (isDesktop) {
      return Scaffold(
        backgroundColor: SoftModernTheme.creamBackground,
        body: Row(
          children: [
            // Desktop Sidebar Navigation
            _DesktopSidebar(
              currentIndex: _currentIndex,
              onTap: _onTabSelected,
              isExpert: _isExpert,
              unreadCount: _unreadCount,
              onNotificationTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationsScreen(),
                  ),
                );
                _fetchUnreadCount();
              },
            ),

            // Desktop Main Content
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: _screens[_currentIndex],
                ),
              ),
            ),
          ],
        ),
      );
    }

    // Mobile Layout
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          // Main Content
          Positioned.fill(child: _screens[_currentIndex]),

          // Floating Bottom Navigation Bar
          Positioned(
            left: 20,
            right: 20,
            bottom: 24,
            child: _BottomNavBar(
              currentIndex: _currentIndex,
              onTap: _onTabSelected,
              isExpert: _isExpert,
            ),
          ),
        ],
      ),
    );
  }
}

// Desktop Sidebar
class _DesktopSidebar extends StatelessWidget {
  final int currentIndex;
  final Function(int) onTap;
  final bool isExpert;
  final int unreadCount;
  final VoidCallback onNotificationTap;

  const _DesktopSidebar({
    required this.currentIndex,
    required this.onTap,
    required this.isExpert,
    required this.unreadCount,
    required this.onNotificationTap,
  });

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;

    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: SoftModernTheme.surfaceWhite,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(4, 0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header / Logo
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: SoftModernTheme.forestGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Image.asset(
                    'assets/logo.png',
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(width: 14),
                Text(
                  'PlanToxiFind',
                  style: GoogleFonts.bitter(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: SoftModernTheme.textDark,
                  ),
                ),
              ],
            ),
          ),

          // Scan Plant Action Card
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: InkWell(
              onTap: () => onTap(2),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: SoftModernTheme.forestGreen,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: SoftModernTheme.forestGreen.withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.filter_center_focus_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AI Scanner',
                            style: GoogleFonts.lexend(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Identify Plant',
                            style: GoogleFonts.lexend(
                              fontSize: 10,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      color: Colors.white70,
                      size: 14,
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Navigation Links
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _SidebarNavItem(
                  icon: Icons.grid_view_rounded,
                  label: 'Dashboard',
                  isSelected: currentIndex == 0,
                  onTap: () => onTap(0),
                ),
                _SidebarNavItem(
                  icon: Icons.forum_outlined,
                  label: 'Community Feed',
                  isSelected: currentIndex == 1,
                  onTap: () => onTap(1),
                ),
                if (isExpert)
                  _SidebarNavItem(
                    icon: Icons.verified_user_outlined,
                    label: 'Expert Verification',
                    isSelected: currentIndex == 3,
                    onTap: () => onTap(3),
                  ),
                _SidebarNavItem(
                  icon: Icons.notifications_outlined,
                  label: 'Notifications',
                  isSelected: false,
                  badgeCount: unreadCount,
                  onTap: onNotificationTap,
                ),
                _SidebarNavItem(
                  icon: Icons.person_outline_rounded,
                  label: 'My Profile',
                  isSelected: currentIndex == (isExpert ? 4 : 3),
                  onTap: () => onTap(isExpert ? 4 : 3),
                ),
              ],
            ),
          ),

          // User Profile Card at Bottom
          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SoftModernTheme.creamBackground,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: SoftModernTheme.forestGreen,
                    backgroundImage: user?.photoUrl != null &&
                            user!.photoUrl!.isNotEmpty
                        ? NetworkImage(user.photoUrl!)
                        : null,
                    child: user?.photoUrl == null || user!.photoUrl!.isEmpty
                        ? Text(
                            (user?.name.isNotEmpty == true)
                                ? user!.name[0].toUpperCase()
                                : 'U',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Explorer',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.lexend(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: SoftModernTheme.textDark,
                          ),
                        ),
                        Text(
                          isExpert ? 'Verified Expert' : 'Botanist Explorer',
                          style: GoogleFonts.lexend(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: isExpert
                                ? SoftModernTheme.forestGreen
                                : SoftModernTheme.textSub,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final int badgeCount;

  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = SoftModernTheme.forestGreen;
    final inactiveColor = SoftModernTheme.textSub;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? SoftModernTheme.forestGreen.withValues(alpha: 0.1)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: isSelected ? activeColor : inactiveColor,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.lexend(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? activeColor : SoftModernTheme.textDark,
                  ),
                ),
              ),
              if (badgeCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: SoftModernTheme.dangerRed,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badgeCount > 9 ? '9+' : '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// Mobile Floating Navigation Bar
class _BottomNavBar extends StatelessWidget {
  final int currentIndex;
  final Function(int) onTap;
  final bool isExpert;

  const _BottomNavBar({
    required this.currentIndex,
    required this.onTap,
    required this.isExpert,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      decoration: BoxDecoration(
        color: SoftModernTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            Expanded(
              child: _NavIcon(
                icon: Icons.grid_view_rounded,
                label: "Home",
                isSelected: currentIndex == 0,
                onTap: () => onTap(0),
              ),
            ),
            Expanded(
              child: _NavIcon(
                icon: Icons.forum_outlined,
                label: "Community",
                isSelected: currentIndex == 1,
                onTap: () => onTap(1),
              ),
            ),
            Expanded(
              child: Semantics(
                label: 'Scan plant',
                button: true,
                child: _PressScaleTap(
                  onTap: () => onTap(2),
                  child: SizedBox(
                    height: 76,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: SoftModernTheme.forestGreen,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: SoftModernTheme.forestGreen
                                    .withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.filter_center_focus_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Scan',
                          style: GoogleFonts.lexend(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: SoftModernTheme.forestGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (isExpert)
              Expanded(
                child: _NavIcon(
                  icon: Icons.verified_user_outlined,
                  label: "Verify",
                  isSelected: currentIndex == 3,
                  onTap: () => onTap(3),
                ),
              ),
            Expanded(
              child: _NavIcon(
                icon: Icons.person_outline_rounded,
                label: "Profile",
                isSelected: currentIndex == (isExpert ? 4 : 3),
                onTap: () => onTap(isExpert ? 4 : 3),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavIcon extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavIcon({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? SoftModernTheme.forestGreen
        : SoftModernTheme.textMuted;

    return Semantics(
      label: label,
      selected: isSelected,
      button: true,
      child: _PressScaleTap(
        onTap: onTap,
        child: SizedBox(
          height: 76,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.lexend(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PressScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const _PressScaleTap({required this.child, this.onTap});

  @override
  State<_PressScaleTap> createState() => _PressScaleTapState();
}

class _PressScaleTapState extends State<_PressScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap?.call();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOutQuart,
        child: widget.child,
      ),
    );
  }
}
