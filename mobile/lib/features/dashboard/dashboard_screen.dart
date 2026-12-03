import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/scan_history_service.dart';
import '../../core/utils/confidence.dart';
import '../../core/utils/platform_image.dart';
import '../camera/camera_screen.dart';
import '../notifications/notifications_screen.dart';
import '../plants/plant_detail_screen.dart';
import '../plants/plant_encyclopedia_screen.dart';
import '../tflite/classifier.dart';
import '../tflite/result_screen.dart';

/// Curated botanical toxicology facts.
/// Cleaned to strictly avoid hyphens or em-dashes.
class BotanicalFact {
  final String plantName;
  final String scientificName;
  final String factPreview;
  final String toxicityLevel;
  final String toxinMechanism;
  final String symptoms;
  final String firstAid;
  final String source;

  const BotanicalFact({
    required this.plantName,
    required this.scientificName,
    required this.factPreview,
    required this.toxicityLevel,
    required this.toxinMechanism,
    required this.symptoms,
    required this.firstAid,
    required this.source,
  });
}

const List<BotanicalFact> _kCuratedFacts = [
  BotanicalFact(
    plantName: 'Aloe Vera',
    scientificName: 'Aloe vera',
    factPreview:
        'While Aloe Vera gel is soothing, the yellow sap layer called aloin is a strong purgative that can cause digestive cramps in pets and humans.',
    toxicityLevel: 'Mild to Moderate Caution',
    toxinMechanism:
        'Aloin and anthraquinone glycosides found in the latex layer beneath the green rind that stimulate strong intestinal contractions.',
    symptoms:
        'Abdominal cramping, diarrhea, red colored urine from metabolized compounds, and mild dehydration if eaten in quantity.',
    firstAid:
        'Discontinue ingestion immediately. Give small sips of water. Avoid consuming the yellow latex layer and use only clear inner fillet gel.',
    source: 'Bureau of Plant Industry and UP PGH Toxicology',
  ),
  BotanicalFact(
    plantName: 'Crown of Thorns',
    scientificName: 'Euphorbia milii',
    factPreview:
        'Crown of Thorns produces a caustic milky white latex sap containing phorbol esters that cause severe skin blisters and eye irritation.',
    toxicityLevel: 'Moderate to Severe',
    toxinMechanism:
        'Phorbol esters and diterpenes within the white latex sap that act as potent chemical irritants on contact.',
    symptoms:
        'Painful skin blistering, severe eye inflammation or temporary blindness upon contact, intense mouth burning, and vomiting if swallowed.',
    firstAid:
        'Wash skin immediately with copious cold running water and soap. Flush eyes continuously for at least 15 minutes and seek medical evaluation.',
    source: 'UP Manila College of Medicine and NPMCC',
  ),
  BotanicalFact(
    plantName: 'Snake Plant',
    scientificName: 'Dracaena trifasciata',
    factPreview:
        'Snake Plant leaves contain natural saponins that protect the plant against insects but cause gastrointestinal upset in dogs and cats.',
    toxicityLevel: 'Mild to Moderate Caution',
    toxinMechanism:
        'Steroidal saponins and organic acids that disrupt surface tension of cellular membranes and irritate mucosal linings.',
    symptoms:
        'Salivation, drooling, loss of appetite, nausea, vomiting, and diarrhea in domestic animals and young children.',
    firstAid:
        'Wipe mouth with a damp cloth. Offer fresh cool water or milk to soothe the gastrointestinal tract. Monitor hydration levels in pets.',
    source: 'Veterinary Poisons Information and ASPCA Guidelines',
  ),
  BotanicalFact(
    plantName: 'Periwinkle',
    scientificName: 'Catharanthus roseus',
    factPreview:
        'Madagascar Periwinkle produces powerful vinca alkaloids like vincristine that stop cell division. Ingesting raw leaves can cause toxicity.',
    toxicityLevel: 'Severe Caution',
    toxinMechanism:
        'Vinca alkaloids that bind to tubulin proteins and inhibit cell division. While refined for oncology drugs, raw leaves are neurotoxic.',
    symptoms:
        'Stomach pain, nausea, severe drop in blood pressure, peripheral nerve weakness, and potential systemic poisoning if eaten.',
    firstAid:
        'Rinse mouth thoroughly. Never induce vomiting. Transport to nearest medical facility or contact the National Poison Center at 02 8524 1078.',
    source: 'Philippine Botanical Toxicology Registry',
  ),
  BotanicalFact(
    plantName: 'Dumb Cane',
    scientificName: 'Dieffenbachia seguine',
    factPreview:
        'Dumb Cane sap contains microscopic needle shaped calcium oxalate crystals that cause sudden vocal cord swelling.',
    toxicityLevel: 'Severe Toxicity',
    toxinMechanism:
        'Insoluble needle shaped calcium oxalate raphides stored in specialized plant cells. Chewing causes mechanical puncture of oral tissue and mucous membranes.',
    symptoms:
        'Intense oral pain, severe throat swelling, temporary inability to speak, difficulty swallowing, and excessive drooling.',
    firstAid:
        'Rinse oral cavity thoroughly with cold water or milk. Do not induce vomiting. Seek immediate medical attention if breathing becomes difficult.',
    source: 'UP PGH National Poison Management and Control Center',
  ),
];

