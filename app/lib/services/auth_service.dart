import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'call_service.dart';

class AuthService {
  static final _auth = FirebaseAuth.instance;
  static final _db = FirebaseFirestore.instance;

  static User? get user => _auth.currentUser;

  // Google account picker -> Google ID token -> Firebase login -> save profile.
  static Future<void> signInWithGoogle() async {
    final account = await GoogleSignIn.instance.authenticate();
    final credential = GoogleAuthProvider.credential(
      idToken: account.authentication.idToken,
    );
    final user = (await _auth.signInWithCredential(credential)).user!;
    await _db.collection('users').doc(user.uid).set({
      'name': user.displayName,
      'email': user.email,
      'photo': user.photoURL,
    });
  }

  static Future<void> signOut() async {
    await _db
        .collection('tokens')
        .doc(user!.uid)
        .delete(); // stop call notifications on this phone
    CallService.instance.disconnect();
    await GoogleSignIn.instance.signOut();
    await _auth.signOut();
  }
}
