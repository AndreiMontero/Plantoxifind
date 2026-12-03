import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/services/ai_service.dart';
import 'plant_detail_screen.dart';
import '../../core/theme/soft_modern_theme.dart';

class PlantEncyclopediaScreen extends StatefulWidget {
  final String? initialQuery;
  const PlantEncyclopediaScreen({super.key, this.initialQuery});

  @override
  State<PlantEncyclopediaScreen> createState() => _PlantEncyclopediaScreenState();
}

class _PlantEncyclopediaScreenState extends State<PlantEncyclopediaScreen> {
  final _aiService = AiService();
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  List<Plant> _results = [];
  bool _isLoading = false;
  bool _hasSearched = false;
  String? _selectedFilter;

  // SoftModernTheme.forestGreen 2192 SoftModernTheme.forestGreen;
  // SoftModernTheme.creamBackground 2192 SoftModernTheme.creamBackground;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _searchController.text = widget.initialQuery!;
      _search(widget.initialQuery!);
    } else {
      _loadAll();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadAll({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    if (forceRefresh) {
      await _aiService.clearPlantCache();
    }
    // Empty query = browse all plants (sorted alphabetically by backend)
    final results = await _aiService.browsePlants(forceRefresh: forceRefresh);
    if (mounted) {
      setState(() {
        _results = results;
        _isLoading = false;
        _hasSearched = true;
      });
    }
  }

  Future<void> _onRefresh() async {
    if (_searchController.text.trim().length >= 2) {
      await _search(_searchController.text.trim());
    } else {
      await _loadAll(forceRefresh: true);
    }
  }

  Future<void> _search(String query) async {
    if (query.length < 2) {
      if (query.isEmpty) _loadAll();
      return;
    }
    setState(() {
      _isLoading = true;
      _hasSearched = true;
    });
    final results = await _aiService.searchPlants(query);
    if (mounted) {
      setState(() {
        _results = results;
        _isLoading = false;
      });
    }
  }

  List<Plant> get _filteredResults {
    if (_selectedFilter == null) return _results;
    return _results.where((p) {
      final level = p.dangerLevel.toLowerCase();
      switch (_selectedFilter) {
        case 'safe':
          return level == 'safe' || level == 'unknown';
        case 'caution':
          return level == 'caution';
        case 'toxic':
          return level == 'toxic';
        default:
          return true;
      }
    }).toList();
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

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredResults;

    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      appBar: AppBar(
        backgroundColor: SoftModernTheme.creamBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: SoftModernTheme.textDark),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Plant Encyclopedia",
          style: GoogleFonts.lexend(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: SoftModernTheme.textDark,
          ),
        ),
        centerTitle: false,
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: TextField(
              controller: _searchController,
              focusNode: _focusNode,
              onChanged: (q) => _search(q),
              style: GoogleFonts.lexend(fontSize: 15),
              decoration: InputDecoration(
                hintText: "Search by plant name...",
                hintStyle: GoogleFonts.lexend(
                  color: Colors.grey.shade400,
                  fontSize: 15,
                ),
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () {
                          _searchController.clear();
                          _loadAll();
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: SoftModernTheme.forestGreen, width: 1.5),
                ),
              ),
            ),
          ),

          // Filter chips
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(
              children: [
                _FilterChip(
                  label: "All",
                  isSelected: _selectedFilter == null,
                  onTap: () => setState(() => _selectedFilter = null),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: "Safe",
                  color: SoftModernTheme.forestGreen,
                  isSelected: _selectedFilter == 'safe',
                  onTap: () => setState(() => _selectedFilter = _selectedFilter == 'safe' ? null : 'safe'),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: "Caution",
                  color: Colors.orange,
                  isSelected: _selectedFilter == 'caution',
                  onTap: () => setState(() => _selectedFilter = _selectedFilter == 'caution' ? null : 'caution'),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: "Toxic",
                  color: Colors.red,
                  isSelected: _selectedFilter == 'toxic',
                  onTap: () => setState(() => _selectedFilter = _selectedFilter == 'toxic' ? null : 'toxic'),
                ),
              ],
            ),
          ),

          // Results count
          if (_hasSearched && !_isLoading)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "${filtered.length} plant${filtered.length == 1 ? '' : 's'} found",
                  style: GoogleFonts.lexend(
                    fontSize: 12,
                    color: Colors.grey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),

          // Results list
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: SoftModernTheme.forestGreen))
                : RefreshIndicator(
                    color: SoftModernTheme.forestGreen,
                    onRefresh: _onRefresh,
                    child: filtered.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.eco_outlined, size: 56, color: Colors.grey.shade300),
                                    const SizedBox(height: 12),
                                    Text(
                                      _hasSearched ? "No plants found" : "Search for a plant",
                                      style: GoogleFonts.lexend(
                                        fontSize: 16,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                          final plant = filtered[index];
                          final color = _toxicityColor(plant.dangerLevel);
                          final icon = _toxicityIcon(plant.dangerLevel);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => PlantDetailScreen(
                                        scientificName: plant.scientificName,
                                      ),
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      // Toxicity icon
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Icon(icon, color: color, size: 22),
                                      ),
                                      const SizedBox(width: 14),
                                      // Plant info
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              plant.commonName.isNotEmpty
                                                  ? plant.commonName
                                                  : plant.scientificName,
                                              style: GoogleFonts.lexend(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: SoftModernTheme.textDark,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              plant.scientificName,
                                              style: GoogleFonts.lexend(
                                                fontSize: 12,
                                                fontStyle: FontStyle.italic,
                                                color: Colors.grey,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      // Toxicity badge
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: color.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          plant.dangerLevel.isEmpty
                                              ? 'Unknown'
                                              : plant.dangerLevel[0].toUpperCase() +
                                                  plant.dangerLevel.substring(1),
                                          style: GoogleFonts.lexend(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: color,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: Colors.grey,
                                        size: 20,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final Color? color;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final chipColor = color ?? SoftModernTheme.forestGreen;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? chipColor.withValues(alpha: 0.15) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? chipColor : Colors.grey.shade200,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.lexend(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? chipColor : Colors.grey,
          ),
        ),
      ),
    );
  }
}
