import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';

// Shows the Google account details of the logged-in user.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.user!;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: CircleAvatar(
              radius: 56,
              backgroundColor: kPrimary,
              backgroundImage: user.photoURL != null
                  ? NetworkImage(user.photoURL!)
                  : null,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            user.displayName ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          ListTile(
            leading: const Icon(Icons.email_outlined),
            title: const Text('Email'),
            subtitle: Text(user.email ?? ''),
          ),
          const ListTile(
            leading: Icon(Icons.verified_user_outlined),
            title: Text('Signed in with'),
            subtitle: Text('Google'),
          ),
        ],
      ),
    );
  }
}
