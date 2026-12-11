import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import 'login_screen.dart';

// The three intro pages: (icon, title, text).
const _pages = [
  (
    Icons.headset_mic_rounded,
    'Create Happy Conversations',
    'Talk to anyone on CZ Connect with crystal clear voice calls.',
  ),
  (
    Icons.videocam_rounded,
    'Switch to Video Anytime',
    'Turn your camera on or off during the call. Voice and video in one place.',
  ),
  (
    Icons.notifications_active_rounded,
    'Never Miss a Call',
    'Get a notification for every call. Tap it to accept or reject.',
  ),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  // Remember that onboarding was seen, so it shows only once.
  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarded', true);
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle
          .dark, // dark status bar icons on this white screen
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: TextButton(
                    onPressed: _finish,
                    child: const Text('Skip'),
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _controller,
                    onPageChanged: (i) => setState(() => _page = i),
                    children: [
                      for (final (icon, title, text) in _pages)
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                              radius: 80,
                              backgroundColor: kPrimary.withValues(alpha: 0.1),
                              child: Icon(icon, size: 80, color: kPrimary),
                            ),
                            const SizedBox(height: 40),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: kText,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              text,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                // Page dots: the current one is long and blue.
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _pages.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.all(4),
                        width: i == _page ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _page ? kPrimary : Colors.black12,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: last
                      ? _finish
                      : () => _controller.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.ease,
                        ),
                  child: Text(last ? 'Get Started' : 'Next'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
