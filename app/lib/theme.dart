import 'package:flutter/material.dart';

// Colours taken from the C-Zentrix website (buttons and dark header).
const kPrimary = Color(0xFF526CFE); // "Request For Demo" blue
const kNavy = Color(0xFF0A0F29); // dark header background
const kNavyLight = Color(0xFF0E1335);
const kText = Color(0xFF212529);

final appTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: kPrimary, primary: kPrimary),
  scaffoldBackgroundColor: Colors.white,
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.white,
    foregroundColor: kText,
    elevation: 0,
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ), // same 8px radius as the website
    ),
  ),
);

// Navy gradient used on the website header, reused for app headers.
const navyGradient = LinearGradient(
  colors: [kNavy, kNavyLight],
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
);

// "CZ CONNECT" wordmark with the dot grid, like the C-Zentrix logo.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 32, this.color = kText});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'CZ CONNECT',
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w800,
            color: color,
            letterSpacing: 1,
          ),
        ),
        Icon(Icons.apps, color: kPrimary, size: size * 0.6), // the blue dots
      ],
    );
  }
}
