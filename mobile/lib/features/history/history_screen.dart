import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/services/scan_history_service.dart';
import '../../core/utils/confidence.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<ScanRecord> _records = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final records = await ScanHistoryService.getHistory();
    if (mounted) {
      setState(() {
        _records = records.toList();
        _loading = false;
      });
    }
  }

  Color _dangerColor(String? level) {
    switch (level?.toLowerCase()) {
      case 'toxic':
        return SoftModernTheme.dangerRed;
      case 'caution':
        return SoftModernTheme.cautionText;
      case 'safe':
        return SoftModernTheme.forestGreen;
      default:
        return SoftModernTheme.textMuted;
    }
  }

  Color _dangerBg(String? level) {
    switch (level?.toLowerCase()) {
      case 'toxic':
        return SoftModernTheme.dangerBg;
      case 'caution':
        return SoftModernTheme.cautionBg;
      case 'safe':
        return SoftModernTheme.sageGreen.withValues(alpha: 0.3);
      default:
        return SoftModernTheme.sageGreen.withValues(alpha: 0.15);
    }
  }

  IconData _dangerIcon(String? level) {
    switch (level?.toLowerCase()) {
      case 'toxic':
        return Icons.warning_rounded;
      case 'caution':
        return Icons.info_rounded;
      case 'safe':
        return Icons.check_circle_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  String _formatDate(String timestamp) {
    try {
      final dt = DateTime.parse(timestamp).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inDays == 0) {
        final h = dt.hour.toString().padLeft(2, '0');
        final m = dt.minute.toString().padLeft(2, '0');
        return 'Today $h:$m';
      } else if (diff.inDays == 1) {
        return 'Yesterday';
      } else if (diff.inDays < 7) {
        return '${diff.inDays} days ago';
      } else {
        return '${dt.month}/${dt.day}/${dt.year}';
      }
    } catch (_) {
      return timestamp;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      appBar: AppBar(
        backgroundColor: SoftModernTheme.creamBackground,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          'Scan History',
          style: GoogleFonts.bitter(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: SoftModernTheme.textDark,
          ),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                color: SoftModernTheme.forestGreen,
              ),
            )
          : _records.isEmpty
          ? _buildEmpty()
          : _buildList(),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.history_rounded,
              size: 40,
              color: SoftModernTheme.forestGreen,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'No scans yet',
            style: GoogleFonts.bitter(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: SoftModernTheme.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your scan results will appear here\nafter you identify a plant.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lexend(
              fontSize: 14,
              color: SoftModernTheme.textSub,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
      itemCount: _records.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _buildCard(_records[index]),
    );
  }

  Widget _buildCard(ScanRecord record) {
    final dangerLevel = record.dangerLevel;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: _dangerBg(dangerLevel),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                _dangerIcon(dangerLevel),
                size: 24,
                color: _dangerColor(dangerLevel),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.displayName,
                    style: GoogleFonts.bitter(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: SoftModernTheme.textDark,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      _buildPill(
                        dangerLevel ?? 'Unknown',
                        _dangerColor(dangerLevel),
                        _dangerBg(dangerLevel),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${formatConfidencePercent(record.confidence, fractionDigits: 0)} match',
                        style: GoogleFonts.lexend(
                          fontSize: 12,
                          color: SoftModernTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              _formatDate(record.timestamp),
              style: GoogleFonts.lexend(
                fontSize: 11,
                color: SoftModernTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPill(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.lexend(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }
}
