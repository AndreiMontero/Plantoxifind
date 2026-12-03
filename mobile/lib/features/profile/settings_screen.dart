import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/services/scan_history_service.dart';
import '../../core/services/auth_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Clear Scan History',
          style: GoogleFonts.bitter(
            fontWeight: FontWeight.w700,
            color: SoftModernTheme.textDark,
          ),
        ),
        content: Text(
          'All saved scans will be permanently deleted from this device.',
          style: GoogleFonts.lexend(
            fontSize: 14,
            color: SoftModernTheme.textSub,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(color: SoftModernTheme.textSub),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Clear',
              style: GoogleFonts.lexend(
                color: SoftModernTheme.dangerText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ScanHistoryService.clearHistory();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Scan history cleared.',
              style: GoogleFonts.lexend(color: Colors.white),
            ),
            backgroundColor: SoftModernTheme.forestGreen,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Sign Out',
          style: GoogleFonts.bitter(
            fontWeight: FontWeight.w700,
            color: SoftModernTheme.textDark,
          ),
        ),
        content: Text(
          'Are you sure you want to sign out?',
          style: GoogleFonts.lexend(
            fontSize: 14,
            color: SoftModernTheme.textSub,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(color: SoftModernTheme.textSub),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Sign Out',
              style: GoogleFonts.lexend(
                color: SoftModernTheme.dangerText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      AuthService().logout();
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      appBar: AppBar(
        backgroundColor: SoftModernTheme.creamBackground,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          color: SoftModernTheme.textDark,
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Settings',
          style: GoogleFonts.bitter(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: SoftModernTheme.textDark,
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _buildSection('Data', [
                _buildActionTile(
                  Icons.history_rounded,
                  'Clear Scan History',
                  'Delete all saved scans on this device',
                  onTap: _clearHistory,
                  danger: false,
                ),
              ]),
              const SizedBox(height: 16),
              _buildSection('Account', [
                _buildActionTile(
                  Icons.logout_rounded,
                  'Sign Out',
                  'Sign out of your PlantToxiFind account',
                  onTap: _signOut,
                  danger: true,
                ),
              ]),
              const SizedBox(height: 32),
              Center(
                child: Text(
                  'PlantToxiFind v1.0.0',
                  style: GoogleFonts.lexend(
                    fontSize: 12,
                    color: SoftModernTheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> tiles) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: GoogleFonts.lexend(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: SoftModernTheme.textMuted,
              letterSpacing: 1.1,
            ),
          ),
        ),
        Container(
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
          child: Column(
            children: [
              for (int i = 0; i < tiles.length; i++) ...[
                tiles[i],
                if (i < tiles.length - 1)
                  Divider(
                    height: 1,
                    color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
                    indent: 56,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionTile(
    IconData icon,
    String title,
    String subtitle, {
    required VoidCallback onTap,
    required bool danger,
  }) {
    final color = danger ? SoftModernTheme.dangerText : SoftModernTheme.textDark;
    final bgColor = danger
        ? SoftModernTheme.dangerBg
        : SoftModernTheme.sageGreen.withValues(alpha: 0.4);
    final iconColor = danger ? SoftModernTheme.dangerRed : SoftModernTheme.forestGreen;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: iconColor),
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
                      color: color,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.lexend(
                      fontSize: 12,
                      color: SoftModernTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: SoftModernTheme.textMuted,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
