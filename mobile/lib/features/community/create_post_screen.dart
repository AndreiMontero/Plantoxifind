import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/services/community_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/utils/platform_image.dart';
import '../tflite/classifier.dart';

class CreatePostScreen extends StatefulWidget {
  final dynamic initialImage;
  final bool initialIsEducational;

  const CreatePostScreen({
    super.key,
    this.initialImage,
    this.initialIsEducational = false,
  });

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final TextEditingController _questionController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  AppLocation? _currentLocation;
  String? _locationError;
  String? _selectedCity;
  final List<XFile> _images = [];
  bool _isSubmitting = false;
  bool _isLocating = false;
  late bool _isEducational;
  final _imagePicker = ImagePicker();
  bool _hasRemovedContent = false;
  bool get _showLegacyLocationPicker => false;

  @override
  void initState() {
    super.initState();
    _isEducational = widget.initialIsEducational;
    if (widget.initialImage != null) {
      if (widget.initialImage is XFile) {
        _images.add(widget.initialImage as XFile);
      } else if (widget.initialImage is String) {
        _images.add(XFile(widget.initialImage as String));
      } else {
        _images.add(XFile(widget.initialImage.path));
      }
    }
    _checkRemovedContent();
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

  Future<void> _pickImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
      );
      if (image != null) {
        if (_images.length >= 5) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('You can only upload up to 5 images.'),
              ),
            );
          }
          return;
        }
        setState(() {
          _images.add(image);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error picking image: $e')));
      }
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final List<XFile> selectedImages = await _imagePicker.pickMultiImage(
        imageQuality: 80,
      );
      if (selectedImages.isNotEmpty) {
        if (_images.length + selectedImages.length > 5) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'You can only upload up to 5 images. Please select fewer.',
                ),
              ),
            );
          }
          return;
        }
        setState(() {
          _images.addAll(selectedImages);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error picking image: $e')));
      }
    }
  }

  void _removeImage(int index) {
    setState(() {
      _images.removeAt(index);
    });
  }

  Future<void> _submitPost() async {
    if (_questionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add a question or description')),
      );
      return;
    }

    if (_images.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add at least one image')),
      );
      return;
    }

    final authService = AuthService();
    final userId = authService.currentUser?.id ?? 'anonymous';

    setState(() => _isSubmitting = true);

    try {
      String? predictedSpecies;
      double? predictedConfidence;
      if (!kIsWeb && _images.isNotEmpty) {
        final classifier = Classifier();
        try {
          await classifier.loadModel();
          if (classifier.isLoaded) {
            final res = await classifier.predict(_images.first.path);
            final label = res['label']?.toString() ?? '';
            final conf = (res['confidence'] as num?)?.toDouble() ?? 0.0;
            if (label.isNotEmpty &&
                label != 'Unknown' &&
                label != 'NON PLANT' &&
                label != 'NON_PLANT' &&
                !label.startsWith('Error') &&
                !label.startsWith('[ERR]') &&
                conf >= 0.35) {
              predictedSpecies = label;
              predictedConfidence = conf;
            }
          }
        } catch (e) {
          debugPrint('On-device pre-classification skipped: $e');
        } finally {
          classifier.close();
        }
      }

      // Pass all selected images to the service
      final success = await CommunityService().createPost(
        userId: userId,
        images: _images,
        question: _questionController.text.trim(),
        location: _currentLocation?.label ?? 'Unknown',
        latitude: _currentLocation?.latitude,
        longitude: _currentLocation?.longitude,
        isOutsideNcr: _currentLocation?.isOutsideNcr,
        userName: authService.currentUser?.name,
        userPhotoUrl: authService.currentUser?.photoUrl,
        postType: _isEducational ? 'EDUCATIONAL' : 'QUESTION',
        title: _isEducational ? _titleController.text.trim() : null,
        predictedSpecies: predictedSpecies,
        predictedConfidence: predictedConfidence,
      );

      if (mounted) {
        if (success) {
          Navigator.pop(context, true); // Return true to trigger refresh
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Posted to Community Feed!'),
              backgroundColor: SoftModernTheme.forestGreen,
            ),
          );
        } else {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to post. Please try again.'),
              backgroundColor: SoftModernTheme.dangerRed,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        final cleanMsg = e.toString().replaceFirst('Exception: ', '');
        final lower = cleanMsg.toLowerCase();
        if (lower.contains('safety') ||
            lower.contains('inappropriate') ||
            lower.contains('prohibited') ||
            lower.contains('banned') ||
            lower.contains('guideline') ||
            lower.contains('nudity') ||
            lower.contains('rejected')) {
          _showModerationWarningDialog(cleanMsg);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(cleanMsg),
              backgroundColor: SoftModernTheme.dangerRed,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      }
    }
  }

  void _showModerationWarningDialog(String reason) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: SoftModernTheme.surfaceWhite,
        icon: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SoftModernTheme.dangerRed.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.shield_outlined,
            size: 36,
            color: SoftModernTheme.dangerRed,
          ),
        ),
        title: Text(
          'Post Not Allowed',
          style: GoogleFonts.bitter(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: SoftModernTheme.textDark,
          ),
        ),
        content: Text(
          reason,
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
              child: const Text('I Understand', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _useCurrentLocation() async {
    setState(() {
      _isLocating = true;
      _locationError = null;
    });

    try {
      final location = await LocationService().getCurrentLocation();
      if (!mounted) return;
      setState(() {
        _currentLocation = location;
        _isLocating = false;
      });
    } on LocationException catch (e) {
      if (!mounted) return;
      setState(() {
        _locationError = e.message;
        _isLocating = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locationError =
            'Could not detect your location. You can still post without GPS.';
        _isLocating = false;
      });
    }
  }

  void _clearLocation() {
    setState(() {
      _currentLocation = null;
      _locationError = null;
    });
  }

  // --- UI HELPER BUILDERS ---

  Widget _buildSectionHeader(String title, {bool isRequired = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: GoogleFonts.lexend(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: SoftModernTheme.textMuted,
              letterSpacing: 1.1,
            ),
          ),
          if (isRequired)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: SoftModernTheme.forestGreen.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Required',
                style: GoogleFonts.lexend(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: SoftModernTheme.forestGreen,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildImageUploaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_images.isEmpty)
            Row(
              children: [
                Expanded(
                  child: _buildDashedUploadBox(
                    icon: Icons.photo_camera,
                    label: "Camera",
                    onTap: _pickImage,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildDashedUploadBox(
                    icon: Icons.photo_library,
                    label: "Gallery",
                    onTap: _pickFromGallery,
                  ),
                ),
              ],
            )
          else
            Column(
              children: [
                // Render chosen images in a horizontal list
                SizedBox(
                  height: 200,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _images.length,
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: EdgeInsets.only(
                          right: index < _images.length - 1 ? 12.0 : 0,
                        ),
                        child: Stack(
                          alignment: Alignment.topRight,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: buildLocalImage(
                                _images[index].path,
                                height: 200,
                                width: 200,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: GestureDetector(
                                onTap: () => _removeImage(index),
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black12,
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.close,
                                    size: 16,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),

                if (_images.length < 5)
                  GestureDetector(
                    onTap: _pickFromGallery,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade300),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_photo_alternate,
                            color: SoftModernTheme.textMuted,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "Add another image (${_images.length}/5)",
                            style: GoogleFonts.lexend(
                              color: SoftModernTheme.textSub,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          const Center(
            child: Text(
              "Upload clear photos of leaves, flowers, or bark for better identification.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.black45),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashedUploadBox({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Semantics(
      label: label,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: SoftModernTheme.sageGreen.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SoftModernTheme.forestGreen.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: SoftModernTheme.forestGreen, size: 28),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                style: GoogleFonts.lexend(
                  color: SoftModernTheme.textSub,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInputLabel(_isEducational ? "TITLE" : "YOUR QUESTION"),
          if (_isEducational) ...[
            Container(
              decoration: BoxDecoration(
                color: SoftModernTheme.creamBackground,
                borderRadius: BorderRadius.circular(16),
              ),
              child: TextField(
                controller: _titleController,
                maxLength: 100,
                decoration: const InputDecoration(
                  hintText: 'e.g., How to identify Oleander',
                  hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.all(16),
                  counterText: "",
                ),
              ),
            ),
            const SizedBox(height: 16),
            _buildInputLabel("DESCRIPTION"),
          ],
          Container(
            decoration: BoxDecoration(
              color: SoftModernTheme.creamBackground,
              borderRadius: BorderRadius.circular(16),
            ),
            child: TextField(
              controller: _questionController,
              maxLines: 4,
              maxLength: 200,
              decoration: InputDecoration(
                hintText: _isEducational
                    ? 'Share your knowledge about this plant...'
                    : 'What plant is this? Is it safe for pets?',
                hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.all(16),
                counterText: "",
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: ValueListenableBuilder(
              valueListenable: _questionController,
              builder: (_, __, ___) => Text(
                '${_questionController.text.length}/200',
                style: GoogleFonts.lexend(
                  fontSize: 11,
                  color: _questionController.text.length > 180
                      ? SoftModernTheme.cautionText
                      : SoftModernTheme.textMuted,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          _buildInputLabel("LOCATION (Optional)"),
          _buildLocationPicker(),
          if (_showLegacyLocationPicker)
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children:
                    [
                      'Caloocan',
                      'Las Piñas',
                      'Makati',
                      'Malabon',
                      'Mandaluyong',
                      'Manila',
                      'Marikina',
                      'Muntinlupa',
                      'Navotas',
                      'Parañaque',
                      'Pasay',
                      'Pasig',
                      'Pateros',
                      'Quezon City',
                      'San Juan',
                      'Taguig',
                      'Valenzuela',
                    ].map((city) {
                      final selected = _selectedCity == city;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: GestureDetector(
                          onTap: () => setState(
                            () => _selectedCity = selected ? null : city,
                          ),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutQuart,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? SoftModernTheme.forestGreen
                                  : SoftModernTheme.creamBackground,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: selected
                                    ? SoftModernTheme.forestGreen
                                    : SoftModernTheme.sageGreen,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              city,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? Colors.white
                                    : SoftModernTheme.textSub,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLocationPicker() {
    final location = _currentLocation;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SoftModernTheme.creamBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SoftModernTheme.sageGreen.withValues(alpha: 0.65),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (location == null) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isLocating ? null : _useCurrentLocation,
                icon: _isLocating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded, size: 18),
                label: Text(
                  _isLocating ? 'Detecting...' : 'Use current location',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: SoftModernTheme.forestGreen,
                  side: const BorderSide(color: SoftModernTheme.forestGreen),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Location is optional. GPS helps experts understand where the plant was found.',
              style: GoogleFonts.lexend(
                fontSize: 12,
                height: 1.4,
                color: SoftModernTheme.textMuted,
              ),
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: SoftModernTheme.forestGreen.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: SoftModernTheme.forestGreen,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        location.label,
                        style: GoogleFonts.lexend(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: SoftModernTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${location.latitude.toStringAsFixed(5)}, '
                        '${location.longitude.toStringAsFixed(5)}',
                        style: GoogleFonts.lexend(
                          fontSize: 11,
                          color: SoftModernTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Clear location',
                  onPressed: _clearLocation,
                  icon: const Icon(Icons.close_rounded),
                  color: SoftModernTheme.textMuted,
                ),
              ],
            ),
            if (location.isOutsideNcr) ...[
              const SizedBox(height: 12),
              _buildOutsideNcrWarning(),
            ],
          ],
          if (_locationError != null) ...[
            const SizedBox(height: 10),
            Text(
              _locationError!,
              style: GoogleFonts.lexend(
                fontSize: 12,
                height: 1.4,
                color: SoftModernTheme.cautionText,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOutsideNcrWarning() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SoftModernTheme.cautionBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: SoftModernTheme.cautionText.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: SoftModernTheme.cautionText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'This appears to be outside NCR. PlanToxiFind is optimized for NCR plants, so expert coverage may be less reliable.',
              style: GoogleFonts.lexend(
                fontSize: 12,
                height: 1.4,
                color: SoftModernTheme.cautionText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, left: 4),
      child: Text(
        label,
        style: GoogleFonts.lexend(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: SoftModernTheme.textMuted,
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      appBar: AppBar(
        title: Text(
          _isEducational ? 'Share Tip' : 'Ask Community',
          style: GoogleFonts.bitter(
            color: SoftModernTheme.forestGreen,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: SoftModernTheme.forestGreen),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: 120,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.02),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              label: 'Ask Question',
                              button: true,
                              selected: !_isEducational,
                              child: InkWell(
                                onTap: () => setState(() => _isEducational = false),
                                borderRadius: BorderRadius.circular(12),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOutQuart,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  decoration: BoxDecoration(
                                    color: !_isEducational
                                        ? SoftModernTheme.forestGreen
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'Ask Question',
                                    style: GoogleFonts.lexend(
                                      color: !_isEducational
                                          ? Colors.white
                                          : SoftModernTheme.textSub,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Semantics(
                              label: 'Share Tip',
                              button: true,
                              selected: _isEducational,
                              child: InkWell(
                                onTap: () => setState(() => _isEducational = true),
                                borderRadius: BorderRadius.circular(12),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOutQuart,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  decoration: BoxDecoration(
                                    color: _isEducational
                                        ? SoftModernTheme.forestGreen
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'Share Tip',
                                    style: GoogleFonts.lexend(
                                      color: _isEducational
                                          ? Colors.white
                                          : SoftModernTheme.textSub,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    if (_hasRemovedContent) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: SoftModernTheme.dangerBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: SoftModernTheme.dangerRed.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: SoftModernTheme.dangerRed,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'One or more of your posts or comments were removed for violating community guidelines. Further violations may result in account suspension.',
                                style: GoogleFonts.lexend(
                                  fontSize: 12,
                                  color: SoftModernTheme.dangerText,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    _buildSectionHeader("PLANT IMAGES", isRequired: true),
                    _buildImageUploaderCard(),

                    const SizedBox(height: 24),

                    _buildSectionHeader("DETAILS", isRequired: false),
                    _buildDetailsCard(),
                  ],
                ),
              ),
            ),
          ),

          // Fixed Bottom Submit Button
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.of(context).padding.bottom + 16,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    height: 56,
                    decoration: BoxDecoration(
                      boxShadow: [
                        BoxShadow(
                          color: SoftModernTheme.forestGreen.withValues(alpha: 0.3),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ElevatedButton.icon(
                      onPressed: _isSubmitting ? null : _submitPost,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.send_rounded, color: Colors.white),
                      label: Text(
                        _isSubmitting
                            ? 'Posting...'
                            : _isEducational
                            ? 'Share Tip'
                            : 'Post Question',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SoftModernTheme.forestGreen,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30), // Pill shape
                        ),
                        elevation: 0,
                      ),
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
}
