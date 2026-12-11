import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../main.dart';
import '../screens/call_screen.dart';
import '../screens/incoming_call_screen.dart';

enum CallState { idle, calling, ringing, connected }

// One place for the whole call: WebSocket signalling + WebRTC + call notifications.
// ChangeNotifier lets the call screen rebuild when something changes.
class CallService extends ChangeNotifier {
  CallService._();
  static final instance = CallService._();

  WebSocketChannel? _ws;
  bool _online = false; // true while logged in; when false we do not reconnect
  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  Timer? _ringTimer;
  final localRenderer = RTCVideoRenderer();
  final remoteRenderer = RTCVideoRenderer();

  CallState state = CallState.idle;
  String? peerId, peerName;
  bool videoOn = false, micOn = true, speakerOn = false, peerVideoOn = false;

  // Called after login: connect to the server and listen for call events.
  Future<void> connect() async {
    if (_online) return;
    _online = true;
    await localRenderer.initialize();
    await remoteRenderer.initialize();
    // Both start together: saving the push token must not wait for the server
    // (a sleeping free server can take ~50 s to wake up).
    _open();
    await _setUpNotifications();
  }

  // Opens the WebSocket, logs in with a fresh Firebase ID token, and reconnects if it drops.
  Future<void> _open() async {
    if (!_online) return;
    try {
      _ws = WebSocketChannel.connect(Uri.parse(dotenv.env['SERVER_URL']!));
      await _ws!.ready;
      final token = await FirebaseAuth.instance.currentUser!.getIdToken();
      _ws!.sink.add(jsonEncode({'token': token})); // first message = login
      _ws!.stream.listen(
        (raw) => _onMessage(jsonDecode(raw)),
        onDone: () => Future.delayed(const Duration(seconds: 3), _open),
      );
    } catch (e) {
      Future.delayed(
        const Duration(seconds: 3),
        _open,
      ); // server not reachable, try again
    }
  }

  // Every message from the server is JSON with a "type"; this decides what to do with it.
  Future<void> _onMessage(Map d) async {
    switch (d['type']) {
      case 'call':
        showIncoming(d);
      case 'accept':
        await _sendOffer();
      case 'reject' || 'end':
        _cleanUp();
      case 'video':
        _set(() => peerVideoOn = d['on'] == true);
      case 'offer':
        await _pc!.setRemoteDescription(
          RTCSessionDescription(d['sdp'], 'offer'),
        );
        final answer = await _pc!.createAnswer();
        await _pc!.setLocalDescription(answer);
        _send('answer', {'sdp': answer.sdp});
      case 'answer':
        await _pc!.setRemoteDescription(
          RTCSessionDescription(d['sdp'], 'answer'),
        );
      case 'ice':
        await _pc?.addCandidate(
          RTCIceCandidate(d['candidate'], d['sdpMid'], d['sdpMLineIndex']),
        );
    }
  }

  void disconnect() {
    _online = false;
    _ws?.sink.close();
    _ws = null;
  }

  // Saves this phone's push token and opens the incoming screen when a call notification is tapped.
  Future<void> _setUpNotifications() async {
    final fcm = FirebaseMessaging.instance;
    final tokens = FirebaseFirestore.instance.collection('tokens');
    final uid = FirebaseAuth.instance.currentUser!.uid;
    try {
      await fcm.requestPermission();
      // getToken() is marked deprecated in v17 but is still the token firebase-admin send() accepts.
      // ignore: deprecated_member_use
      final token = await fcm.getToken();
      if (token != null) await tokens.doc(uid).set({'token': token});
      debugPrint('Push token saved: ${token != null}');
    } catch (e) {
      debugPrint(
        'Push token not available: $e',
      ); // e.g. iPhone without an APNs key
    }
    // Google can change the token at any time; save the new one too (same API family as getToken).
    // ignore: deprecated_member_use
    fcm.onTokenRefresh.listen((t) => tokens.doc(uid).set({'token': t}));
    FirebaseMessaging.onMessageOpenedApp.listen(
      (m) => _showFromPush(m.data),
    ); // app was in background
    final first = await fcm.getInitialMessage(); // app was closed
    if (first != null) _showFromPush(first.data);
  }

  // FCM does not allow the key "from" in data, so the server sends "callerId" instead.
  void _showFromPush(Map data) =>
      showIncoming({...data, 'from': data['callerId']});

