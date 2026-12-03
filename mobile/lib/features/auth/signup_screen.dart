import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/services/auth_service.dart';
import '../profile/legal_text_screen.dart';
import '../profile/legal_content.dart';
import 'login_screen.dart';
import 'verification_code_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
  String? _errorMessage;
  bool _agreedToTerms = false;
  bool _obscurePassword = true;

  Future<void> _openLegalTextScreen({
    required String title,
    required List<LegalSection> sections,
  }) async {
    final accepted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => LegalTextScreen(
          title: title,
          sections: sections,
          showAcceptance: true,
          acceptanceText:
              'I have read and agree to the Terms of Service & Privacy Policy',
        ),
      ),
    );
    if (accepted == true && mounted) {
      setState(() => _agreedToTerms = true);
    }
  }

  void _handleSignup() async {
    setState(() => _errorMessage = null);
    final email = _emailController.text.trim().toLowerCase();
    try {
      await _authService.signup(
        _nameController.text,
        email,
        _passwordController.text,
      );
      if (mounted) {
        // Navigate to verification screen
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => VerificationCodeScreen(
              email: email,
              password: _passwordController.text,
            ),
          ),
        );
      }
    } on ExistingUnconfirmedAccountException catch (e) {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => VerificationCodeScreen(
              email: e.email,
              password: _passwordController.text,
            ),
          ),
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account already exists but is not verified. We resent the code.'),
            backgroundColor: SoftModernTheme.forestGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _errorMessage = e.toString().replaceAll("Exception: ", ""),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      appBar: AppBar(
        title: const Text("Create Account"),
        backgroundColor: Colors.transparent,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              children: [
              Image.asset(
                'assets/logo.png',
                height: 76,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 24),

              Text(
                "Join PlantToxiFind",
                style: SoftModernTheme.display(fontSize: 28),
              ),
              const SizedBox(height: 8),
              Text(
                "Create an account to save scans and share findings.",
                style: SoftModernTheme.body(fontSize: 14, color: SoftModernTheme.textSub),
              ),
              const SizedBox(height: 30),

              if (_errorMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 20),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SoftModernTheme.dangerRed.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: SoftModernTheme.dangerRed),
                    textAlign: TextAlign.center,
                  ),
                ),

              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: "Full Name",
                  prefixIcon: const Icon(Icons.person_outline),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _emailController,
                decoration: InputDecoration(
                  labelText: "Email",
                  prefixIcon: const Icon(Icons.email_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: "Password",
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                      color: SoftModernTheme.textMuted,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),

              const SizedBox(height: 20),

              // Terms agreement circular toggle
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () =>
                        setState(() => _agreedToTerms = !_agreedToTerms),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10, right: 10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _agreedToTerms
                              ? SoftModernTheme.forestGreen
                              : Colors.transparent,
                          border: Border.all(
                            color: _agreedToTerms
                                ? SoftModernTheme.forestGreen
                                : SoftModernTheme.textSub
                                    .withValues(alpha: 0.4),
                            width: 2,
                          ),
                        ),
                        child: _agreedToTerms
                            ? const Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text.rich(
                        TextSpan(
                          style: GoogleFonts.lexend(
                            fontSize: 13,
                            color: SoftModernTheme.textSub,
                          ),
                          children: [
                            const TextSpan(
                                text: 'I have read and agree to the '),
                            TextSpan(
                              text: 'Terms of Service',
                              style: GoogleFonts.lexend(
                                fontSize: 13,
                                color: SoftModernTheme.forestGreen,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline,
                              ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => _openLegalTextScreen(
                                      title: 'Terms of Service',
                                      sections: getTermsOfService(),
                                    ),
                            ),
                            const TextSpan(text: ' and '),
                            TextSpan(
                              text: 'Privacy Policy',
                              style: GoogleFonts.lexend(
                                fontSize: 13,
                                color: SoftModernTheme.forestGreen,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline,
                              ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => _openLegalTextScreen(
                                      title: 'Privacy Policy',
                                      sections: getPrivacyPolicy(),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              ListenableBuilder(
                listenable: _authService,
                builder: (context, _) {
                  return SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: FilledButton(
                      onPressed: _authService.isLoading
                          ? null
                          : () {
                              if (!_agreedToTerms) {
                                _openLegalTextScreen(
                                  title: 'Terms of Service',
                                  sections: getTermsOfService(),
                                );
                                return;
                              }
                              _handleSignup();
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: SoftModernTheme.forestGreen,
                        alignment: Alignment.center,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size.fromHeight(56),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _authService.isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              "Sign Up",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                height: 1,
                              ),
                            ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 20),
              TextButton(
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
                child: const Text("Already have an account? Log In"),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
}
