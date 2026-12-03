import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/community_service.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/platform_image.dart';

/// Screen to edit a flagged post so it can be restored to the community feed.
class EditPostScreen extends StatefulWidget {
  final String submissionId;

  const EditPostScreen({super.key, required this.submissionId});

  @override
  State<EditPostScreen> createState() => _EditPostScreenState();
}

class _EditPostScreenState extends State<EditPostScreen> {
  final NotificationService _service = NotificationService();
  final TextEditingController _notesController = TextEditingController();
  String? _selectedCity;
  AppLocation? _currentLocation;
  String _existingLocation = 'Unknown';
  String? _locationError;

  bool _loading = true;
  bool _submitting = false;
  bool _isLocating = false;
  String _imageUrl = '';
  String? _moderationMessage;
  XFile? _newImage;
  bool get _showLegacyLocationPicker => false;

  @override
  void initState() {
    super.initState();
    _fetchPost();
  }

  Future<void> _fetchPost() async {
    final data = await _service.getOwnSubmission(widget.submissionId);
    if (data != null && mounted) {
      setState(() {
        _notesController.text = data['notes'] ?? '';
        final loc = data['location'] ?? '';
        const ncrCities = ['Caloocan', 'Las Piñas', 'Makati', 'Malabon', 'Mandaluyong', 'Manila', 'Marikina', 'Muntinlupa', 'Navotas', 'Parañaque', 'Pasay', 'Pasig', 'Pateros', 'Quezon City', 'San Juan', 'Taguig', 'Valenzuela'];
        _selectedCity = ncrCities.contains(loc) ? loc : null;
        _existingLocation = loc.isNotEmpty ? loc : 'Unknown';
        final lat = (data['location_latitude'] as num?)?.toDouble();
        final lng = (data['location_longitude'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          _currentLocation = AppLocation(
            label: _existingLocation,
            latitude: lat,
            longitude: lng,
            isOutsideNcr: data['is_outside_ncr'] ?? false,
          );
        }
        _imageUrl = data['image_url'] ?? '';
        _moderationMessage = data['moderation_message'];
        _loading = false;
      });
    } else if (mounted) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load post')),
      );
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked != null && mounted) {
      setState(() => _newImage = picked);
    }
  }

  Future<void> _submitEdit() async {
    final newNotes = _notesController.text.trim();
    if (newNotes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Description cannot be empty')),
      );
      return;
    }

    setState(() => _submitting = true);

    final success = await _service.editSubmission(
      widget.submissionId,
      newNotes,
      _currentLocation?.label ?? _selectedCity ?? _existingLocation,
      latitude: _currentLocation?.latitude,
      longitude: _currentLocation?.longitude,
      isOutsideNcr: _currentLocation?.isOutsideNcr,
      newImage: _newImage,
    );

    if (mounted) {
      setState(() => _submitting = false);
      if (success) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Post updated! It\'s now visible in the community feed.'),
            backgroundColor: SoftModernTheme.forestGreen,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to update post. Try again.'),
            backgroundColor: SoftModernTheme.dangerRed,
          ),
        );
      }
    }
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
        _existingLocation = location.label;
        _selectedCity = null;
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
            'Could not detect your location. You can still save without GPS.';
        _isLocating = false;
      });
    }
  }

  void _clearLocation() {
    setState(() {
      _currentLocation = null;
      _existingLocation = 'Unknown';
      _selectedCity = null;
      _locationError = null;
    });
  }

  Future<void> _deletePost() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Post'),
        content: const Text(
          'Are you sure you want to delete this post? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _submitting = true);

    final success = await CommunityService().deleteSubmission(widget.submissionId);

    if (mounted) {
      setState(() => _submitting = false);
      if (success) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Post deleted.'),
            backgroundColor: SoftModernTheme.forestGreen,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to delete post. Try again.'),
            backgroundColor: SoftModernTheme.dangerRed,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      appBar: AppBar(
        title: const Text(
          'Edit Post',
          style: TextStyle(
            color: SoftModernTheme.forestGreen,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: SoftModernTheme.forestGreen),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.only(
                    left: 20, right: 20, top: 12, bottom: 120,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Moderation message banner
                      if (_moderationMessage != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.warning_amber,
                                  color: Colors.orange.shade700, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Admin Feedback',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: Colors.orange.shade800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _moderationMessage!,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.orange.shade900,
                                        height: 1.3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Image preview (tappable to replace)
                      _buildSectionLabel('POST IMAGE'),
                      GestureDetector(
                        onTap: _pickImage,
                        child: Container(
                          width: double.infinity,
                          height: 200,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: Colors.grey.shade200,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (_newImage != null)
                                buildLocalImage(_newImage!.path, fit: BoxFit.cover)
                              else if (_imageUrl.isNotEmpty)
                                CachedNetworkImage(
                                    imageUrl: _imageUrl,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) => const Center(
                                      child: Icon(Icons.image_not_supported,
                                          size: 40, color: Colors.grey),
                                    ),
                                  )
                              else
                                const Center(
                                  child: Icon(Icons.image, size: 40, color: Colors.grey),
                                ),
                              Positioned(
                                bottom: 8,
                                right: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.camera_alt, color: Colors.white, size: 14),
                                      SizedBox(width: 4),
                                      Text(
                                        'Change',
                                        style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Notes editor
                      _buildSectionLabel('YOUR DESCRIPTION'),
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
                        child: TextField(
                          controller: _notesController,
                          maxLines: 5,
                          maxLength: 200,
                          decoration: const InputDecoration(
                            hintText: 'Update your post description...',
                            hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.all(16),
                            counterText: '',
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Location editor
                      _buildSectionLabel('LOCATION (Optional)'),
                      _buildLocationPicker(),
                      if (_showLegacyLocationPicker)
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
                        child: DropdownButtonFormField<String>(
                          value: _selectedCity,
                          decoration: const InputDecoration(
                            hintText: 'Select city',
                            hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 16, vertical: 16,
                            ),
                            prefixIcon: Icon(Icons.place, color: Colors.grey),
                          ),
                          isExpanded: true,
                          icon: const Icon(Icons.arrow_drop_down, color: Colors.grey),
                          items: const [
                            'Caloocan', 'Las Piñas', 'Makati', 'Malabon', 'Mandaluyong',
                            'Manila', 'Marikina', 'Muntinlupa', 'Navotas', 'Parañaque',
                            'Pasay', 'Pasig', 'Pateros', 'Quezon City', 'San Juan',
                            'Taguig', 'Valenzuela',
                          ].map((city) => DropdownMenuItem(
                            value: city,
                            child: Text(city, style: const TextStyle(fontSize: 14)),
                          )).toList(),
                          onChanged: (value) => setState(() => _selectedCity = value),
                        ),
                      ),
                    ],
                  ),
                ),

                // Fixed bottom buttons
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 20,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: double.infinity,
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
                          onPressed: _submitting ? null : _submitEdit,
                          icon: _submitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check_circle_outline,
                                  color: Colors.white),
                          label: Text(
                            _submitting ? 'Saving...' : 'Save & Restore Post',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SoftModernTheme.forestGreen,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: TextButton.icon(
                          onPressed: _submitting ? null : _deletePost,
                          icon: const Icon(Icons.delete_outline,
                              size: 18, color: Colors.red),
                          label: const Text(
                            'Delete Post',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.red,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildLocationPicker() {
    final location = _currentLocation;
    final existing = _existingLocation != 'Unknown' ? _existingLocation : null;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (location == null) ...[
            if (existing != null) ...[
              Row(
                children: [
                  const Icon(
                    Icons.place_outlined,
                    color: SoftModernTheme.forestGreen,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      existing,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: SoftModernTheme.textDark,
                      ),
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
              const SizedBox(height: 10),
            ],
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
                label: Text(_isLocating ? 'Detecting...' : 'Use current location'),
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
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  color: SoftModernTheme.forestGreen,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        location.label,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: SoftModernTheme.textDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${location.latitude.toStringAsFixed(5)}, '
                        '${location.longitude.toStringAsFixed(5)}',
                        style: const TextStyle(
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
              const SizedBox(height: 10),
              const Text(
                'Outside NCR: expert coverage may be less reliable.',
                style: TextStyle(
                  fontSize: 12,
                  color: SoftModernTheme.cautionText,
                ),
              ),
            ],
          ],
          if (_locationError != null) ...[
            const SizedBox(height: 10),
            Text(
              _locationError!,
              style: const TextStyle(
                fontSize: 12,
                color: SoftModernTheme.cautionText,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
