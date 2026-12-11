import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _goNext();
  }

  // Waits 2 seconds, then: first launch -> onboarding, logged out -> login, logged in -> home.
  Future<void> _goNext() async {
    await Future.delayed(const Duration(seconds: 2));
    final prefs = await SharedPreferences.getInstance();
    final Widget next = !(prefs.getBool('onboarded') ?? false)
        ? const OnboardingScreen()
        : AuthService.user == null
        ? const LoginScreen()
        : const HomeScreen();
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => next),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: navyGradient),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppLogo(size: 34, color: Colors.white),
              SizedBox(height: 12),
              Text(
                'Voice & Video calls, all in one place',
                style: TextStyle(color: Colors.white70),
              ),
              SizedBox(height: 32),
              CircularProgressIndicator(color: kPrimary),
            ],
          ),
        ),
      ),
    );
  }
}
