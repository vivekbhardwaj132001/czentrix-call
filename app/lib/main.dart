import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'screens/splash_screen.dart';
import 'theme.dart';

// Lets services open screens (e.g. the incoming call) without a BuildContext.
final navigatorKey = GlobalKey<NavigatorState>();
// Lets services show a SnackBar message (e.g. "No internet") from anywhere.
final messengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(); // reads SERVER_URL from the .env file
  await Firebase.initializeApp(); // config comes from google-services.json / GoogleService-Info.plist
  await GoogleSignIn.instance
      .initialize(); // must run once before any Google sign-in
  // Android: settings for the "Call in progress" notification that keeps the mic alive in the background.
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'ongoing_call',
      channelName: 'Ongoing call',
    ),
    iosNotificationOptions: const IOSNotificationOptions(),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.nothing(),
    ),
  );
  runApp(const CzConnectApp());
}

class CzConnectApp extends StatelessWidget {
  const CzConnectApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CZ Connect',
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: messengerKey,
      // White status bar icons for our navy screens; white screens with an AppBar switch to dark icons themselves.
      builder: (context, child) =>
          AnnotatedRegion(value: SystemUiOverlayStyle.light, child: child!),
      home: const SplashScreen(),
    );
  }
}
