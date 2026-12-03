import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../core/utils/platform_image.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:google_fonts/google_fonts.dart';

import '../../core/services/ai_service.dart';
import '../../core/services/plant_classification_service.dart';
import '../../core/services/scan_history_service.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/utils/confidence.dart';
import '../../core/widgets/reference_image_preview.dart';
import '../../core/services/telemetry_service.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/constants/dataset_catalog.dart';
import '../../core/constants/plant_names.dart';

class ResultScreen extends StatefulWidget {
  final String imagePath;
  final String tfliteLabel;
  final double tfliteConfidence;
  final List<Map<String, dynamic>>? tfliteTop3;

  const ResultScreen({
    super.key,
    required this.imagePath,
    required this.tfliteLabel,
    required this.tfliteConfidence,
    this.tfliteTop3,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  Plant? _plantInfo;
  bool _isLoadingPlantInfo = true;
  bool _isAnalyzing = true;
  bool _feedbackSubmitted = false;
  bool? _feedbackWasCorrect;
  bool _isSubmittingFeedback = false;

  // Mutable state for when cloud overrides or user taps alternative
  late String _activeLabel;
  late double _activeConfidence;
  List<Map<String, dynamic>>? _activeAlternatives;

  // Preserved primary scan match to enable switching back from alternatives
  late String _initialLabel;
  late double _initialConfidence;
  Plant? _initialPlantInfo;

  // Derived display name: convert underscores to spaces
  String get _scientificName => _activeLabel.replaceAll('_', ' ');

  bool get isUnknown =>
      _activeLabel.toLowerCase() == 'unknown' ||
      _activeLabel == 'Analyzing Plant...' ||
      _activeLabel.isEmpty ||
      _scientificName.toLowerCase() == 'unknown';

  bool get isUncertain => isUnknown || _activeConfidence < 0.75;

  // Use database toxicity if available, otherwise fall back to confidence-based guess
  bool get isToxic {
    if (_plantInfo != null) {
      final level = _plantInfo!.dangerLevel.toLowerCase();
      return level == 'toxic' || level == 'high' || level == 'dangerous';
    }
    return false;
  }

  bool get isSafe {
    // An unknown or uncertain plant can NEVER be marked as safe
    if (isUnknown || isUncertain) {
      return false;
    }
    if (_plantInfo != null) {
      final level = _plantInfo!.dangerLevel.toLowerCase();
      return level == 'safe' || level == 'low' || level == 'non-toxic';
    }
    return false;
  }

  bool get isCaution {
    // Unknown species always require caution
    if (isUnknown) return true;
    if (_plantInfo != null) {
      final level = _plantInfo!.dangerLevel.toLowerCase();
      return level == 'caution' ||
          level == 'moderate' ||
          level == 'medium' ||
          level == 'unknown';
    }
    // If plant info is not loading and record is missing from database, require caution
    if (!_isLoadingPlantInfo) return true;
    return isUncertain;
  }

  Color _edibilityColor() {
    final status = _plantInfo?.edibilityStatus.toLowerCase() ?? '';
    if (status.contains('not edible') ||
        status.contains('inedible') ||
        status.contains('toxic') ||
        status.contains('poisonous')) {
      return SoftModernTheme.dangerText;
    } else if (status.contains('conditionally') || status.contains('caution')) {
      return SoftModernTheme.cautionText;
    } else if (status.contains('edible')) {
      return SoftModernTheme.forestGreen;
    }
    return SoftModernTheme.textSub;
  }

  // The primary common name to display as the title (first if comma-separated)
  String get _displayName {
    if (isUnknown) {
      return 'Unknown Plant';
    }
    if (_plantInfo != null && _plantInfo!.commonName.isNotEmpty) {
      return _plantInfo!.commonName.split(',').first.trim();
    }
    return PlantNames.getCommonName(_activeLabel);
  }

  // Any alternative common names / synonyms from comma-separated string
  List<String> get _synonyms {
    if (_plantInfo == null || _plantInfo!.commonName.isEmpty) return [];
    final parts = _plantInfo!.commonName
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.length > 1 ? parts.sublist(1) : [];
  }

  @override
  void initState() {
    super.initState();
    _activeLabel = widget.tfliteLabel;
    _activeConfidence = clampConfidence(widget.tfliteConfidence);
    _initialLabel = _activeLabel;
    _initialConfidence = _activeConfidence;
    _activeAlternatives = widget.tfliteTop3;
    _isAnalyzing = true;
    _runClassification();
  }

  Future<void> _runClassification() async {
    final classifyFuture = PlantClassificationService().classify(
      imagePath: widget.imagePath,
      tfliteLabel: widget.tfliteLabel,
      tfliteConfidence: widget.tfliteConfidence,
      tfliteTop3: widget.tfliteTop3,
    );

    // Minimum 800ms so the loading state never flashes (fast offline path)
    final results = await Future.wait([
      classifyFuture,
      Future.delayed(const Duration(milliseconds: 800)),
    ]);

    final result = results[0] as ClassificationResult;
    if (!mounted) return;

    // Non-plant detected — show dialog and navigate back to camera
    if (!result.isPlant ||
        widget.tfliteLabel == 'NON PLANT' ||
        widget.tfliteLabel == 'NON_PLANT') {
      _showNotPlantDialog();
      return;
    }

    // Plant not in verified dataset — do not give result for uncataloged species
    if (!result.isInDataset) {
      _showNotInDatasetDialog();
      return;
    }

    setState(() {
      _activeLabel = result.label;
      _activeConfidence = clampConfidence(result.confidence);
      _initialLabel = _activeLabel;
      _initialConfidence = _activeConfidence;
      _activeAlternatives = result.top3Results ?? widget.tfliteTop3;
      _isAnalyzing = false;

      if (result.plantInfo != null) {
        // Cloud path: plant info already included
        _plantInfo = result.plantInfo;
        _initialPlantInfo = result.plantInfo;
        _isLoadingPlantInfo = false;
        _saveToHistory(result.plantInfo);
        if (!isUnknown && result.plantInfo!.imageReferences.isEmpty) {
          _fetchPlantInfo(preserveExisting: true);
        }
      } else {
        // Local path: fetch plant info from database
        if (!isUnknown) {
          _fetchPlantInfo();
        } else {
          _isLoadingPlantInfo = false;
        }
      }
    });
  }

  bool _historySaved = false;

  Future<void> _fetchPlantInfo({bool preserveExisting = false}) async {
    if (isUnknown ||
        _scientificName.trim().isEmpty ||
        _scientificName.trim().toLowerCase() == 'unknown') {
      if (mounted) {
        setState(() => _isLoadingPlantInfo = false);
      }
      return;
    }
    try {
      final aiService = AiService();
      final plant = await aiService.getPlantInfo(_scientificName);
      if (mounted) {
        setState(() {
          if (plant != null || !preserveExisting) {
            _plantInfo = plant;
          }
          if (_initialPlantInfo == null && _activeLabel == _initialLabel) {
            _initialPlantInfo = _plantInfo;
          }
          _isLoadingPlantInfo = false;
        });
        _saveToHistory(_plantInfo);
      }
    } catch (e) {
      debugPrint('Error fetching plant info: $e');
      if (mounted) {
        setState(() {
          _isLoadingPlantInfo = false;
        });
      }
    }
  }

  void _restoreInitialPlant() {
    setState(() {
      _activeLabel = _initialLabel;
      _activeConfidence = _initialConfidence;
      _plantInfo = _initialPlantInfo;
      _isLoadingPlantInfo = _initialPlantInfo == null;
      _feedbackSubmitted = false;
      _feedbackWasCorrect = null;
    });
    if (_plantInfo == null) {
      _fetchPlantInfo();
    }
  }

  void _saveToHistory(Plant? plant) {
    if (_historySaved ||
        _activeLabel == 'Unknown' ||
        _activeLabel == 'Analyzing Plant...' ||
        _activeLabel == 'Scanning...' ||
        _activeConfidence <= 0.0)
      return;
    _historySaved = true;
    ScanHistoryService.addScan(
      ScanRecord(
        imagePath: widget.imagePath,
        label: _activeLabel,
        confidence: clampConfidence(_activeConfidence),
        commonName: plant?.commonName,
        dangerLevel: plant?.dangerLevel,
        timestamp: DateTime.now().toIso8601String(),
      ),
    );
  }

  void _showNotPlantDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: SoftModernTheme.surfaceWhite,
        icon: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SoftModernTheme.cautionText.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.image_not_supported_rounded,
            size: 36,
            color: SoftModernTheme.cautionText,
          ),
        ),
        title: Text(
          'No Plant Detected',
          style: GoogleFonts.bitter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: SoftModernTheme.textDark,
          ),
        ),
        content: Text(
          'This image does not appear to contain a plant. Try scanning a leaf, flower, or whole plant for identification.',
          textAlign: TextAlign.center,
          style: GoogleFonts.lexend(
            fontSize: 14,
            height: 1.5,
            color: SoftModernTheme.textSub,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.camera_alt_rounded, size: 18),
              label: Text(
                'Scan Again',
                style: GoogleFonts.lexend(fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: SoftModernTheme.forestGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showNotInDatasetDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: SoftModernTheme.surfaceWhite,
        icon: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SoftModernTheme.cautionText.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.search_off_rounded,
            size: 36,
            color: SoftModernTheme.cautionText,
          ),
        ),
        title: Text(
          'Plant Not in Dataset',
          style: GoogleFonts.bitter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: SoftModernTheme.textDark,
          ),
        ),
        content: Text(
          'This plant is not currently cataloged in the PlanToxiFind verified dataset. Our system only provides identification and safety profiles for registered species.',
          textAlign: TextAlign.center,
          style: GoogleFonts.lexend(
            fontSize: 14,
            height: 1.5,
            color: SoftModernTheme.textSub,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.camera_alt_rounded, size: 18),
              label: Text(
                'Scan Another Plant',
                style: GoogleFonts.lexend(fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: SoftModernTheme.forestGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submitFeedback(bool isCorrect) async {
    if (_feedbackSubmitted || _isSubmittingFeedback) return;
    setState(() => _isSubmittingFeedback = true);

    await TelemetryService.recordFeedback(
      predictedSpecies: _activeLabel,
      confidence: clampConfidence(_activeConfidence),
      isCorrect: isCorrect,
    );

    if (mounted) {
      setState(() {
        _isSubmittingFeedback = false;
        _feedbackSubmitted = true;
        _feedbackWasCorrect = isCorrect;
      });
    }
  }

  Widget _buildValidationCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: SoftModernTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SoftModernTheme.forestGreen.withValues(alpha: 0.08)),
      ),
      child: _feedbackSubmitted
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _feedbackWasCorrect == true
                      ? Icons.check_circle_outline_rounded
                      : Icons.info_outline_rounded,
                  size: 16,
                  color: SoftModernTheme.forestGreen,
                ),
                const SizedBox(width: 8),
                Text(
                  _feedbackWasCorrect == true
                      ? 'Match confirmed. Thank you for validating.'
                      : 'Mismatch reported. Thank you for your feedback.',
                  style: GoogleFonts.lexend(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: SoftModernTheme.textSub,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Know this plant? Help validate our model.',
                  style: GoogleFonts.lexend(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: SoftModernTheme.textSub,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSubmittingFeedback
                            ? null
                            : () => _submitFeedback(true),
                        icon: const Icon(Icons.check_rounded, size: 16),
                        label: Text(
                          'Confirm Match',
                          style: GoogleFonts.lexend(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SoftModernTheme.forestGreen,
                          side: BorderSide(
                            color: SoftModernTheme.forestGreen.withValues(alpha: 0.3),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSubmittingFeedback
                            ? null
                            : () => _submitFeedback(false),
                        icon: const Icon(Icons.close_rounded, size: 16),
                        label: Text(
                          'Report Mismatch',
                          style: GoogleFonts.lexend(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SoftModernTheme.textSub,
                          side: BorderSide(
                            color: SoftModernTheme.textSub.withValues(alpha: 0.25),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildFieldEntry({
    required String title,
    required String body,
    required Color titleColor,
    required Color bgColor,
    required IconData icon,
  }) {
    return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: SoftModernTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.04),
                blurRadius: 18,
                offset: Offset(0, 4),
              ),
            ],
            border: Border.all(
              color: titleColor.withValues(alpha: 0.18),
              width: 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 22, color: titleColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: GoogleFonts.lexend(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: SoftModernTheme.textDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                body,
                style: GoogleFonts.lexend(
                  fontSize: 14,
                  height: 1.6,
                  color: SoftModernTheme.textSub,
                ),
              ),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 250.ms, curve: Curves.easeOutQuart)
        .slideY(
          begin: 0.05,
          end: 0,
          duration: 280.ms,
          curve: Curves.easeOutQuart,
        );
  }

  /// Shares the scan result as plain text via the native share sheet.
  /// Useful for sending to a doctor or family member in an emergency.
  void _shareResult() {
    final name = _displayName;
    final scientific = _scientificName != _displayName
        ? ' ($_scientificName)'
        : '';
    final danger = _plantInfo?.dangerLevel ?? 'Unknown';
    final toxicity = _plantInfo?.toxicitySource.isNotEmpty == true
        ? '\nToxicity: ${_plantInfo!.toxicitySource}'
        : '';
    final symptoms = _plantInfo?.symptoms.isNotEmpty == true
        ? '\nSymptoms: ${_plantInfo!.symptoms}'
        : '';
    final firstAid = _plantInfo?.firstAid.isNotEmpty == true
        ? '\nFirst Aid: ${_plantInfo!.firstAid}'
        : '';
    final confidence = formatConfidencePercent(_activeConfidence);

    final text =
        'PlanToxiFind Scan Result\n'
        '━━━━━━━━━━━━━━━━━━\n'
        'Plant: $name$scientific\n'
        'Safety: $danger\n'
        'Confidence: $confidence'
        '$toxicity'
        '$symptoms'
        '$firstAid\n'
        '━━━━━━━━━━━━━━━━━━\n'
        'Results may not be 100% accurate. Consult a medical professional if needed.';

    Share.share(text, subject: 'PlanToxiFind: $name');
  }

  /// Renders a status banner scaled to danger level.
  /// Toxic/Caution get a full-width solid banner; Safe/Uncertain get a small pill.
  Widget _buildStatusBanner() {
    if (isToxic) {
      return Semantics(
            label: 'Alert: Toxicity detected. This plant is toxic.',
            liveRegion: true,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: SoftModernTheme.dangerText,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'TOXICITY DETECTED',
                    style: GoogleFonts.lexend(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ),
          )
          .animate()
          .fadeIn(duration: 180.ms, curve: Curves.easeOutQuart)
          .slideY(
            begin: -0.25,
            end: 0,
            duration: 220.ms,
            curve: Curves.easeOutQuart,
          )
          .scale(
            begin: const Offset(1.04, 1.04),
            end: const Offset(1.0, 1.0),
            duration: 250.ms,
            curve: Curves.easeOutQuart,
          );
    }

    if (isCaution) {
      final String bannerText = isUnknown
          ? 'UNKNOWN SPECIES: MAY BE HARMFUL'
          : (_plantInfo == null && !_isLoadingPlantInfo
                ? 'UNCATALOGED SPECIES: USE CAUTION'
                : 'USE CAUTION');
      return Semantics(
            label: 'Warning: $bannerText',
            liveRegion: true,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: SoftModernTheme.cautionText,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      bannerText,
                      style: GoogleFonts.lexend(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
          .animate()
          .fadeIn(duration: 200.ms, curve: Curves.easeOutQuart)
          .slideY(
            begin: -0.2,
            end: 0,
            duration: 220.ms,
            curve: Curves.easeOutQuart,
          );
    }

    // Safe / Uncertain / Loading — small pill
    final Color color;
    final String text;
    final IconData icon;

    if (isSafe) {
      color = SoftModernTheme.forestGreen;
      text = 'LIKELY SAFE';
      icon = Icons.check_circle_outline_rounded;
    } else if (isUnknown || isUncertain) {
      color = SoftModernTheme.cautionText;
      text = isUnknown ? 'MAY BE HARMFUL (UNKNOWN)' : 'UNCERTAIN RESULT';
      icon = Icons.warning_amber_rounded;
    } else if (_isLoadingPlantInfo) {
      color = SoftModernTheme.textSub;
      text = 'ANALYZING...';
      icon = Icons.sync_rounded;
    } else {
      color = SoftModernTheme.cautionText;
      text = 'UNVERIFIED SPECIES';
      icon = Icons.help_outline_rounded;
    }

    return Semantics(
          label: text,
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(100),
              border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 14),
                const SizedBox(width: 6),
                Text(
                  text,
                  style: GoogleFonts.lexend(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        )
        .animate()
        .fadeIn(duration: 200.ms, curve: Curves.easeOutQuart)
        .slideY(
          begin: -0.15,
          end: 0,
          duration: 200.ms,
          curve: Curves.easeOutQuart,
        );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasSafetyWarning = isToxic || isCaution || isUnknown;

    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // 1. Sliver App Bar with Image
              SliverAppBar(
                expandedHeight: kIsWeb
                    ? 340.0
                    : (MediaQuery.of(context).size.height * 0.45).clamp(
                        280.0,
                        420.0,
                      ),
                pinned: true,
                backgroundColor: SoftModernTheme.creamBackground,
                elevation: 0,
                leading: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: _GlassButton(
                    icon: Icons.arrow_back,
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: Row(
                      children: [
                        _GlassButton(
                          icon: Icons.share,
                          onPressed: _shareResult,
                        ),
                      ],
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    decoration: const BoxDecoration(
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(48),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(48),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          buildLocalImage(widget.imagePath, fit: BoxFit.cover),
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.3),
                                  Colors.transparent,
                                  SoftModernTheme.creamBackground.withValues(alpha: 0.1),
                                  SoftModernTheme.creamBackground.withValues(alpha: 0.5),
                                  SoftModernTheme.creamBackground,
                                ],
                                stops: const [0.0, 0.3, 0.6, 0.85, 1.0],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(20),
                  child: Container(
                    height: 20,
                    decoration: const BoxDecoration(
                      color: SoftModernTheme.creamBackground,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(48),
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Content
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _isAnalyzing
                      ? SizedBox(
                          height: 220,
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(
                                  color: SoftModernTheme.forestGreen,
                                  strokeWidth: 2.5,
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  "Analyzing image...",
                                  style: GoogleFonts.lexend(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: SoftModernTheme.textSub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Status Banner — scales with urgency
                            _buildStatusBanner(),

                            const SizedBox(height: 16),

                            // Indicator banner if viewing an alternative profile
                            if (_activeLabel != _initialLabel) ...[
                              Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: SoftModernTheme.forestGreen.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: SoftModernTheme.forestGreen.withValues(alpha: 0.2),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.alt_route_rounded,
                                      size: 16,
                                      color: SoftModernTheme.forestGreen,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        "Viewing alternative profile",
                                        style: GoogleFonts.lexend(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: SoftModernTheme.forestGreen,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: _restoreInitialPlant,
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: SoftModernTheme.forestGreen,
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.undo_rounded,
                                              size: 12,
                                              color: Colors.white,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              "Back to Top 1",
                                              style: GoogleFonts.lexend(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // Common Name (Title) — or scientific name if no common name
                            Text(
                                  _displayName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.bitter(
                                    fontSize: 38,
                                    fontWeight: FontWeight.bold,
                                    height: 1.1,
                                    color: isToxic
                                        ? SoftModernTheme.dangerText
                                        : SoftModernTheme.textDark,
                                  ),
                                )
                                .animate(delay: 60.ms)
                                .fadeIn(
                                  duration: 280.ms,
                                  curve: Curves.easeOutQuart,
                                ),

                            // Synonyms (Also known as: ...)
                            if (_synonyms.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Also known as: ${_synonyms.join(', ')}',
                                style: GoogleFonts.lexend(
                                  fontSize: 13,
                                  fontStyle: FontStyle.italic,
                                  color: SoftModernTheme.textSub.withValues(alpha: 0.85),
                                  height: 1.3,
                                ),
                              ).animate().fadeIn(
                                duration: 250.ms,
                                curve: Curves.easeOutQuart,
                              ),
                            ],

                            const SizedBox(height: 4),

                            // Scientific Name (Subtitle) — or alert if unidentified
                            if (isUnknown)
                              Text(
                                'Unidentified Specimen: Treat as Potentially Toxic',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.lexend(
                                  fontSize: 14,
                                  fontStyle: FontStyle.italic,
                                  color: SoftModernTheme.cautionText,
                                  fontWeight: FontWeight.w500,
                                ),
                              ).animate().fadeIn(
                                duration: 250.ms,
                                curve: Curves.easeOutQuart,
                              )
                            else if (_plantInfo != null &&
                                _plantInfo!.commonName.isNotEmpty)
                              Text(
                                _scientificName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.bitter(
                                  fontSize: 18,
                                  fontStyle: FontStyle.italic,
                                  color: SoftModernTheme.textSub,
                                ),
                              ).animate().fadeIn(
                                duration: 250.ms,
                                curve: Curves.easeOutQuart,
                              ),

                            const SizedBox(height: 8),

                            // Confidence
                            Text(
                                  "Confidence: ${formatConfidencePercent(_activeConfidence)}",
                                  style: GoogleFonts.lexend(
                                    fontSize: 14,
                                    color: SoftModernTheme.textSub.withValues(alpha: 0.7),
                                  ),
                                )
                                .animate(delay: 80.ms)
                                .fadeIn(
                                  duration: 250.ms,
                                  curve: Curves.easeOutQuart,
                                ),

                            const SizedBox(height: 8),

                            // Family badge (if available from database)
                            if (_plantInfo != null &&
                                _plantInfo!.family.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(
                                    Icons.eco_outlined,
                                    size: 16,
                                    color: SoftModernTheme.forestGreen,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      "Family: ${_plantInfo!.family}",
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.lexend(
                                        fontSize: 14,
                                        color: SoftModernTheme.forestGreen,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ).animate().fadeIn(
                                duration: 200.ms,
                                curve: Curves.easeOutQuart,
                              ),
                            ],

                            // Alternative predictions (exclude the currently active one)
                            Builder(
                              builder: (context) {
                                final bool isViewingAlternative =
                                    _activeLabel != _initialLabel;

                                final baseAlternatives =
                                    (_activeAlternatives ?? []).where((alt) {
                                      final label =
                                          (alt['label'] as String? ?? '')
                                              .trim();
                                      return label.isNotEmpty &&
                                          label != _activeLabel &&
                                          label != _initialLabel &&
                                          label != widget.tfliteLabel &&
                                          label != 'NON PLANT' &&
                                          label != 'NON_PLANT' &&
                                          label != 'Unknown';
                                    }).toList();

                                final List<Map<String, dynamic>> alternatives =
                                    [
                                      if (isViewingAlternative)
                                        {
                                          'label': _initialLabel,
                                          'confidence': _initialConfidence,
                                          'common_name':
                                              _initialPlantInfo?.commonName ??
                                              PlantNames.getCommonName(
                                                _initialLabel,
                                              ),
                                          'is_primary': true,
                                        },
                                      ...baseAlternatives,
                                    ];

                                if (alternatives.isEmpty) {
                                  return const SizedBox.shrink();
                                }

                                return Container(
                                      width: double.infinity,
                                      margin: const EdgeInsets.only(top: 20),
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        color: SoftModernTheme.surfaceWhite,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: SoftModernTheme.forestGreen.withValues(
                                            alpha: 0.12,
                                          ),
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color.fromRGBO(
                                              0,
                                              0,
                                              0,
                                              0.03,
                                            ),
                                            blurRadius: 12,
                                            offset: Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.alt_route_rounded,
                                                size: 18,
                                                color: SoftModernTheme.forestGreen,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  "Other Possibilities",
                                                  style: GoogleFonts.lexend(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                    color: SoftModernTheme.textDark,
                                                    letterSpacing: 0.2,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            "Did AI select the wrong plant? Tap any candidate below to switch to its full profile.",
                                            style: GoogleFonts.lexend(
                                              fontSize: 12,
                                              color: SoftModernTheme.textSub,
                                              height: 1.35,
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          ...alternatives.asMap().entries.map((
                                            entry,
                                          ) {
                                            final index = entry.key;
                                            final alt = entry.value;
                                            final rawLabel =
                                                alt['label'] as String;
                                            final scientificLabel = rawLabel
                                                .replaceAll('_', ' ');
                                            final commonName =
                                                alt['common_name'] as String?;
                                            final displayLabel =
                                                (commonName != null &&
                                                    commonName.isNotEmpty)
                                                ? commonName
                                                : PlantNames.getCommonName(
                                                    rawLabel,
                                                  );
                                            final bool isPrimary =
                                                alt['is_primary'] == true;
                                            final rawAltConf = clampConfidence(
                                              alt['confidence'] as num,
                                            );
                                            final double cappedConf = isPrimary
                                                ? _initialConfidence
                                                : (_activeConfidence > 0.30
                                                      ? (rawAltConf >=
                                                                _activeConfidence
                                                            ? (_activeConfidence *
                                                                      (0.65 -
                                                                          index *
                                                                              0.15))
                                                                  .clamp(
                                                                    0.05,
                                                                    0.85,
                                                                  )
                                                            : rawAltConf)
                                                      : rawAltConf);
                                            final altConfidence =
                                                clampConfidence(cappedConf);
                                            final altConf =
                                                formatConfidencePercent(
                                                  altConfidence,
                                                );

                                            final int origIndex =
                                                (widget.tfliteTop3 ?? [])
                                                    .indexWhere(
                                                      (e) =>
                                                          e['label'] ==
                                                          rawLabel,
                                                    );
                                            final int displayRank =
                                                origIndex >= 0
                                                ? (origIndex + 1)
                                                : (index + 2);
                                            final String rankText = isPrimary
                                                ? 'Primary Match #1'
                                                : 'Possible Plant #$displayRank';
                                            final bool inDataset =
                                                DatasetCatalog.containsSpecies(
                                                  scientificName: rawLabel,
                                                );

                                            return Semantics(
                                              label:
                                                  'Switch to $displayLabel, $altConf confidence',
                                              button: true,
                                              child: Container(
                                                margin: const EdgeInsets.only(
                                                  bottom: 10,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isPrimary
                                                      ? SoftModernTheme.forestGreen
                                                            .withValues(
                                                              alpha: 0.04,
                                                            )
                                                      : SoftModernTheme.creamBackground,
                                                  borderRadius:
                                                      BorderRadius.circular(14),
                                                  border: Border.all(
                                                    color: isPrimary
                                                        ? SoftModernTheme.forestGreen
                                                              .withValues(
                                                                alpha: 0.35,
                                                              )
                                                        : SoftModernTheme.forestGreen
                                                              .withValues(
                                                                alpha: 0.12,
                                                              ),
                                                    width: isPrimary
                                                        ? 1.5
                                                        : 1.0,
                                                  ),
                                                ),
                                                child: Material(
                                                  color: Colors.transparent,
                                                  child: InkWell(
                                                    onTap: () {
                                                      if (isPrimary) {
                                                        _restoreInitialPlant();
                                                        return;
                                                      }
                                                      setState(() {
                                                        _activeLabel = rawLabel;
                                                        _activeConfidence =
                                                            altConfidence;
                                                        _plantInfo = null;
                                                        _isLoadingPlantInfo =
                                                            true;
                                                        _feedbackSubmitted =
                                                            false;
                                                        _feedbackWasCorrect =
                                                            null;
                                                      });
                                                      _fetchPlantInfo();
                                                    },
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 14,
                                                            vertical: 12,
                                                          ),
                                                      child: Row(
                                                        children: [
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Row(
                                                                  children: [
                                                                    Container(
                                                                      padding: const EdgeInsets.symmetric(
                                                                        horizontal:
                                                                            7,
                                                                        vertical:
                                                                            2,
                                                                      ),
                                                                      decoration: BoxDecoration(
                                                                        color: SoftModernTheme.forestGreen.withValues(
                                                                          alpha:
                                                                              0.12,
                                                                        ),
                                                                        borderRadius:
                                                                            BorderRadius.circular(
                                                                              6,
                                                                            ),
                                                                      ),
                                                                      child: Text(
                                                                        rankText,
                                                                        style: GoogleFonts.lexend(
                                                                          fontSize:
                                                                              10,
                                                                          fontWeight:
                                                                              FontWeight.w700,
                                                                          color:
                                                                              SoftModernTheme.forestGreen,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    const SizedBox(
                                                                      width: 8,
                                                                    ),
                                                                    Text(
                                                                      altConf,
                                                                      style: GoogleFonts.lexend(
                                                                        fontSize:
                                                                            12,
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                        color:
                                                                            SoftModernTheme.textSub,
                                                                      ),
                                                                    ),
                                                                    if (!inDataset) ...[
                                                                      const SizedBox(
                                                                        width:
                                                                            6,
                                                                      ),
                                                                      Container(
                                                                        padding: const EdgeInsets.symmetric(
                                                                          horizontal:
                                                                              6,
                                                                          vertical:
                                                                              2,
                                                                        ),
                                                                        decoration: BoxDecoration(
                                                                          color: SoftModernTheme.cautionText.withValues(
                                                                            alpha:
                                                                                0.12,
                                                                          ),
                                                                          borderRadius:
                                                                              BorderRadius.circular(
                                                                                6,
                                                                              ),
                                                                        ),
                                                                        child: Text(
                                                                          'Uncataloged',
                                                                          style: GoogleFonts.lexend(
                                                                            fontSize:
                                                                                9,
                                                                            fontWeight:
                                                                                FontWeight.w600,
                                                                            color:
                                                                                SoftModernTheme.cautionText,
                                                                          ),
                                                                        ),
                                                                      ),
                                                                    ],
                                                                  ],
                                                                ),
                                                                const SizedBox(
                                                                  height: 6,
                                                                ),
                                                                Text(
                                                                  displayLabel,
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style: GoogleFonts.lexend(
                                                                    fontSize:
                                                                        14,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color:
                                                                        SoftModernTheme.textDark,
                                                                  ),
                                                                ),
                                                                if (commonName !=
                                                                        null &&
                                                                    commonName
                                                                        .isNotEmpty)
                                                                  Text(
                                                                    scientificLabel,
                                                                    maxLines: 1,
                                                                    overflow:
                                                                        TextOverflow
                                                                            .ellipsis,
                                                                    style: GoogleFonts.lexend(
                                                                      fontSize:
                                                                          11,
                                                                      fontStyle:
                                                                          FontStyle
                                                                              .italic,
                                                                      color: SoftModernTheme.textSub.withValues(
                                                                        alpha:
                                                                            0.7,
                                                                      ),
                                                                    ),
                                                                  ),
                                                              ],
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            width: 10,
                                                          ),
                                                          Container(
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal:
                                                                      10,
                                                                  vertical: 7,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color: isPrimary
                                                                  ? SoftModernTheme.forestGreen
                                                                  : SoftModernTheme.forestGreen
                                                                        .withValues(
                                                                          alpha:
                                                                              0.1,
                                                                        ),
                                                              borderRadius:
                                                                  BorderRadius.circular(
                                                                    8,
                                                                  ),
                                                            ),
                                                            child: Row(
                                                              mainAxisSize:
                                                                  MainAxisSize
                                                                      .min,
                                                              children: [
                                                                Text(
                                                                  isPrimary
                                                                      ? "Switch Back"
                                                                      : "View Profile",
                                                                  style: GoogleFonts.lexend(
                                                                    fontSize:
                                                                        11,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    color:
                                                                        isPrimary
                                                                        ? Colors
                                                                              .white
                                                                        : SoftModernTheme.forestGreen,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                  width: 4,
                                                                ),
                                                                Icon(
                                                                  isPrimary
                                                                      ? Icons
                                                                            .undo_rounded
                                                                      : Icons
                                                                            .arrow_forward_rounded,
                                                                  size: 13,
                                                                  color:
                                                                      isPrimary
                                                                      ? Colors
                                                                            .white
                                                                      : SoftModernTheme.forestGreen,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                                    )
                                    .animate()
                                    .fadeIn(
                                      duration: 250.ms,
                                      curve: Curves.easeOutQuart,
                                    )
                                    .slideY(
                                      begin: 0.06,
                                      end: 0,
                                      duration: 280.ms,
                                      curve: Curves.easeOutQuart,
                                    );
                              },
                            ),

                            // Validation Feedback Card (only shown for identified candidate species)
                            if (!isUnknown) ...[
                              const SizedBox(height: 16),
                              _buildValidationCard(),
                            ],

                            const SizedBox(height: 32),

                            // Safety Warning Card
                            if (hasSafetyWarning)
                              Container(
                                    padding: const EdgeInsets.all(24),
                                    decoration: BoxDecoration(
                                      color: SoftModernTheme.surfaceWhite,
                                      borderRadius: BorderRadius.circular(24),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color.fromRGBO(0, 0, 0, 0.05),
                                          blurRadius: 20,
                                          offset: Offset(0, 4),
                                        ),
                                      ],
                                      border: Border.all(
                                        color: SoftModernTheme.forestGreen.withValues(
                                          alpha: 0.06,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.warning_amber_rounded,
                                              color: SoftModernTheme.dangerText,
                                              size: 28,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    "Safety Warning",
                                                    style: GoogleFonts.lexend(
                                                      fontSize: 18,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: SoftModernTheme.textDark,
                                                    ),
                                                  ),
                                                  Text(
                                                    isUnknown
                                                        ? "Unidentified species may be toxic or hazardous. Exercise extreme caution."
                                                        : (_plantInfo
                                                                      ?.toxicitySource
                                                                      .isNotEmpty ==
                                                                  true
                                                              ? _plantInfo!
                                                                    .toxicitySource
                                                              : "Potential toxicity detected."),
                                                    style: GoogleFonts.lexend(
                                                      fontSize: 14,
                                                      color: SoftModernTheme.textSub,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        _GuidanceBullet(
                                          text: isUnknown
                                              ? "Do not touch, harvest, or consume this plant."
                                              : "Avoid approaching unfamiliar plants.",
                                        ),
                                        _GuidanceBullet(
                                          text: isUnknown
                                              ? "Keep pets and children safely away from the specimen."
                                              : "Wear protective clothing if necessary.",
                                        ),
                                        _GuidanceBullet(
                                          text: isUnknown
                                              ? "Seek medical attention immediately if accidental ingestion occurs."
                                              : "Do not consume or touch without expert verification.",
                                        ),
                                      ],
                                    ),
                                  )
                                  .animate()
                                  .fadeIn(
                                    duration: 280.ms,
                                    curve: Curves.easeOutQuart,
                                  )
                                  .slideY(
                                    begin: 0.07,
                                    end: 0,
                                    duration: 300.ms,
                                    curve: Curves.easeOutQuart,
                                  ),

                            const SizedBox(height: 12),

                            // Loading indicator while fetching alternative or primary profile
                            if (_isLoadingPlantInfo) ...[
                              const SizedBox(height: 32),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 36,
                                  horizontal: 20,
                                ),
                                decoration: BoxDecoration(
                                  color: SoftModernTheme.surfaceWhite,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: SoftModernTheme.forestGreen.withValues(
                                      alpha: 0.08,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(
                                      width: 28,
                                      height: 28,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: SoftModernTheme.forestGreen,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      'Fetching botanical toxicology profile...',
                                      style: GoogleFonts.lexend(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: SoftModernTheme.textSub,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ] else if (_plantInfo != null) ...[
                              const SizedBox(height: 32),

                              // About this Plant Card (styled to match Safety Warning Card)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(22),
                                decoration: BoxDecoration(
                                  color: SoftModernTheme.surfaceWhite,
                                  borderRadius: BorderRadius.circular(22),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color.fromRGBO(0, 0, 0, 0.04),
                                      blurRadius: 18,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                  border: Border.all(
                                    color: SoftModernTheme.forestGreen.withValues(
                                      alpha: 0.12,
                                    ),
                                    width: 1.0,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.menu_book_rounded,
                                          color: SoftModernTheme.forestGreen,
                                          size: 22,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            'About this Plant',
                                            style: GoogleFonts.lexend(
                                              fontSize: 17,
                                              fontWeight: FontWeight.bold,
                                              color: SoftModernTheme.textDark,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (_plantInfo!.description.isNotEmpty) ...[
                                      const SizedBox(height: 14),
                                      Text(
                                        _plantInfo!.description,
                                        style: GoogleFonts.lexend(
                                          fontSize: 14,
                                          height: 1.65,
                                          color: SoftModernTheme.textSub,
                                        ),
                                      ),
                                    ],
                                    if (_plantInfo!
                                        .imageReferences
                                        .isNotEmpty) ...[
                                      const SizedBox(height: 16),
                                      _ReferenceImageSection(
                                        imageUrls: _plantInfo!.imageReferences,
                                      ),
                                    ],
                                  ],
                                ),
                              ).animate().fadeIn(
                                duration: 250.ms,
                                curve: Curves.easeOutQuart,
                              ),

                              // Edibility entry
                              if (_plantInfo!.edibilityStatus.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                _buildFieldEntry(
                                  title: 'Edibility',
                                  body: _plantInfo!.edibilityStatus,
                                  titleColor: _edibilityColor(),
                                  bgColor: SoftModernTheme.surfaceWhite,
                                  icon: Icons.restaurant_outlined,
                                ),
                              ],

                              // Toxicity source entry
                              if (_plantInfo!.toxicitySource.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                _buildFieldEntry(
                                  title: 'Toxicity',
                                  body: _plantInfo!.toxicitySource,
                                  titleColor: SoftModernTheme.dangerText,
                                  bgColor: SoftModernTheme.dangerBg,
                                  icon: Icons.science_outlined,
                                ),
                              ],

                              // Symptoms entry
                              if (_plantInfo!.symptoms.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                _buildFieldEntry(
                                  title: 'Symptoms',
                                  body: _plantInfo!.symptoms,
                                  titleColor: SoftModernTheme.dangerText,
                                  bgColor: SoftModernTheme.dangerBg,
                                  icon: Icons.sick_outlined,
                                ),
                              ],

                              // Primary Uses entry
                              if (_plantInfo!.primaryUses.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                _buildFieldEntry(
                                  title: 'Primary Uses',
                                  body: _plantInfo!.primaryUses,
                                  titleColor: SoftModernTheme.forestGreen,
                                  bgColor: SoftModernTheme.forestGreen.withValues(
                                    alpha: 0.05,
                                  ),
                                  icon: Icons.local_florist_outlined,
                                ),
                              ],

                              // Medicinal Benefits & Bioactive Compounds (DOH-PITAHC / Dr. Quisumbing reference)
                              if (_plantInfo!.medicinalBenefits.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                _buildFieldEntry(
                                  title:
                                      'Medicinal Benefits & Folk Pharmacology',
                                  body: _plantInfo!.medicinalBenefits,
                                  titleColor: const Color(0xFF0D9488),
                                  bgColor: const Color(
                                    0xFF0D9488,
                                  ).withValues(alpha: 0.05),
                                  icon: Icons.medical_services_outlined,
                                ),
                              ],

                              const SizedBox(height: 24),
                            ] else if (!isUnknown) ...[
                              // Fallback state when alternative plant is not cataloged in DynamoDB
                              const SizedBox(height: 28),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(22),
                                decoration: BoxDecoration(
                                  color: SoftModernTheme.surfaceWhite,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: SoftModernTheme.cautionText.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: SoftModernTheme.cautionText
                                                .withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.menu_book_outlined,
                                            color: SoftModernTheme.cautionText,
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Profile Not Cataloged',
                                                style: GoogleFonts.bitter(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                  color: SoftModernTheme.textDark,
                                                ),
                                              ),
                                              Text(
                                                'Detailed toxicity data unavailable',
                                                style: GoogleFonts.lexend(
                                                  fontSize: 12,
                                                  color: SoftModernTheme.textSub,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      '$_scientificName was predicted by the visual model, but comprehensive toxicology mechanisms, clinical symptoms, and first-aid instructions for this species are not yet cataloged in PlanToxiFind\'s verified database.',
                                      style: GoogleFonts.lexend(
                                        fontSize: 13,
                                        height: 1.55,
                                        color: SoftModernTheme.textSub,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: SoftModernTheme.cautionText.withValues(
                                          alpha: 0.08,
                                        ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.info_outline_rounded,
                                            size: 16,
                                            color: SoftModernTheme.cautionText,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              'Precaution: Treat unverified specimens as potentially hazardous.',
                                              style: GoogleFonts.lexend(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                                color: SoftModernTheme.cautionText,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ).animate().fadeIn(
                                duration: 250.ms,
                                curve: Curves.easeOutQuart,
                              ),
                              const SizedBox(height: 24),
                            ],

                            TextButton.icon(
                              onPressed: () {
                                Navigator.of(
                                  context,
                                ).popUntil((route) => route.isFirst);
                              },
                              icon: const Icon(
                                Icons.dashboard_outlined,
                                size: 20,
                              ),
                              label: Text(
                                "Back to Dashboard",
                                style: GoogleFonts.lexend(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: SoftModernTheme.textSub,
                                padding: const EdgeInsets.all(16),
                              ),
                            ),

                            const SizedBox(height: 48),
                          ],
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

class _ReferenceImageSection extends StatelessWidget {
  final List<String> imageUrls;
  const _ReferenceImageSection({required this.imageUrls});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.photo_library_outlined,
              size: 18,
              color: SoftModernTheme.forestGreen,
            ),
            const SizedBox(width: 8),
            Text(
              'Reference Images',
              style: GoogleFonts.lexend(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: SoftModernTheme.textDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 180,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: imageUrls.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) =>
                _ReferenceImageTile(imageUrl: imageUrls[index]),
          ),
        ),
      ],
    );
  }
}

class _ReferenceImageTile extends StatelessWidget {
  final String imageUrl;
  const _ReferenceImageTile({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Open reference image',
      button: true,
      child: InkWell(
        onTap: () => showReferenceImagePreview(context, imageUrl),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 220,
          decoration: BoxDecoration(
            color: SoftModernTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: SoftModernTheme.forestGreen.withValues(alpha: 0.08),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: CachedNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.cover,
            placeholder: (context, _) => const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: SoftModernTheme.forestGreen,
                ),
              ),
            ),
            errorWidget: (context, url, error) => Container(
              color: SoftModernTheme.surfaceWhite,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.broken_image_outlined,
                    color: SoftModernTheme.textSub,
                    size: 28,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Image unavailable',
                    style: GoogleFonts.lexend(
                      color: SoftModernTheme.textSub,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onPressed;

  const _GlassButton({required this.icon, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(50),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: IconButton(
        icon: Icon(icon, color: SoftModernTheme.forestGreen),
        onPressed: onPressed,
      ),
    );
  }
}

class _GuidanceBullet extends StatelessWidget {
  final String text;
  const _GuidanceBullet({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 6),
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: SoftModernTheme.dangerText,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.lexend(
                fontSize: 14,
                color: SoftModernTheme.textSub,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
