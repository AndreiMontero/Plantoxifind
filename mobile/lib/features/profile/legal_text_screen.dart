import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/soft_modern_theme.dart';

class LegalSection {
  final String heading;
  final String body;

  const LegalSection({required this.heading, required this.body});
}

class LegalTextScreen extends StatefulWidget {
  final String title;
  final List<LegalSection> sections;
  final bool showAcceptance;
  final String? acceptanceText;

  const LegalTextScreen({
    super.key,
    required this.title,
    required this.sections,
    this.showAcceptance = false,
    this.acceptanceText,
  });

  @override
  State<LegalTextScreen> createState() => _LegalTextScreenState();
}

class _LegalTextScreenState extends State<LegalTextScreen> {
  bool _isAgreed = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      appBar: AppBar(
        backgroundColor: SoftModernTheme.creamBackground,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: SoftModernTheme.textDark, size: 20),
          onPressed: () => Navigator.pop(context, false),
        ),
        title: Text(
          widget.title,
          style: GoogleFonts.lexend(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: SoftModernTheme.textDark,
          ),
        ),
        centerTitle: true,
      ),
      body: ListView.builder(
        padding: EdgeInsets.fromLTRB(
          24,
          8,
          24,
          widget.showAcceptance ? 24 : 48,
        ),
        itemCount: widget.sections.length,
        itemBuilder: (context, index) {
          final section = widget.sections[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (section.heading.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      section.heading,
                      style: GoogleFonts.lexend(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: SoftModernTheme.forestGreen,
                      ),
                    ),
                  ),
                Text(
                  section.body,
                  style: GoogleFonts.lexend(
                    fontSize: 14,
                    color: SoftModernTheme.textSub,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: widget.showAcceptance
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      offset: const Offset(0, -4),
                      blurRadius: 16,
                    ),
                  ],
                  border: Border(
                    top: BorderSide(
                      color: SoftModernTheme.forestGreen.withValues(alpha: 0.12),
                      width: 1,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Circular checkbox agreement selector
                    InkWell(
                      onTap: () {
                        setState(() {
                          _isAgreed = !_isAgreed;
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 4,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _isAgreed
                                    ? SoftModernTheme.forestGreen
                                    : Colors.transparent,
                                border: Border.all(
                                  color: _isAgreed
                                      ? SoftModernTheme.forestGreen
                                      : SoftModernTheme.textSub
                                          .withValues(alpha: 0.4),
                                  width: 2,
                                ),
                              ),
                              child: _isAgreed
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                widget.acceptanceText ??
                                    'I have read and agree to the ${widget.title}',
                                style: GoogleFonts.lexend(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: _isAgreed
                                      ? SoftModernTheme.textDark
                                      : SoftModernTheme.textSub,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _isAgreed
                            ? () {
                                Navigator.pop(context, true);
                              }
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: SoftModernTheme.forestGreen,
                          disabledBackgroundColor: Colors.grey.shade300,
                          disabledForegroundColor: Colors.grey.shade500,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          'Accept and Continue',
                          style: GoogleFonts.lexend(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color:
                                _isAgreed ? Colors.white : Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : null,
    );
  }
}
