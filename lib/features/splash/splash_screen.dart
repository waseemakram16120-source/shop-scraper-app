import 'package:flutter/material.dart';
import '../../core/constants/app_strings.dart';
import '../../core/routes/app_routes.dart';

/// Splash: brand + a short honest note, then straight to the app.
/// No fake loading progress — navigation happens after one frame.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) {
          Navigator.pushReplacementNamed(context, AppRoutes.mainShell);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.storefront, size: 64, color: Color(0xFF00A878)),
            const SizedBox(height: 16),
            Text(AppStrings.appName,
                style:
                    const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(AppStrings.appTagline,
                style: TextStyle(color: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.color
                    ?.withOpacity(0.7))),
            const SizedBox(height: 24),
            const CircularProgressIndicator(color: Color(0xFF00A878)),
          ],
        ),
      ),
    );
  }
}
