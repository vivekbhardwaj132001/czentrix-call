import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';

// My own Google account details. Only I see my email here; other users never do.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final user = AuthService.user!;
    final joined = user.metadata.creationTime;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        GradientHeader(
          child: Column(
            children: [
              const Text(
                'My Profile',
                style: TextStyle(color: Colors.white70, fontSize: 15),
              ),
              const SizedBox(height: 20),
              // Photo with a white ring around it.
              Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Avatar(
                  photo: user.photoURL,
                  name: user.displayName,
                  radius: 52,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                user.displayName ?? '',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                user.email ?? '',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 14),
              Chip(
                avatar: const Icon(
                  Icons.verified_rounded,
                  color: kGreen,
                  size: 18,
                ),
                label: const Text('Signed in with Google'),
                backgroundColor: Colors.white,
                side: BorderSide.none,
                shape: const StadiumBorder(),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              SectionCard(
                title: 'Account',
                children: [
                  IconRow(
                    icon: Icons.person_rounded,
                    title: 'Name',
                    subtitle: user.displayName ?? '-',
                  ),
                  IconRow(
                    icon: Icons.email_rounded,
                    title: 'Email',
                    subtitle: user.email ?? '-',
                    color: Colors.orange,
                  ),
                  if (joined != null)
                    IconRow(
                      icon: Icons.calendar_month_rounded,
                      title: 'Member since',
                      subtitle:
                          '${joined.day} ${_months[joined.month - 1]} ${joined.year}',
                      color: Colors.teal,
                    ),
                ],
              ),
              const SectionCard(
                title: 'Visible to others',
                children: [
                  IconRow(
                    icon: Icons.visibility_rounded,
                    title: 'Name and photo only',
                    subtitle:
                        'Your email is private and never shown to other users',
                    color: kGreen,
                  ),
                ],
              ),
              const SectionCard(
                title: 'What you can do',
                children: [
                  IconRow(
                    icon: Icons.call_rounded,
                    title: 'Voice calls',
                    subtitle: 'Crystal clear audio calls',
                  ),
                  IconRow(
                    icon: Icons.videocam_rounded,
                    title: 'Video calls',
                    subtitle: 'Turn camera on or off anytime',
                    color: Colors.purple,
                  ),
                  IconRow(
                    icon: Icons.notifications_active_rounded,
                    title: 'Call alerts',
                    subtitle: 'Get notified when someone calls',
                    color: Colors.orange,
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ],
    );
  }
}