class DashboardScreen extends StatefulWidget {
  final VoidCallback? onProfileTap;
  const DashboardScreen({super.key, this.onProfileTap});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _unreadCount = 0;
  List<ScanRecord> _recentScans = [];
  bool _isNavigatingToCamera = false;

  /// Deterministic daily fact so it never flickers erratically across tab switches
  BotanicalFact get _dailyFact =>
      _kCuratedFacts[DateTime.now().day % _kCuratedFacts.length];

  @override
  void initState() {
    super.initState();
    _fetchUnreadCount();
    _loadRecentScans();
  }

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    if (hour < 21) return 'Good evening';
    return 'Good night';
  }

  Future<void> _fetchUnreadCount() async {
    if (!AuthService().isAuthenticated) return;
    final result = await NotificationService().getNotifications();
    if (mounted) {
      setState(() {
        _unreadCount = result['unread_count'] as int? ?? 0;
      });
    }
  }

  Future<void> _loadRecentScans() async {
    final scans = await ScanHistoryService.getHistory();
    if (mounted) {
      setState(() => _recentScans = scans.take(5).toList());
    }
  }

  void _navigateToCamera() {
    if (_isNavigatingToCamera) return;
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
      if (mounted) _loadRecentScans();
    });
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
      if (mounted) _loadRecentScans();
    } catch (e) {
      debugPrint('Error during web camera capture: $e');
    }
  }

  void _showBotanicalFactDetails(BuildContext context, BotanicalFact fact) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Title & Scientific Name
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fact.plantName,
                          style: GoogleFonts.inter(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: SoftModernTheme.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          fact.scientificName,
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontStyle: FontStyle.italic,
                            color: SoftModernTheme.forestGreen,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: SoftModernTheme.dangerBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: SoftModernTheme.dangerText.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      fact.toxicityLevel.toUpperCase(),
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: SoftModernTheme.dangerText,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Toxin Mechanism
              _FactSection(
                title: 'Toxin and Mechanism',
                icon: Icons.biotech_outlined,
                content: fact.toxinMechanism,
              ),

              const SizedBox(height: 14),

              // Symptoms
              _FactSection(
                title: 'Reported Symptoms',
                icon: Icons.warning_amber_rounded,
                content: fact.symptoms,
              ),

              const SizedBox(height: 14),

              // First Aid
              _FactSection(
                title: 'Emergency First Aid',
                icon: Icons.medical_services_outlined,
                content: fact.firstAid,
              ),

              const SizedBox(height: 18),

              // Source
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SoftModernTheme.creamBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_outlined,
                      size: 16,
                      color: SoftModernTheme.forestGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Source: ${fact.source}',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: SoftModernTheme.textSub,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Encyclopedia Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PlantDetailScreen(
                          scientificName: fact.scientificName,
                        ),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SoftModernTheme.forestGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'View in Encyclopedia',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;
    final firstName = user?.name != null && user!.name.trim().isNotEmpty
        ? user.name.trim().split(' ').first
        : null;

    final fact = _dailyFact;

    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // 1. Header (Avatar + Name Left, Bell Right)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          _ProfileAvatar(
                            user: user,
                            onTap: widget.onProfileTap,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  firstName != null
                                      ? 'Hi, $firstName!'
                                      : 'Welcome!',
                                  style: GoogleFonts.inter(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.3,
                                    color: SoftModernTheme.textDark,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _timeGreeting(),
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    color: SoftModernTheme.textSub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Notification Bell
                    Semantics(
                      label: _unreadCount > 0
                          ? 'Notifications, $_unreadCount unread'
                          : 'Notifications',
                      button: true,
                      child: GestureDetector(
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const NotificationsScreen(),
                            ),
                          );
                          _fetchUnreadCount();
                        },
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Icon(
                                Icons.notifications_none_rounded,
                                color: SoftModernTheme.textDark,
                                size: 22,
                              ),
                              if (_unreadCount > 0)
                                Positioned(
                                  top: 10,
                                  right: 10,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: SoftModernTheme.dangerRed,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ).animate().fadeIn(duration: 250.ms, curve: Curves.easeOutQuart),
              ),
            ),

            // 2. Search Bar
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Semantics(
                  label: 'Search plant encyclopedia',
                  button: true,
                  child: GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PlantEncyclopediaScreen(),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 15,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search_rounded,
                            color: SoftModernTheme.textSub,
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              "Find your plant...",
                              style: GoogleFonts.inter(
                                color: SoftModernTheme.textSub.withValues(
                                  alpha: 0.7,
                                ),
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: SoftModernTheme.creamBackground,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.tune_rounded,
                              color: SoftModernTheme.forestGreen,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ).animate(delay: 60.ms).fadeIn(duration: 250.ms),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 20)),

            // 3. Hero Card: Clean, Solid Green Minimalist Text Card (No image / No clipart)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E4D38),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1E4D38).withValues(alpha: 0.22),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Did you Know...",
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          fact.factPreview,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            height: 1.45,
                            color: SoftModernTheme.sageGreen,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            GestureDetector(
                              onTap: () => _showBotanicalFactDetails(
                                context,
                                fact,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(100),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.1),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  "See more",
                                  style: GoogleFonts.inter(
                                    color: const Color(0xFF1E4D38),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            GestureDetector(
                              onTap: _navigateToCamera,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(100),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.camera_alt_outlined,
                                      color: Colors.white,
                                      size: 15,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      "Scan",
                                      style: GoogleFonts.inter(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ).animate(delay: 120.ms).fadeIn(duration: 300.ms),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 26)),

            // 4. Recent Scans Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Recent Scans",
                      style: GoogleFonts.inter(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: SoftModernTheme.textDark,
                      ),
                    ),
                    if (_recentScans.isNotEmpty)
                      GestureDetector(
                        onTap: () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              backgroundColor:
                                  SoftModernTheme.creamBackground,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              title: Text(
                                'Clear History?',
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w700,
                                  color: SoftModernTheme.textDark,
                                ),
                              ),
                              content: Text(
                                'All recent scans will be removed.',
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  color: SoftModernTheme.textSub,
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: Text(
                                    'Cancel',
                                    style: GoogleFonts.inter(
                                      color: SoftModernTheme.textSub,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: Text(
                                    'Clear',
                                    style: GoogleFonts.inter(
                                      color: SoftModernTheme.dangerText,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                          if (confirmed == true) {
                            await ScanHistoryService.clearHistory();
                            _loadRecentScans();
                          }
                        },
                        child: Text(
                          "Clear",
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: SoftModernTheme.textSub,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 12)),

            // 5. Scans List OR Zero-State Card
            if (_recentScans.isNotEmpty)
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 104,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: _recentScans.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, index) {
                      final scan = _recentScans[index];
                      return _RecentScanCard(scan: scan);
                    },
                  ),
                ),
              )
            else
              // Substantial, welcoming zero-state card
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.02),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: SoftModernTheme.sageGreen.withValues(
                              alpha: 0.35,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.center_focus_weak_rounded,
                            color: SoftModernTheme.forestGreen,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "No plants scanned yet",
                                style: GoogleFonts.inter(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: SoftModernTheme.textDark,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Capture a leaf or flower to check for toxicity.",
                                style: GoogleFonts.inter(
                                  fontSize: 12.5,
                                  color: SoftModernTheme.textSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: _navigateToCamera,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: SoftModernTheme.forestGreen,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Text(
                              "Scan",
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
    );
  }
}

class _FactSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final String content;

  const _FactSection({
    required this.title,
    required this.icon,
    required this.content,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: SoftModernTheme.forestGreen),
            const SizedBox(width: 6),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: SoftModernTheme.textDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(left: 22),
          child: Text(
            content,
            style: GoogleFonts.inter(
              fontSize: 12.5,
              height: 1.4,
              color: SoftModernTheme.textSub,
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  final dynamic user;
  final VoidCallback? onTap;
  const _ProfileAvatar({required this.user, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'View profile',
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: SoftModernTheme.sageGreen, width: 2),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child:
                user?.photoUrl != null &&
                        user!.photoUrl!.isNotEmpty &&
                        !user.photoUrl!.contains('pravatar')
                    ? CachedNetworkImage(
                        imageUrl: user!.photoUrl!,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        color: SoftModernTheme.forestGreen,
                        child: Center(
                          child: Text(
                            _getInitials(user?.name ?? 'U'),
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
          ),
        ),
      ),
    );
  }

  String _getInitials(String name) {
    if (name.isEmpty) return '?';
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }
}

class _RecentScanCard extends StatelessWidget {
  final ScanRecord scan;
  const _RecentScanCard({required this.scan});

  Color get _dangerColor {
    final level = (scan.dangerLevel ?? '').toLowerCase();
    if (level.contains('toxic') ||
        level.contains('high') ||
        level.contains('dangerous')) {
      return SoftModernTheme.dangerText;
    }
    if (level.contains('caution') ||
        level.contains('moderate') ||
        level.contains('medium')) {
      return SoftModernTheme.cautionText;
    }
    if (level.contains('safe') ||
        level.contains('low') ||
        level.contains('non-toxic')) {
      return SoftModernTheme.forestGreen;
    }
    return SoftModernTheme.textSub;
  }

  String get _timeAgo {
    try {
      final dt = DateTime.parse(scan.timestamp);
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return '${dt.month}/${dt.day}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasValidFile =
        scan.imagePath.isNotEmpty && File(scan.imagePath).existsSync();

    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResultScreen(
            imagePath: scan.imagePath,
            tfliteLabel: scan.label,
            tfliteConfidence: clampConfidence(scan.confidence),
          ),
        ),
      ),
      child: Container(
        // Dynamic width: compact clean card when no photo, wider when photo exists
        width: hasValidFile ? 250 : 210,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Thumbnail Photo ONLY if a real picture was captured
            if (hasValidFile)
              ClipRRect(
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(18),
                ),
                child: SizedBox(
                  width: 80,
                  height: 104,
                  child: buildLocalImage(
                    scan.imagePath,
                    fit: BoxFit.cover,
                  ),
                ),
              ),

            // Scan Details (Clean layout, no fake letters/clipart)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      scan.displayName,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: SoftModernTheme.textDark,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      scan.label,
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        fontStyle: FontStyle.italic,
                        color: SoftModernTheme.textSub,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _dangerColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          formatConfidencePercent(
                            scan.confidence,
                            fractionDigits: 0,
                          ),
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: SoftModernTheme.textSub,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _timeAgo,
                          style: GoogleFonts.inter(
                            fontSize: 10.5,
                            color: SoftModernTheme.textMuted,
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
    );
  }
}
