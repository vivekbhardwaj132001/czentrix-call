import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../main.dart';
import '../screens/call_screen.dart';
import '../screens/incoming_call_screen.dart';

enum CallState { idle, calling, ringing, connected }

// One place for the whole call: WebSocket signalling + WebRTC + call notifications
// + network and background handling. ChangeNotifier lets the screens rebuild when something changes.
class CallService extends ChangeNotifier with WidgetsBindingObserver {
  CallService._();
  static final instance = CallService._();

  WebSocketChannel? _ws;
  bool _online = false; // true while logged in; when false we do not reconnect
  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  Timer? _ringTimer, _dropTimer;
  bool _isCaller =
      false; // the caller makes the offers (also the ICE-restart offer)
  bool _cameraPausedInBackground = false;
  String? _lastNetwork; // last network type seen (wifi, mobile, none)
  final localRenderer = RTCVideoRenderer();
  final remoteRenderer = RTCVideoRenderer();

  CallState state = CallState.idle;
  String? peerId, peerName;
  bool videoOn = false, micOn = true, speakerOn = false;
  bool peerVideoOn = false, peerMicOn = true;
  bool connected = false; // WebSocket logged in to the server
  bool hasInternet = true;
  bool reconnecting = false; // call media path lost, trying to recover

  // Called after login: connect to the server and listen for call events.
  Future<void> connect() async {
    if (_online) return;
    _online = true;
    await localRenderer.initialize();
    await remoteRenderer.initialize();
    WidgetsBinding.instance.addObserver(this); // app minimized / reopened
    Connectivity().onConnectivityChanged.listen(_onNetworkChange);
    // Both start together: saving the push token must not wait for the server
    // (a sleeping free server can take ~50 s to wake up).
    _open();
    await _setUpNotifications();
  }

  // Opens the WebSocket, logs in with a fresh Firebase ID token, and reconnects if it drops.
  Future<void> _open() async {
    if (!_online) return;
    final ws = _ws = WebSocketChannel.connect(
      Uri.parse(dotenv.env['SERVER_URL']!),
    );
    try {
      await ws.ready;
      final token = await FirebaseAuth.instance.currentUser!.getIdToken();
      ws.sink.add(jsonEncode({'token': token})); // first message = login
      _set(() => connected = true);
      ws.stream.listen(
        (raw) => _onMessage(jsonDecode(raw)),
        onDone: () => _retry(ws),
        onError: (_) {}, // onDone follows
      );
    } catch (e) {
      _retry(ws); // server not reachable, try again
    }
  }

  // Reconnect 3 s after this socket closed (only if it is still the current one).
  void _retry(WebSocketChannel ws) {
    if (ws != _ws) return; // a newer socket already replaced it
    _set(() => connected = false);
    Future.delayed(const Duration(seconds: 3), () {
      if (ws == _ws) _open();
    });
  }

  // Internet lost, back, or changed (Wi-Fi <-> mobile data).
  void _onNetworkChange(List<ConnectivityResult> result) {
    final now = result.map((r) => r.name).join(',');
    final changed = _lastNetwork != null && _lastNetwork != now;
    _lastNetwork = now;
    final up = !result.contains(ConnectivityResult.none);
    _set(() => hasInternet = up);
    if (!changed || !up || !_online) return;
    _ws?.sink.close(); // the old socket may be half-dead after a network change
    _ws = null;
    _open(); // reconnect now instead of waiting
    if (state == CallState.connected) {
      _restartIce(); // new network = new path for the media
    }
  }

  // Every message from the server is JSON with a "type"; this decides what to do with it.
  Future<void> _onMessage(Map d) async {
    final type = d['type'];
    if (type == 'call') return showIncoming(d);
    // Anything else must belong to the current call.
    if (state == CallState.idle || d['from'] != peerId) {
      // The other person accepted a call I already ended: tell them it is over.
      if (type == 'accept') {
        _ws?.sink.add(jsonEncode({'type': 'end', 'to': d['from']}));
      }
      return;
    }
    switch (type) {
      case 'accept':
        if (state == CallState.calling) await _sendOffer();
      case 'reject':
        if (state == CallState.calling) {
          _notice('$peerName is busy or declined');
        }
        _cleanUp();
      case 'end':
        _cleanUp();
      case 'video':
        _set(() => peerVideoOn = d['on'] == true);
      case 'mic':
        _set(() => peerMicOn = d['on'] == true);
      case 'offer': // first offer, or a new one after an ICE restart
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
    WidgetsBinding.instance.removeObserver(this);
    _ws?.sink.close();
    _ws = null;
    connected = false;
  }

  // Saves this phone's push token and opens the incoming screen from a call notification.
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
    // App open but the socket is reconnecting: the push still brings the call.
    FirebaseMessaging.onMessage.listen((m) => _showFromPush(m.data));
    FirebaseMessaging.onMessageOpenedApp.listen(
      (m) => _showFromPush(m.data),
    ); // app was in background
    final first = await fcm.getInitialMessage(); // app was closed
    if (first != null) _showFromPush(first.data);
  }

