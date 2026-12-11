import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../services/call_service.dart';
import '../theme.dart';

// The live call: other person's video (or avatar), my small preview, and the control buttons.
class CallScreen extends StatelessWidget {
  const CallScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final call = CallService.instance;
    return PopScope(
      canPop: false, // leave only with the red button
      child: Scaffold(
        backgroundColor: kNavy,
        body: ListenableBuilder(
          listenable:
              call, // rebuild whenever CallService calls notifyListeners()
          builder: (context, _) => Stack(
            children: [
              // Other person: video if their camera is on, otherwise name + status.
              if (call.peerVideoOn && call.state == CallState.connected)
                Positioned.fill(
                  child: RTCVideoView(
                    call.remoteRenderer,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                )
              else
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircleAvatar(
                        radius: 56,
                        backgroundColor: kPrimary,
                        child: Icon(
                          Icons.person,
                          size: 56,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        call.peerName ?? '',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        call.state == CallState.calling
                            ? 'Calling...'
                            : 'Connected',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      // In a video call the other person turned the camera off or minimized the app.
                      if (call.state == CallState.connected &&
                          !call.peerVideoOn)
                        const _Label(Icons.videocam_off, 'Camera is off'),
                    ],
                  ),
                ),
              // Status labels at the top: weak/no internet and "muted".
              Positioned(
                top: 56,
                left: 16,
                child: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!call.hasInternet)
                        const _Label(Icons.wifi_off, 'No internet'),
                      if (call.reconnecting)
                        const _Label(
                          Icons.sync,
                          'Weak network, reconnecting...',
                        ),
                      if (!call.peerMicOn)
                        _Label(
                          Icons.mic_off,
                          '${call.peerName ?? ''} is muted',
                        ),
                    ],
                  ),
                ),
              ),
              // My own camera preview, small in the corner.
              if (call.videoOn)
                Positioned(
                  top: 60,
                  right: 16,
                  width: 110,
                  height: 160,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: RTCVideoView(
                      call.localRenderer,
                      mirror: true,
                      objectFit:
                          RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    ),
                  ),
                ),
              // Control buttons.
              Positioned(
                left: 0,
                right: 0,
                bottom: 48,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _Control(
                      icon: call.micOn ? Icons.mic : Icons.mic_off,
                      active: call.micOn,
                      onTap: call.toggleMic,
                    ),
                    _Control(
                      icon: call.videoOn ? Icons.videocam : Icons.videocam_off,
                      active: call.videoOn,
                      onTap: call.toggleVideo,
                    ),
                    _Control(
                      icon: call.speakerOn
                          ? Icons.volume_up
                          : Icons.volume_down,
                      active: call.speakerOn,
                      onTap: call.toggleSpeaker,
                    ),
                    if (call.videoOn)
                      _Control(
                        icon: Icons.cameraswitch,
                        active: true,
                        onTap: call.switchCamera,
                      ),
                    FloatingActionButton(
                      heroTag: 'end',
                      backgroundColor: Colors.red,
                      onPressed: call.hangUp,
                      child: const Icon(Icons.call_end, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Control extends StatelessWidget {
  const _Control({
    required this.icon,
    required this.active,
    required this.onTap,
  });
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      iconSize: 28,
      style: IconButton.styleFrom(
        backgroundColor: active ? Colors.white24 : Colors.white,
        padding: const EdgeInsets.all(14),
      ),
      icon: Icon(icon, color: active ? Colors.white : kNavy),
      onPressed: onTap,
    );
  }
}

// Small rounded label with an icon, e.g. "Camera is off".
class _Label extends StatelessWidget {
  const _Label(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 13)),
        ],
      ),
    );
  }
}