  // ---------- Caller side ----------
  Future<void> startCall(String id, String name, bool video) async {
    peerId = id;
    peerName = name;
    videoOn = video;
    await _createPeer();
    state = CallState.calling;
    _send('call', {'video': video});
    _ringTimer = Timer(const Duration(seconds: 30), () {
      if (state == CallState.calling) hangUp(); // nobody answered
    });
    navigatorKey.currentState!.push(
      MaterialPageRoute(builder: (_) => const CallScreen()),
    );
  }

  Future<void> _sendOffer() async {
    _ringTimer?.cancel();
    final offer = await _pc!.createOffer();
    await _pc!.setLocalDescription(offer);
    _send('offer', {'sdp': offer.sdp});
    _send('video', {'on': videoOn});
    _set(() => state = CallState.connected);
  }

  // ---------- Receiver side ----------
  void showIncoming(Map data) {
    if (data['from'] == null || data['from'] == peerId) {
      return; // already showing this call
    }
    if (state != CallState.idle) {
      _ws?.sink.add(
        jsonEncode({'type': 'reject', 'to': data['from']}),
      ); // busy on another call
      return;
    }
    peerId = data['from'];
    peerName = data['name'];
    videoOn =
        data['video'] == true ||
        data['video'] == 'true'; // socket sends bool, push sends text
    state = CallState.ringing;
    navigatorKey.currentState!.push(
      MaterialPageRoute(builder: (_) => const IncomingCallScreen()),
    );
  }

  Future<void> accept() async {
    await _createPeer();
    _send('accept', {});
    _send('video', {'on': videoOn});
    _set(() => state = CallState.connected);
    navigatorKey.currentState!.pushReplacement(
      MaterialPageRoute(builder: (_) => const CallScreen()),
    );
  }

  void reject() {
    _send('reject', {});
    _cleanUp();
  }

  // ---------- Both sides ----------
  void hangUp() {
    _send('end', {});
    _cleanUp();
  }

  // Opens camera + mic and creates the WebRTC connection.
  Future<void> _createPeer() async {
    _localStream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': {'facingMode': 'user'},
    });
    _localStream!.getVideoTracks().first.enabled =
        videoOn; // voice call = camera track off
    localRenderer.srcObject = _localStream;

    // STUN tells each phone its public address so they can reach each other directly.
    _pc = await createPeerConnection({
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
    });
    for (final track in _localStream!.getTracks()) {
      await _pc!.addTrack(track, _localStream!);
    }
    _pc!.onIceCandidate = (c) => _send('ice', {
      'candidate': c.candidate,
      'sdpMid': c.sdpMid,
      'sdpMLineIndex': c.sdpMLineIndex,
    });
    _pc!.onTrack = (e) {
      if (e.streams.isNotEmpty) {
        _set(() => remoteRenderer.srcObject = e.streams.first);
      }
    };
    speakerOn = videoOn;
    await Helper.setSpeakerphoneOn(
      speakerOn,
    ); // video call -> loudspeaker, voice call -> earpiece
  }

  void toggleMic() {
    micOn = !micOn;
    _localStream?.getAudioTracks().first.enabled = micOn;
    notifyListeners();
  }

  // Switches between voice and video during the call, without a new connection.
  void toggleVideo() {
    videoOn = !videoOn;
    _localStream?.getVideoTracks().first.enabled = videoOn;
    _send('video', {'on': videoOn});
    notifyListeners();
  }

  void toggleSpeaker() {
    speakerOn = !speakerOn;
    Helper.setSpeakerphoneOn(speakerOn);
    notifyListeners();
  }

  void switchCamera() =>
      Helper.switchCamera(_localStream!.getVideoTracks().first);

  // Sends one JSON message to the other person through the server.
  void _send(String type, Map<String, dynamic> data) =>
      _ws?.sink.add(jsonEncode({...data, 'type': type, 'to': peerId}));

  void _set(VoidCallback change) {
    change();
    notifyListeners();
  }

  // Closes everything and goes back to the home screen.
  void _cleanUp() {
    if (state == CallState.idle) return;
    _ringTimer?.cancel();
    _localStream?.getTracks().forEach((t) => t.stop());
    _localStream?.dispose();
    _pc?.close();
    _pc = null;
    _localStream = null;
    localRenderer.srcObject = null;
    remoteRenderer.srcObject = null;
    state = CallState.idle;
    peerId = null;
    micOn = true;
    peerVideoOn = false;
    navigatorKey.currentState!.popUntil((route) => route.isFirst);
    notifyListeners();
  }
}
