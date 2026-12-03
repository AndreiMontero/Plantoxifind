import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/ai_service.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/widgets/reference_image_preview.dart';

class PlantDetailScreen extends StatefulWidget {
  final String scientificName;
  const PlantDetailScreen({super.key, required this.scientificName});

  @override
  State<PlantDetailScreen> createState() => _PlantDetailScreenState();
}

class _PlantDetailScreenState extends State<PlantDetailScreen> {
  final _aiService = AiService();
  Plant? _plant;
  bool _isLoading = true;
  String? _error;

  // SoftModernTheme.forestGreen 2192 SoftModernTheme.forestGreen;
  // SoftModernTheme.textDark 2192 SoftModernTheme.textDark;

  @override
  void initState() {
    super.initState();
    _fetchPlant();
  }

  Future<void> _fetchPlant({bool forceRefresh = false}) async {
    try {
      final plant = await _aiService.getPlantInfo(
        widget.scientificName,
        forceRefresh: forceRefresh,
      );
      if (mounted) {
        setState(() {
          _plant = plant;
          _isLoading = false;
          if (plant == null) _error = "Plant not found";
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = "Failed to load plant info";
          _isLoading = false;
        });
      }
    }
  }

  Color _toxicityColor(String level) {
    switch (level.toLowerCase()) {
      case 'toxic':
        return Colors.red;
      case 'caution':
        return Colors.orange;
      case 'safe':
        return SoftModernTheme.forestGreen;
      default:
        return Colors.grey;
    }
  }

  IconData _toxicityIcon(String level) {
    switch (level.toLowerCase()) {
      case 'toxic':
        return Icons.dangerous_rounded;
      case 'caution':
        return Icons.warning_amber_rounded;
      case 'safe':
        return Icons.check_circle_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  String _toxicityLabel(String level) {
    switch (level.toLowerCase()) {
      case 'toxic':
        return 'Toxic';
      case 'caution':
        return 'Caution';
      case 'safe':
        return 'Safe';
      default:
        return 'Unknown';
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
          : _buildContent(),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 56, color: Colors.grey),
          const SizedBox(height: 12),
          Text(
            _error!,
            style: GoogleFonts.lexend(color: Colors.grey, fontSize: 16),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Go Back"),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    final plant = _plant!;
    final color = _toxicityColor(plant.dangerLevel);
    final icon = _toxicityIcon(plant.dangerLevel);
    final label = _toxicityLabel(plant.dangerLevel);

    return RefreshIndicator(
      color: SoftModernTheme.forestGreen,
      onRefresh: () => _fetchPlant(forceRefresh: true),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
      slivers: [
        // App bar with plant name
        SliverAppBar(
          backgroundColor: SoftModernTheme.creamBackground,
          elevation: 0,
          scrolledUnderElevation: 0,
          pinned: true,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: SoftModernTheme.textDark,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            plant.commonName.isNotEmpty
                ? plant.commonName
                : plant.scientificName,
            style: GoogleFonts.lexend(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: SoftModernTheme.textDark,
            ),
          ),
        ),

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Plant header
                const SizedBox(height: 8),
                if (plant.commonName.isNotEmpty)
                  Text(
                    plant.commonName,
                    style: GoogleFonts.lexend(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: SoftModernTheme.textDark,
                    ),
                  ),
                Text(
                  plant.scientificName,
                  style: GoogleFonts.lexend(
                    fontSize: 16,
                    fontStyle: FontStyle.italic,
                    color: Colors.grey.shade600,
                  ),
                ),
                if (plant.family.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    "Family: ${plant.family}",
                    style: GoogleFonts.lexend(fontSize: 13, color: Colors.grey),
                  ),
                ],

                const SizedBox(height: 20),

                // Toxicity banner
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: color.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(icon, color: color, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              style: GoogleFonts.lexend(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                            ),
                            if (plant.toxicitySource.isNotEmpty)
                              Text(
                                plant.toxicitySource,
                                style: GoogleFonts.lexend(
                                  fontSize: 13,
                                  color: color.withValues(alpha: 0.8),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Description
                if (plant.description.isNotEmpty) ...[
                  _SectionHeader(title: "Description"),
                  const SizedBox(height: 8),
                  Text(
                    plant.description,
                    style: GoogleFonts.lexend(
                      fontSize: 14,
                      color: SoftModernTheme.textSub,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                if (plant.imageReferences.isNotEmpty) ...[
                  _ReferenceImageSection(imageUrls: plant.imageReferences),
                  const SizedBox(height: 20),
                ],

                // Edibility
                if (plant.edibilityStatus.isNotEmpty) ...[
                  _InfoCard(
                    icon: Icons.restaurant_rounded,
                    iconColor:
                        plant.edibilityStatus.toLowerCase().contains(
                              'edible',
                            ) &&
                            !plant.edibilityStatus.toLowerCase().contains(
                              'not edible',
                            )
                        ? SoftModernTheme.forestGreen
                        : Colors.red,
                    title: "Edibility",
                    content: plant.edibilityStatus,
                  ),
                  const SizedBox(height: 12),
                ],

                // Primary Uses
                if (plant.primaryUses.isNotEmpty) ...[
                  _InfoCard(
                    icon: Icons.spa_rounded,
                    iconColor: SoftModernTheme.forestGreen,
                    title: "Primary Uses",
                    content: plant.primaryUses,
                  ),
                  const SizedBox(height: 12),
                ],

                // Medicinal Benefits (DOH-PITAHC & Dr. Quisumbing Reference)
                if (plant.medicinalBenefits.isNotEmpty) ...[
                  _InfoCard(
                    icon: Icons.local_pharmacy_rounded,
                    iconColor: const Color(0xFF0D9488),
                    title: "Medicinal Benefits & Folk Pharmacology",
                    content: plant.medicinalBenefits,
                  ),
                  const SizedBox(height: 12),
                ],

                // Symptoms
                if (plant.symptoms.isNotEmpty) ...[
                  _InfoCard(
                    icon: Icons.sick_rounded,
                    iconColor: Colors.orange,
                    title: "Symptoms",
                    content: plant.symptoms,
                  ),
                  const SizedBox(height: 12),
                ],

                // First Aid
                if (plant.firstAid.isNotEmpty) ...[
                  _InfoCard(
                    icon: Icons.medical_services_rounded,
                    iconColor: Colors.blue,
                    title: "First Aid",
                    content: plant.firstAid,
                  ),
                  const SizedBox(height: 12),
                ],

                const SizedBox(height: 100),
              ],
            ),
          ),
        ),
      ],
    ),);
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: GoogleFonts.lexend(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: SoftModernTheme.textDark,
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String content;

  const _InfoCard({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.content,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.lexend(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: SoftModernTheme.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: GoogleFonts.lexend(
              fontSize: 13,
              color: SoftModernTheme.textSub,
              height: 1.5,
            ),
          ),
        ],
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
        _SectionHeader(title: "Reference Images"),
        const SizedBox(height: 10),
        SizedBox(
          height: 180,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: imageUrls.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              return _ReferenceImageTile(imageUrl: imageUrls[index]);
            },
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
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: CachedNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.cover,
            placeholder: (context, _) => Container(
              color: SoftModernTheme.surfaceWhite,
              child: const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: SoftModernTheme.forestGreen,
                  ),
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
                    color: Colors.grey,
                    size: 28,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Image unavailable",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.lexend(
                      fontSize: 12,
                      color: SoftModernTheme.textSub,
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
