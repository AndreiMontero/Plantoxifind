import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../tflite/classifier.dart';
import '../tflite/result_screen.dart';
import '../../core/services/ai_service.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/utils/confidence.dart';
import '../../core/constants/plant_names.dart';


class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _LiveScanSnapshot {
  final String label;
  final double confidence;
  final List<Map<String, dynamic>>? top3;
  final String? commonName;
  final String? dangerLevel;
  final bool isError;

  const _LiveScanSnapshot({
    this.label = 'Scanning...',
    this.confidence = 0.0,
    this.top3,
    this.commonName,
    this.dangerLevel,
    this.isError = false,
  });

  bool get isScanning => label == 'Scanning...' && !isError;
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  Future<void>? _initializeControllerFuture;
  final ValueNotifier<bool> _dotVisibleNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<_LiveScanSnapshot> _liveScanNotifier =
      ValueNotifier<_LiveScanSnapshot>(const _LiveScanSnapshot());
  Timer? _dotTimer;
  Timer? _commonNameDebounceTimer;
  final Classifier _classifier = Classifier();
  final AiService _aiService = AiService();
  bool _isProcessing = false;
  bool _isStreaming = false;
  bool _isCapturing = false;
  bool _isTorchOn = false;
  bool _isSwitchingCamera = false;
  bool _isTogglingFlash = false;
  int _scanSessionId = 0;
  String _liveLabel = 'Scanning...';
  double _liveConfidence = 0.0;
  List<Map<String, dynamic>>? _liveTop3;

  // Common Name Cache
  final Map<String, String> _commonNameCache = {};
  final Map<String, String> _dangerLevelCache = {};
  final Set<String> _commonNameRequestsInFlight = {};
  String? _liveCommonName;
  String? _liveDangerLevel;

  // Camera Lifecycle
  bool _isDisposed = false;
  String? _lockedSpecimen;
  int _lockedSpecimenMissCount = 0;
  int _consecutiveNonPlantCount = 0;

  // EMA Label Smoothing
  final Map<String, double> _smoothedScores = {};

  // Confirmation Gate
  int _confirmCount = 0;
  String _pendingLabel = '';
  double _smoothedDisplayConf = 0.0;

  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;
  bool _hasCameraError = false;
  String? _cameraErrorMessage;

  bool get _isFrontCamera =>
      _cameras.isNotEmpty &&
      _selectedCameraIndex < _cameras.length &&
      _cameras[_selectedCameraIndex].lensDirection == CameraLensDirection.front;

  @override
  void initState() {
    super.initState();

    _initCamera();
    _classifier.loadModel();
  }

