import 'package:flutter/material.dart';
import '../../core/theme/soft_modern_theme.dart';
import '../../core/services/auth_service.dart';
import 'signup_screen.dart';
import 'forgot_password_screen.dart';
import 'verification_code_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();
  String? _errorMessage;
  bool _obscurePassword = true;

  void _handleLogin() async {
    setState(() => _errorMessage = null);
    try {
      await _authService.login(_emailController.text.trim(), _passwordController.text);
      if (mounted) Navigator.pop(context);
    } on UserNotConfirmedException catch (e) {
      if (mounted) {
        // Redirect to verification code screen so they can confirm
        Navigator.push(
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
            content: Text('Please verify your email to continue.'),
            backgroundColor: SoftModernTheme.forestGreen,
          ),
        );
      }
    } on BanException catch (e) {
      if (mounted) _showBanDialog(e);
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.toString().replaceAll("Exception: ", ""));
      }
    }
  }

  void _showBanDialog(BanException ban) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: EdgeInsets.zero,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Red header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: SoftModernTheme.dangerBg,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Column(
                children: [
                  const Icon(Icons.block_rounded, color: SoftModernTheme.dangerRed, size: 40),
                  const SizedBox(height: 12),
                  Text(
                    'Account Suspended',
                    style: SoftModernTheme.display(fontSize: 20, color: SoftModernTheme.dangerText),
                  ),
                ],
              ),
            ),
            // Body
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _banInfoRow(Icons.warning_amber_rounded, 'Reason', ban.reason),
                  const SizedBox(height: 12),
                  _banInfoRow(
                    Icons.timer_outlined,
                    'Time Remaining',
                    ban.daysLeft <= 0 ? 'Expired — contact support' : '${ban.daysLeft} day${ban.daysLeft != 1 ? 's' : ''} remaining',
                  ),
                  if (ban.expiresAt.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _banInfoRow(
                      Icons.calendar_today_outlined,
                      'Lifted On',
                      _formatExpiry(ban.expiresAt),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'If you believe this is a mistake, please contact the PlanToxiFind team.',
                    style: SoftModernTheme.body(fontSize: 12, color: SoftModernTheme.textMuted, height: 1.5),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: FilledButton.styleFrom(
                    backgroundColor: SoftModernTheme.dangerRed,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: Text('OK', style: SoftModernTheme.body(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _banInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: SoftModernTheme.textMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: SoftModernTheme.body(fontSize: 10, fontWeight: FontWeight.w700, color: SoftModernTheme.textMuted)),
              const SizedBox(height: 2),
              Text(value, style: SoftModernTheme.body(fontSize: 13, color: SoftModernTheme.textDark)),
            ],
          ),
        ),
      ],
    );
  }

  String _formatExpiry(String isoDate) {
    try {
      final dt = DateTime.parse(isoDate).toLocal();
      return '${dt.month}/${dt.day}/${dt.year}';
    } catch (_) {
      return isoDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SoftModernTheme.creamBackground,
      appBar: AppBar(
        title: Text("Log In", style: SoftModernTheme.body(fontSize: 18, fontWeight: FontWeight.w600, color: SoftModernTheme.textDark)),
        backgroundColor: Colors.transparent,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
              Image.asset(
                'assets/logo.png',
                height: 76,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 24),

              Text(
                "Welcome Back",
                style: SoftModernTheme.display(fontSize: 28),
              ),
              const SizedBox(height: 8),
              Text(
                "Sign in to access your scans and history.",
                style: SoftModernTheme.body(fontSize: 14, color: SoftModernTheme.textSub),
              ),
              const SizedBox(height: 40),

              if (_errorMessage != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 20),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SoftModernTheme.dangerRed.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: SoftModernTheme.body(fontSize: 13, color: SoftModernTheme.dangerRed),
                  ),
                ),

              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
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

              // Forgot password link
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ForgotPasswordScreen(),
                      ),
                    );
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    "Forgot Password?",
                    style: SoftModernTheme.body(
                      fontSize: 13,
                      color: SoftModernTheme.forestGreen,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              ListenableBuilder(
                listenable: _authService,
                builder: (context, _) {
                  return SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _authService.isLoading ? null : _handleLogin,
                      style: FilledButton.styleFrom(
                        backgroundColor: SoftModernTheme.forestGreen,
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
                          : Text(
                              "Log In",
                              style: SoftModernTheme.body(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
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
                    MaterialPageRoute(builder: (_) => const SignupScreen()),
                  );
                },
                child: Text(
                  "Don't have an account? Sign Up",
                  style: SoftModernTheme.body(
                    fontSize: 14,
                    color: SoftModernTheme.forestGreen,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
}
