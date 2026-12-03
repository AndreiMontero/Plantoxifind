import 'package:flutter/material.dart';
import 'core/theme/soft_modern_theme.dart';
import 'core/widgets/responsive_app_shell.dart';
import 'features/home/home_screen.dart';
import 'core/services/auth_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AuthService().tryAutoLogin();
  runApp(const PlanToxiFindApp());
}

class PlanToxiFindApp extends StatelessWidget {
  const PlanToxiFindApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PlanToxiFind',
      theme: SoftModernTheme.themeData.copyWith(
        scrollbarTheme: const ScrollbarThemeData(
          thumbVisibility: WidgetStatePropertyAll(false),
          trackVisibility: WidgetStatePropertyAll(false),
          thickness: WidgetStatePropertyAll(0),
        ),
      ),
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        scrollbars: false,
      ),
      home: const HomeScreen(),
      debugShowCheckedModeBanner: false,
      builder: (context, child) =>
          ResponsiveAppShell(child: child ?? const SizedBox.shrink()),
    );
  }
}