  Future<void> _initCamera() async {
    // Settle window on Android to allow HAL to completely close previous session
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await Future.delayed(const Duration(milliseconds: 160));
      if (!mounted || _isDisposed) return;
    }
    try {
      final cameras = await availableCameras();
      if (_isDisposed) return;
      if (cameras.isNotEmpty) {
        _hasCameraError = false;
        _cameras = cameras;
        // Prefer back/rear camera by checking lensDirection or name keywords
        int backIndex = cameras.indexWhere(
          (c) =>
              c.lensDirection == CameraLensDirection.back ||
              c.name.toLowerCase().contains('back') ||
              c.name.toLowerCase().contains('rear') ||
              c.name.toLowerCase().contains('environment') ||
              (kIsWeb && c.lensDirection != CameraLensDirection.front),
        );
        // On iOS Safari, if back is not labeled, the last camera in the list is typically the rear camera
        if (backIndex == -1 && cameras.length > 1) {
          backIndex = cameras.length - 1;
        }
        _selectedCameraIndex = backIndex != -1 ? backIndex : 0;
        await _startCamera(_cameras[_selectedCameraIndex]);
      } else if (kIsWeb) {
        const defaultWebCamera = CameraDescription(
          name: 'environment',
          lensDirection: CameraLensDirection.back,
          sensorOrientation: 0,
        );
        _cameras = [defaultWebCamera];
        _selectedCameraIndex = 0;
        await _startCamera(defaultWebCamera);
      } else {
        debugPrint("No cameras found");
        if (mounted) {
          setState(() {
            _hasCameraError = true;
            _cameraErrorMessage = "No cameras detected on this device.";
          });
        }
      }
    } catch (e) {
      debugPrint("Error initializing camera: $e");
      if (mounted) {
        setState(() {
          _hasCameraError = true;
          _cameraErrorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _startCamera(CameraDescription description) async {
    if (_isDisposed) return;

    if (_controller != null) {
      final old = _controller;
      _controller = null;
      _stopScanning();
      try {
        if (_isTorchOn) {
          await old?.setFlashMode(FlashMode.off);
        }
      } catch (_) {}
      try {
        await old?.dispose();
      } catch (_) {}
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
    }

    if (_isDisposed) return;

    _isTorchOn = false;

    final newController = CameraController(
      description,
      kIsWeb ? ResolutionPreset.medium : ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: kIsWeb
          ? ImageFormatGroup.unknown
          : (defaultTargetPlatform == TargetPlatform.iOS
              ? ImageFormatGroup.bgra8888
              : ImageFormatGroup.yuv420),
    );

    _controller = newController;

    try {
      _initializeControllerFuture = newController.initialize();
      await _initializeControllerFuture;

      if (_isDisposed || !mounted) {
        try {
          await newController.dispose();
        } catch (_) {}
        return;
      }

      try {
        await newController.setFlashMode(FlashMode.off);
      } catch (_) {}

      // On web, re-query cameras after permission is granted (Safari unlocks camera labels only after stream starts)
      if (kIsWeb) {
        try {
          final reloaded = await availableCameras();
          if (reloaded.length > _cameras.length) {
            _cameras = reloaded;
          }
        } catch (_) {}
      }

      if (mounted && !_isDisposed) {
        setState(() {
          _hasCameraError = false;
        });
      }
    } catch (e) {
      debugPrint("Error initializing camera controller: $e");
      if (mounted && !_isDisposed) {
        setState(() {
          _hasCameraError = true;
          _cameraErrorMessage = e.toString();
        });
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_isProcessing || _isSwitchingCamera || _isTogglingFlash) return;
    _isSwitchingCamera = true;

    try {
      // Extinguish torch before switching
      if (_isTorchOn && _controller != null && _controller!.value.isInitialized) {
        try {
          await _controller!.setFlashMode(FlashMode.off);
        } catch (_) {}
        if (mounted) {
          setState(() => _isTorchOn = false);
        }
      }

      // If only 1 camera is cached on Web, re-fetch available devices
      if (_cameras.length <= 1 && kIsWeb) {
        try {
          final freshCameras = await availableCameras();
          if (freshCameras.isNotEmpty) _cameras = freshCameras;
        } catch (_) {}
      }

      if (_cameras.length < 2) {
        // If browser refuses to enumerate second camera, fallback to native camera picker
        if (kIsWeb) {
          _takeNativePhoto();
        }
        return;
      }
      _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
      await _startCamera(_cameras[_selectedCameraIndex]);
    } catch (e) {
      debugPrint("Error switching camera: $e");
    } finally {
      _isSwitchingCamera = false;
    }
  }

  Future<void> _capturePhotoAndClassify() async {
    if (kIsWeb) {
      await _takeNativePhoto();
      return;
    }

    if (_isProcessing ||
        _controller == null ||
        !_controller!.value.isInitialized) {
      return;
    }

    setState(() => _isCapturing = true);
    setState(() => _isProcessing = true);

    try {
      final image = await _controller!.takePicture();
      if (!mounted) return;

      final result = await _classifier.predict(image.path);
      if (!mounted) return;

      final rawConf = result['confidence'] as double;
      final top3 = (result['top3'] as List?)?.cast<Map<String, dynamic>>();

      if (result['label'] == 'NON PLANT' || result['label'] == 'NON_PLANT') {
        _showNotPlantDialog();
        return;
      }

      await _navigateToResult(
        image.path,
        result['label'],
        rawConf,
        top3Results: top3,
      );
    } catch (e) {
      debugPrint("Error capturing photo: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to capture photo: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _isCapturing = false;
        });
      }
    }
  }

  void _startRealTimeScanning() {
    // Disabled per examination panel revision:
    // EfficientNet-B0 inference runs directly on captured photo or gallery upload.
    return;
  }

  /// Processes a single camera frame asynchronously.
  /// Runs outside the stream callback so the camera is never blocked.
  void _publishLiveScan({bool isError = false}) {
    _liveScanNotifier.value = _LiveScanSnapshot(
      label: _liveLabel,
      confidence: clampConfidence(_liveConfidence),
      top3: _liveTop3,
      commonName: _liveCommonName,
      dangerLevel: _liveDangerLevel,
      isError: isError,
    );
  }

  void _scheduleCommonNameFetch(String label) {
    if (_commonNameCache.containsKey(label) ||
        _commonNameRequestsInFlight.contains(label)) {
      return;
    }

    _commonNameDebounceTimer?.cancel();
    _commonNameDebounceTimer = Timer(const Duration(milliseconds: 200), () {
      if (!mounted ||
          _liveLabel != label ||
          _commonNameCache.containsKey(label) ||
          _commonNameRequestsInFlight.contains(label)) {
        return;
      }

      _commonNameRequestsInFlight.add(label);
      unawaited(
        _fetchCommonName(
          label,
        ).whenComplete(() => _commonNameRequestsInFlight.remove(label)),
      );
    });
  }

  /// Fetches the common name for a label from the API and caches it.
  Future<void> _fetchCommonName(String label) async {
    final scientificName = label.replaceAll('_', ' ');
    final plant = await _aiService.getPlantInfo(scientificName);
    if (!mounted) return;
    if (plant != null && plant.commonName.isNotEmpty) {
      _commonNameCache[label] = plant.commonName;
      _dangerLevelCache[label] = plant.dangerLevel;
    } else {
      _commonNameCache[label] = scientificName;
      _dangerLevelCache[label] = 'unknown';
    }
    // Only update UI if this label is still the active one
    if (_liveLabel == label) {
      _liveCommonName = _commonNameCache[label];
      _liveDangerLevel = _dangerLevelCache[label];
      _publishLiveScan();
    }
  }

  void _stopScanning() {
    _isStreaming = false;
    try {
      _controller?.stopImageStream().catchError((_) {});
    } catch (_) {}
    _dotTimer?.cancel();
    _dotTimer = null;
    _commonNameDebounceTimer?.cancel();
    _commonNameDebounceTimer = null;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _isStreaming = false;
    _scanSessionId++;
    _lockedSpecimen = null;
    _stopScanning();
    _dotTimer?.cancel();
    _commonNameDebounceTimer?.cancel();
    _dotVisibleNotifier.dispose();
    _liveScanNotifier.dispose();

    final c = _controller;
    _controller = null;
    if (c != null) {
      try {
        c.stopImageStream().catchError((_) {});
      } catch (_) {}
      c.dispose().catchError((e) {
        debugPrint('Camera dispose error: $e');
      });
    }
    super.dispose();
  }

  Future<void> _navigateToResult(
    String imagePath,
    String label,
    double confidence, {
    List<Map<String, dynamic>>? top3Results,
  }) async {
    _stopScanning();

    // Turn off torch before leaving camera screen
    if (_isTorchOn && _controller != null && _controller!.value.isInitialized) {
      try {
        await _controller!.setFlashMode(FlashMode.off);
      } catch (_) {}
      if (mounted) {
        setState(() => _isTorchOn = false);
      }
    }

    if (!mounted) return;

    String finalImagePath = imagePath;
    if (kIsWeb && imagePath.startsWith('blob:')) {
      try {
        final bytes = await XFile(imagePath).readAsBytes();
        finalImagePath = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      } catch (_) {}
    }

    if (!mounted) return;

    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => ResultScreen(
              imagePath: finalImagePath,
              tfliteLabel: label,
              tfliteConfidence: clampConfidence(confidence),
              tfliteTop3: top3Results,
            ),
          ),
        )
        .then((_) {
          if (mounted) {
            setState(() {
              _isTorchOn = false;
            });
          }
        });
  }

  Future<void> _toggleTorch() async {
    if (_isSwitchingCamera || _isTogglingFlash || _isFrontCamera) return;
    if (_controller == null || !_controller!.value.isInitialized) return;

    _isTogglingFlash = true;
    try {
      final newMode = _isTorchOn ? FlashMode.off : FlashMode.torch;
      await _controller!.setFlashMode(newMode);
      if (mounted) {
        setState(() => _isTorchOn = !_isTorchOn);
      }
    } catch (e) {
      debugPrint("Error toggling flash: $e");
    } finally {
      _isTogglingFlash = false;
    }
  }

  Future<void> _pickFromGallery() async {
    _stopScanning();
    _isProcessing = true;

    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);

      if (image == null) {
        if (mounted) {
          _isProcessing = false;
        }
        return;
      }

      if (!context.mounted) return;

      final result = await _classifier.predict(image.path);
      if (!context.mounted) return;

      final rawConf = result['confidence'] as double;
      final top3 = (result['top3'] as List?)?.cast<Map<String, dynamic>>();

      if (result['label'] == 'NON PLANT' || result['label'] == 'NON_PLANT') {
        _showNotPlantDialog();
        return;
      }

      await _navigateToResult(
        image.path,
        result['label'],
        rawConf,
        top3Results: top3,
      );
    } catch (e) {
      debugPrint("Error picking image: $e");
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) _isProcessing = false;
    }
  }

  Future<void> _takeNativePhoto() async {
    _stopScanning();
    _isProcessing = true;

    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.camera,
        preferredCameraDevice: CameraDevice.rear,
      );

      if (image == null) {
        if (mounted) {
          _isProcessing = false;
          _startRealTimeScanning();
        }
        return;
      }

      if (!context.mounted) return;

      final result = await _classifier.predict(image.path);
      if (!context.mounted) return;

      final rawConf = result['confidence'] as double;
      final top3 = (result['top3'] as List?)?.cast<Map<String, dynamic>>();

      if (result['label'] == 'NON PLANT' || result['label'] == 'NON_PLANT') {
        _showNotPlantDialog();
        return;
      }

      await _navigateToResult(
        image.path,
        result['label'],
        rawConf,
        top3Results: top3,
      );
    } catch (e) {
      debugPrint("Error taking native photo: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error: $e')));
      _startRealTimeScanning();
    } finally {
      if (mounted) _isProcessing = false;
    }
  }

  void _showNotPlantDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        backgroundColor: SoftModernTheme.surfaceWhite,
        icon: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SoftModernTheme.cautionText.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: const Icon(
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
          'The camera does not detect a plant in frame. Please point the camera at a leaf, flower, or plant stem.',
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
            child: ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: SoftModernTheme.forestGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Try Again', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<void>(
        future: _initializeControllerFuture,
        builder: (context, snapshot) {
          final isReady = _controller != null &&
              _controller!.value.isInitialized &&
              snapshot.connectionState == ConnectionState.done;

          if (isReady) {
            return Stack(
              fit: StackFit.expand,
              children: [
                // 1. Full screen camera preview (aspect-ratio corrected)
                _buildCameraPreview(context),

                // 2. Dark Overlay Tint
                Container(color: Colors.black.withValues(alpha: 0.4)),

                // 3. Top Header Area (Glassmorphism)
                Positioned(
                  top: MediaQuery.of(context).padding.top + 16,
                  left: 16,
                  right: 16,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Left: Close
                      Semantics(
                        label: 'Close camera',
                        button: true,
                        child: _buildGlassButton(
                          icon: Icons.close,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                      ),

                      // Right: Flash
                      if (!_isFrontCamera)
                        Semantics(
                          label: _isTorchOn
                              ? 'Turn off flash'
                              : 'Turn on flash',
                          button: true,
                          child: _buildGlassButton(
                            icon: _isTorchOn
                                ? Icons.flash_on
                                : Icons.flash_off,
                            onTap: _toggleTorch,
                            active: _isTorchOn,
                          ),
                        ),
                    ],
                  ),
                ),

                // 4. Center Framing Reticle (Corner Brackets)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 260,
                        height: 260,
                        child: CustomPaint(
                          size: const Size(260, 260),
                          painter: CornerBracketPainter(
                            color: Colors.white.withValues(alpha: 0.85),
                            strokeWidth: 4,
                            cornerLength: 40,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.15),
                          ),
                        ),
                        child: Text(
                          'Point at plant and tap to identify',
                          style: GoogleFonts.lexend(
                            color: Colors.white.withValues(alpha: 0.95),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 5. Bottom Controls: Warning Banner + Action Bar
                Positioned(
                  bottom: MediaQuery.of(context).padding.bottom + 20,
                  left: 20,
                  right: 20,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Safety Warning Banner
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFFB45309,
                          ).withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Do not touch the plant — it may be dangerous',
                                style: GoogleFonts.lexend(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Control Bar (Gallery - Shutter - Flip Camera)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            // Gallery Button
                            Semantics(
                              label: 'Pick photo from gallery',
                              button: true,
                              child: InkWell(
                                onTap: _isProcessing ? null : _pickFromGallery,
                                borderRadius: BorderRadius.circular(16),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.photo_library_outlined,
                                        color: Colors.white,
                                        size: 26,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Gallery',
                                        style: GoogleFonts.lexend(
                                          color: Colors.white.withValues(
                                            alpha: 0.85,
                                          ),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                            // Main Shutter Button
                            Semantics(
                              label: 'Capture plant photo and identify',
                              button: true,
                              child: GestureDetector(
                                onTap: _isProcessing
                                    ? null
                                    : _capturePhotoAndClassify,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 74,
                                      height: 74,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 4,
                                        ),
                                        color: Colors.white.withValues(
                                          alpha: 0.2,
                                        ),
                                      ),
                                      child: Center(
                                        child: Container(
                                          width: 58,
                                          height: 58,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: _isProcessing
                                                ? Colors.white.withValues(
                                                    alpha: 0.5,
                                                  )
                                                : Colors.white,
                                          ),
                                          child: _isProcessing
                                              ? const Padding(
                                                  padding: EdgeInsets.all(16.0),
                                                  child:
                                                      CircularProgressIndicator(
                                                    color: SoftModernTheme
                                                        .forestGreen,
                                                    strokeWidth: 3,
                                                  ),
                                                )
                                              : const Icon(
                                                  Icons.camera_alt_rounded,
                                                  color: SoftModernTheme
                                                      .forestGreen,
                                                  size: 30,
                                                ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _isProcessing
                                          ? 'Analyzing...'
                                          : 'Tap to Identify',
                                      style: GoogleFonts.lexend(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // Flip Camera Button
                            Semantics(
                              label: 'Flip camera',
                              button: true,
                              child: InkWell(
                                onTap: (_isProcessing ||
                                        _isSwitchingCamera ||
                                        (_cameras.length <= 1 && !kIsWeb))
                                    ? null
                                    : _switchCamera,
                                borderRadius: BorderRadius.circular(16),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.flip_camera_ios_outlined,
                                        color: (_cameras.length > 1 || kIsWeb)
                                            ? Colors.white
                                            : Colors.white.withValues(
                                                alpha: 0.3,
                                              ),
                                        size: 26,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Flip',
                                        style: GoogleFonts.lexend(
                                          color: (_cameras.length > 1 || kIsWeb)
                                              ? Colors.white.withValues(
                                                  alpha: 0.85,
                                                )
                                              : Colors.white.withValues(
                                                  alpha: 0.3,
                                                ),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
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
                    ],
                  ),
                ),
                // (AI scan removed — cloud classification now runs seamlessly on lock-in)

                // Capture overlay — instructs user to hold still
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: !_isCapturing,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 120),
                      curve: Curves.easeOutQuart,
                      opacity: _isCapturing ? 1.0 : 0.0,
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.85),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.pan_tool_rounded,
                              color: Colors.white,
                              size: 48,
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Hold Still',
                              style: GoogleFonts.bitter(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Capturing image...',
                              style: GoogleFonts.lexend(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          } else if (_hasCameraError || snapshot.hasError) {
            return _buildCameraFallbackView(context);
          } else {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(
                    color: SoftModernTheme.forestGreen,
                    strokeWidth: 3,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Starting camera...',
                    style: GoogleFonts.lexend(
                      color: Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            );
          }
        },
      ),
    );
  }

  Widget _buildCameraFallbackView(BuildContext context) {
    if (_isProcessing) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(
                color: SoftModernTheme.forestGreen,
                strokeWidth: 3,
              ),
              const SizedBox(height: 20),
              Text(
                'Analyzing plant image...',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      child: Stack(
        children: [
          // Top back button
          Positioned(
            top: 16,
            left: 16,
            child: Semantics(
              label: 'Go back',
              button: true,
              child: _buildGlassButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
          ),

          // Main centered content directly on the screen without card boxes
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.photo_library_outlined,
                    size: 52,
                    color: Colors.white70,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Upload Plant Photo',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choose a plant photo from your device to identify toxicity.',
                    style: GoogleFonts.poppins(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Live camera preview is unavailable in this browser.',
                    style: GoogleFonts.poppins(
                      color: Colors.white54,
                      fontSize: 13,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (_cameraErrorMessage != null &&
                      _cameraErrorMessage!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      _cameraErrorMessage!,
                      style: GoogleFonts.poppins(
                        color: Colors.white38,
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _pickFromGallery,
                    icon: const Icon(Icons.photo_library_rounded, size: 20),
                    label: Text(
                      'Choose from Gallery',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SoftModernTheme.forestGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _hasCameraError = false;
                        _cameraErrorMessage = null;
                      });
                      _initCamera();
                    },
                    icon: const Icon(
                      Icons.videocam_outlined,
                      size: 18,
                      color: SoftModernTheme.sageGreen,
                    ),
                    label: Text(
                      'Try Camera Again',
                      style: GoogleFonts.poppins(
                        color: SoftModernTheme.sageGreen,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Go Back',
                      style: GoogleFonts.poppins(
                        color: Colors.white60,
                        fontSize: 14,
                      ),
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

  Widget _buildCameraPreview(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const SizedBox.expand();
    }

    final previewSize = _controller!.value.previewSize;
    if (previewSize == null) {
      return SizedBox.expand(child: CameraPreview(_controller!));
    }

    if (kIsWeb) {
      return Container(
        color: const Color(0xFF121812),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  color: Colors.white70,
                  size: 42,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Ready to Scan',
                style: GoogleFonts.lexend(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tap the button below to capture with camera',
                style: GoogleFonts.lexend(
                  color: Colors.white60,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Native Mobile (Android / iOS)
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: previewSize.height,
          height: previewSize.width,
          child: CameraPreview(_controller!),
        ),
      ),
    );
  }

  // Helper widget for glass buttons
  Widget _buildGlassButton({
    required IconData icon,
    required VoidCallback onTap,
    bool active = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(25),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFFFFD60A).withValues(alpha: 0.85)
              : Colors.black.withValues(alpha: 0.6),
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          color: active ? Colors.black : Colors.white,
          size: 20,
        ),
      ),
    );
  }
}

// Custom Painter for the viewfinder brackets
class CornerBracketPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double cornerLength;

  CornerBracketPainter({
    required this.color,
    required this.strokeWidth,
    required this.cornerLength,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;
    final r = 20.0; // border radius of the brackets

    // Top Left
    var path = Path()
      ..moveTo(0, cornerLength)
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..lineTo(cornerLength, 0);
    canvas.drawPath(path, paint);

    // Top Right
    path = Path()
      ..moveTo(w - cornerLength, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..lineTo(w, cornerLength);
    canvas.drawPath(path, paint);

    // Bottom Right
    path = Path()
      ..moveTo(w, h - cornerLength)
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: Radius.circular(r))
      ..lineTo(w - cornerLength, h);
    canvas.drawPath(path, paint);

    // Bottom Left
    path = Path()
      ..moveTo(cornerLength, h)
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: Radius.circular(r))
      ..lineTo(0, h - cornerLength);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
