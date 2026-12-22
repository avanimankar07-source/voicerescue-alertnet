// Copy this file to `lib/firebase_options.dart` (which is gitignored) and
// replace the placeholder values with your `firebaseConfig` from:
//   Firebase Console -> Project Settings -> Your apps -> </> (Web)
//
// OR generate `lib/firebase_options.dart` automatically by running:
//   flutterfire configure --project=voicerescue-demo
//
// Then in `lib/services/incident_repository.dart`:
//   1. Uncomment/add: import '../firebase_options.dart';
//   2. Change `await Firebase.initializeApp();` to:
//      `await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);`
//   3. Run with: --dart-define=USE_FIREBASE=true

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are only configured for web in this template. '
          'Run `flutterfire configure` to add Android/iOS options.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'YOUR_WEB_API_KEY',
    appId: 'YOUR_WEB_APP_ID',
    messagingSenderId: 'YOUR_MESSAGING_SENDER_ID',
    projectId: 'voicerescue-demo',
    authDomain: 'voicerescue-demo.firebaseapp.com',
    storageBucket: 'voicerescue-demo.firebasestorage.app',
  );
}
