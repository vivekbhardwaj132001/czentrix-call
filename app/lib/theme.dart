import 'package:flutter/material.dart';

// Colours taken from the C-Zentrix website (buttons and dark header).
const kPrimary = Color(0xFF526CFE); // "Request For Demo" blue
const kNavy = Color(0xFF0A0F29); // dark header background
const kNavyLight = Color(0xFF0E1335);
const kText = Color(0xFF212529);
const kBg = Color(0xFFF5F7FF); // soft blue-white page background
const kGreen = Color(0xFF22C55E);

final appTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: kPrimary, primary: kPrimary),
  scaffoldBackgroundColor: kBg,
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: Colors.white,
    indicatorColor: kPrimary.withValues(alpha: 0.15),
  ),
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

// ---------- Small building blocks shared by Home, Profile and Settings ----------

// Round photo; if there is no photo, the first letter of the name on a blue circle.
class Avatar extends StatelessWidget {
  const Avatar({super.key, this.photo, this.name, this.radius = 24});
  final String? photo;
  final String? name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final letter = (name?.isNotEmpty ?? false) ? name![0].toUpperCase() : '?';
    return CircleAvatar(
      radius: radius,
      backgroundColor: kPrimary,
      backgroundImage: photo != null ? NetworkImage(photo!) : null,
      child: photo == null
          ? Text(
              letter,
              style: TextStyle(
                color: Colors.white,
                fontSize: radius * 0.8,
                fontWeight: FontWeight.bold,
              ),
            )
          : null,
    );
  }
}

// Navy header with rounded bottom corners, used at the top of every tab.
class GradientHeader extends StatelessWidget {
  const GradientHeader({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: navyGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: SafeArea(bottom: false, child: child),
    );
  }
}

// White rounded card with a soft shadow and an optional small grey title.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.children});
  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
            child: Text(
              title!.toUpperCase(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.black45,
                letterSpacing: 1,
              ),
            ),
          ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: kPrimary.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}

// One row inside a SectionCard: coloured icon box, title, subtitle, optional right side.
class IconRow extends StatelessWidget {
  const IconRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.color = kPrimary,
    this.trailing,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 22),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: subtitle != null ? Text(subtitle!) : null,
      trailing: trailing,
    );
  }
}
