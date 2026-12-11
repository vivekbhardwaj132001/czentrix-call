import 'package:flutter/material.dart';

import '../services/call_service.dart';
import '../theme.dart';

// Shown when someone calls: caller name + Accept / Reject.
class IncomingCallScreen extends StatelessWidget {
  const IncomingCallScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final call = CallService.instance;
    return PopScope(
      canPop: false, // the user must accept or reject
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: navyGradient),
          child: SafeArea(
            child: Column(
              children: [
                const Spacer(),
                const CircleAvatar(
                  radius: 56,
                  backgroundColor: kPrimary,
                  child: Icon(Icons.person, size: 56, color: Colors.white),
                ),
                const SizedBox(height: 24),
                Text(
                  call.peerName ?? '',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Incoming ${call.videoOn ? 'video' : 'voice'} call...',
                  style: const TextStyle(color: Colors.white70),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(bottom: 56),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _RoundButton(
                        icon: Icons.call_end,
                        color: Colors.red,
                        label: 'Reject',
                        onTap: call.reject,
                      ),
                      _RoundButton(
                        icon: call.videoOn ? Icons.videocam : Icons.call,
                        color: Colors.green,
                        label: 'Accept',
                        onTap: call.accept,
                      ),
                    ],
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

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FloatingActionButton.large(
          heroTag: label,
          backgroundColor: color,
          onPressed: onTap,
          child: Icon(icon, color: Colors.white),
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(color: Colors.white)),
      ],
    );
  }
}