  // FCM does not allow the key "from" in data, so the server sends "callerId" instead.
  // A notification older than 30 s is a missed call: the caller has already given up.
  void _showFromPush(Map data) {
    final sentAt = int.tryParse('${data['sentAt']}') ?? 0;
    if (DateTime.now().millisecondsSinceEpoch - sentAt > 30000) return;
    showIncoming({...data, 'from': data['callerId']});
  }

  // ---------- Caller side ----------
  Future<void> startCall(String id, String name, bool video) async {
    if (!connected) {
      return _notice(
        hasInternet
            ? 'Connecting to the server, try again in a moment'
            : 'No internet connection',
      );
    }
    peerId = id;
    peerName = name;
    videoOn = video;
    _isCaller = true;
    state = CallState.calling;
    if (!await _createPeer()) return _cleanUp();
    _send('call', {'video': video});
    _ringTimer = Timer(const Duration(seconds: 30), () {
      if (state == CallState.calling) {
        _notice('$name did not answer');
        hangUp();
      }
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
    _startBackgroundService();
  }

  // ---------- Receiver side ----------
  void showIncoming(Map data) {
    if (data['from'] == null || data['from'] == peerId) {
      return; // already showing this call (socket and push can both bring it)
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
    _isCaller = false;
    state = CallState.ringing;
    navigatorKey.currentState!.push(
      MaterialPageRoute(builder: (_) => const IncomingCallScreen()),
    );
  }

  Future<void> accept() async {
    if (!await _createPeer()) return reject();
    _send('accept', {});
    _send('video', {'on': videoOn});
    _set(() => state = CallState.connected);
    _startBackgroundService();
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

  // Opens camera + mic and creates the WebRTC connection. Returns false if the phone refused.
  Future<bool> _createPeer() async {
    try {
      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        // 640x480 is clear on a phone and light enough for weak networks.
        'video': {
          'facingMode': 'user',
          'width': 640,
          'height': 480,
          'frameRate': 24,
        },
      });
    } catch (e) {
      _notice('Camera and microphone permission is needed for calls');
      return false;
    }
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
    _pc!.onConnectionState = _onMediaConnection;
    speakerOn = videoOn;
    await Helper.setSpeakerphoneOn(
      speakerOn,
    ); // video call -> loudspeaker, voice call -> earpiece
    return true;
  }

  // Watches the phone-to-phone media path (weak or lost internet during the call).
  void _onMediaConnection(RTCPeerConnectionState s) {
    switch (s) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        _dropTimer?.cancel();
        _dropTimer = null;
        _set(() => reconnecting = false);
      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
          RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        _set(() => reconnecting = true);
        if (s == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _restartIce();
        }
        // Give the network 20 s to come back, then end the call cleanly.
        _dropTimer ??= Timer(const Duration(seconds: 20), () {
          _notice('Call ended: connection lost');
          hangUp();
        });
      default:
    }
  }

  // ICE restart: the caller sends a fresh offer so both phones look for a new network path.
  Future<void> _restartIce() async {
    if (!_isCaller || _pc == null || state != CallState.connected) return;
    final offer = await _pc!.createOffer({'iceRestart': true});
    await _pc!.setLocalDescription(offer);
    _send('offer', {'sdp': offer.sdp});
  }

  // App minimized during a call: camera off (the other person sees "Camera is off"), mic keeps working.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final inCall = this.state == CallState.connected;
    if (state == AppLifecycleState.paused && inCall && videoOn) {
      _cameraPausedInBackground = true;
      _setCamera(false);
    } else if (state == AppLifecycleState.resumed) {
      if (_cameraPausedInBackground && inCall) _setCamera(true);
      _cameraPausedInBackground = false;
      if (!connected && _online) _open(); // the OS may have closed the socket
    }
  }

  // Android stops the microphone of apps in the background unless a foreground service runs.
  // This shows an ongoing "Call in progress" notification for the length of the call.
  void _startBackgroundService() {
    if (!Platform.isAndroid) {
      return; // iOS keeps the mic through the 'audio' background mode
    }
    FlutterForegroundTask.startService(
      serviceTypes: [ForegroundServiceTypes.microphone],
      notificationTitle: 'CZ Connect',
      notificationText: 'Call in progress with ${peerName ?? ''}',
    );
  }

  void toggleMic() {
    micOn = !micOn;
    _localStream?.getAudioTracks().first.enabled = micOn;
    _send('mic', {'on': micOn});
    notifyListeners();
  }

  // Switches between voice and video during the call, without a new connection.
  void toggleVideo() => _setCamera(!videoOn);

  void _setCamera(bool on) {
    videoOn = on;
    _localStream?.getVideoTracks().first.enabled = on;
    _send('video', {'on': on});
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

  // Short message at the bottom of the screen (works from anywhere through messengerKey).
  void _notice(String text) =>
      messengerKey.currentState?.showSnackBar(SnackBar(content: Text(text)));

  // Closes everything and goes back to the home screen.
  void _cleanUp() {
    if (state == CallState.idle) return;
    _ringTimer?.cancel();
    _dropTimer?.cancel();
    _dropTimer = null;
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
    peerMicOn = true;
    reconnecting = false;
    _cameraPausedInBackground = false;
    if (Platform.isAndroid) FlutterForegroundTask.stopService();
    navigatorKey.currentState!.popUntil((route) => route.isFirst);
    notifyListeners();
  }
}
