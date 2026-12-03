import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/soft_modern_theme.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  static const String _contactEmail = 'planttoxifind@gmail.com';

  static const List<_FaqItem> _faqs = [
    _FaqItem(
      question: 'How do I scan a plant?',
      answer:
          'Open the Camera tab and point your phone at the plant. Tap the capture button to lock in the image — the app will analyze it and show toxicity information within seconds.',
    ),
    _FaqItem(
      question: 'Why is my scan result wrong?',
      answer:
          'The AI model is trained on plants found in Metro Manila (NCR). Results are most accurate with good lighting, a clear close-up of leaves or flowers, and minimal background clutter.',
    ),
    _FaqItem(
      question: 'What plants are in the database?',
      answer:
          'PlantToxiFind covers toxic and non-toxic plants commonly found in the National Capital Region (NCR) of the Philippines. The dataset is continuously growing through expert-verified community submissions.',
    ),
    _FaqItem(
      question: 'What do the danger levels mean?',
      answer:
          'Toxic — known to cause harm if ingested or contacted. Caution — mild or conditional risk. Safe — no significant toxicity reported. Uncertain — insufficient data available.',
    ),
    _FaqItem(
      question: 'Can I use the app offline?',
      answer:
          'Yes. The live camera preview and basic scan results always work offline using the on-device AI model. Full plant details and community features require an internet connection.',
    ),
    _FaqItem(
      question: 'How do I become a verified expert?',
      answer:
          'Go to Profile → Apply for Expert and fill out the form. Our admin team reviews applications manually. Experts can verify plant submissions and their comments are marked with a badge.',
    ),
    _FaqItem(
      question: 'How do I submit a plant?',
      answer:
          'After scanning, tap "Submit to Community" on the result screen. Add notes and your location, then submit. Your submission enters a review queue and will be verified by an expert.',
    ),
  ];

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
          'Help & Support',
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
              _buildHowToUse(),
              const SizedBox(height: 24),
              _buildFaqSection(),
              const SizedBox(height: 24),
              _buildContactSection(context),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHowToUse() {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCardHeader(Icons.info_outline_rounded, 'How to Use'),
          const SizedBox(height: 16),
          _buildStep('1', 'Point & Capture',
              'Open the Camera tab, aim at a plant, and tap the capture button.'),
          const SizedBox(height: 12),
          _buildStep('2', 'Review Results',
              'The app shows the plant name, danger level, and toxicity details.'),
          const SizedBox(height: 12),
          _buildStep('3', 'Submit & Contribute',
              'Submit your scan to help grow the NCR plant database for others.'),
        ],
      ),
    );
  }

  Widget _buildStep(String number, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: SoftModernTheme.forestGreen,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(
              number,
              style: GoogleFonts.lexend(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.lexend(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: SoftModernTheme.textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: GoogleFonts.lexend(
                  fontSize: 13,
                  color: SoftModernTheme.textSub,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFaqSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'FREQUENTLY ASKED QUESTIONS',
            style: GoogleFonts.lexend(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: SoftModernTheme.textMuted,
              letterSpacing: 1.1,
            ),
          ),
        ),
        _buildCard(
          child: Column(
            children: [
              for (int i = 0; i < _faqs.length; i++) ...[
                _FaqTile(item: _faqs[i]),
                if (i < _faqs.length - 1)
                  Divider(
                    height: 1,
                    color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildContactSection(BuildContext context) {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCardHeader(Icons.mail_outline_rounded, 'Contact Us'),
          const SizedBox(height: 4),
          Text(
            'Have a question or found an issue? Reach us at:',
            style: GoogleFonts.lexend(
              fontSize: 13,
              color: SoftModernTheme.textSub,
            ),
          ),
          const SizedBox(height: 16),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _launchEmail(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: SoftModernTheme.sageGreen.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: SoftModernTheme.sageGreen.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.mail_rounded,
                    size: 18,
                    color: SoftModernTheme.forestGreen,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _contactEmail,
                    style: GoogleFonts.lexend(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: SoftModernTheme.forestGreen,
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

  void _launchEmail(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Send your message to $_contactEmail',
          style: GoogleFonts.lexend(color: Colors.white),
        ),
        backgroundColor: SoftModernTheme.forestGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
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
      child: child,
    );
  }

  Widget _buildCardHeader(IconData icon, String title) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: SoftModernTheme.sageGreen.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: SoftModernTheme.forestGreen),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: GoogleFonts.bitter(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: SoftModernTheme.textDark,
          ),
        ),
      ],
    );
  }
}

class _FaqItem {
  final String question;
  final String answer;
  const _FaqItem({required this.question, required this.answer});
}

class _FaqTile extends StatefulWidget {
  final _FaqItem item;
  const _FaqTile({required this.item});

  @override
  State<_FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<_FaqTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => setState(() => _expanded = !_expanded),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.item.question,
                    style: GoogleFonts.lexend(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: SoftModernTheme.textDark,
                    ),
                  ),
                ),
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: SoftModernTheme.textMuted,
                  size: 20,
                ),
              ],
            ),
            if (_expanded) ...[
              const SizedBox(height: 8),
              Text(
                widget.item.answer,
                style: GoogleFonts.lexend(
                  fontSize: 13,
                  color: SoftModernTheme.textSub,
                  height: 1.5,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
