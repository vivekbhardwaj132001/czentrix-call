import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/call_service.dart';
import '../theme.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

// Home has three tabs: Contacts, Profile, Settings.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    CallService.instance
        .connect(); // go online so we can make and receive calls
    AuthService.saveProfile(); // refresh my public card (name + photo only)
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: const [ContactsTab(), ProfileScreen(), SettingsScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.people_alt_outlined),
            label: 'Contacts',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

class ContactsTab extends StatelessWidget {
  const ContactsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final me = AuthService.user!;
    final firstName = (me.displayName ?? 'there').split(' ').first;
    return Column(
      children: [
        GradientHeader(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const AppLogo(size: 18, color: Colors.white),
                  const Spacer(),
                  Avatar(photo: me.photoURL, name: me.displayName, radius: 20),
                ],
              ),
              const SizedBox(height: 24),
              Text(
                'Hi, $firstName 👋',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Who do you want to talk to today?',
                style: TextStyle(color: Colors.white70, fontSize: 15),
              ),
              const SizedBox(height: 16),
              // Live status pill: green = ready, orange = connecting, red = no internet.
              ListenableBuilder(
                listenable: CallService.instance,
                builder: (context, _) => _StatusPill(CallService.instance),
              ),
            ],
          ),
        ),
        // Live list of every user except me, from Firestore (only name and photo are stored).
        Expanded(
          child: StreamBuilder(
            stream: FirebaseFirestore.instance.collection('users').snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final users = snap.data!.docs
                  .where((d) => d.id != me.uid)
                  .toList();
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                children: [
                  _Intro(count: users.length),
                  const SizedBox(height: 16),
                  if (users.isEmpty) const _Empty(),
                  for (final u in users) _UserCard(id: u.id, data: u.data()),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

// "People on CZ Connect" box above the list.
class _Intro extends StatelessWidget {
  const _Intro({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kPrimary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.groups_rounded, color: kPrimary, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'People on CZ Connect ($count)',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'You can connect with these people who are already using the app. '
                  'Tap 📞 for a voice call or 🎥 for a video call.',
                  style: TextStyle(color: Colors.black54, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Icon(Icons.person_search_rounded, size: 64, color: Colors.black26),
          SizedBox(height: 12),
          Text(
            'No one else is here yet',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          SizedBox(height: 4),
          Text(
            'Sign in with Google on another phone\nand that person will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

// One person: photo, name, and the two call buttons. No email is shown.
class _UserCard extends StatelessWidget {
  const _UserCard({required this.id, required this.data});
  final String id;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final String name = data['name'] ?? 'User';
    final call = CallService.instance;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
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
      child: Row(
        children: [
          Avatar(photo: data['photo'], name: name, radius: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'CZ Connect member',
                  style: TextStyle(color: Colors.black45, fontSize: 13),
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            icon: const Icon(Icons.call_rounded),
            tooltip: 'Voice call',
            onPressed: () => call.startCall(id, name, false),
          ),
          const SizedBox(width: 4),
          IconButton.filled(
            icon: const Icon(Icons.videocam_rounded),
            tooltip: 'Video call',
            onPressed: () => call.startCall(id, name, true),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill(this.call);
  final CallService call;

  @override
  Widget build(BuildContext context) {
    final (color, text) = !call.hasInternet
        ? (Colors.redAccent, 'No internet')
        : call.connected
        ? (kGreen, 'Ready for calls')
        : (Colors.orangeAccent, 'Connecting...');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.circle, color: color, size: 10),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 13)),
        ],
      ),
    );
  }
}
