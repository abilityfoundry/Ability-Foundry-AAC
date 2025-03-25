// lib/firebase_config.dart
import 'package:firebase_core/firebase_core.dart';
import 'env/firebase_env.dart';

class FirebaseConfig {
  static FirebaseOptions get android => FirebaseOptions(
        apiKey: FirebaseEnv.firebaseApiKeyAndroid,
        appId: FirebaseEnv.firebaseAppIdAndroid,
        messagingSenderId: FirebaseEnv.firebaseMessagingSenderId,
        projectId: FirebaseEnv.firebaseProjectId,
        storageBucket: FirebaseEnv.firebaseStorageBucket,
      );

  static FirebaseOptions get ios => FirebaseOptions(
        apiKey: FirebaseEnv.firebaseApiKeyIOS,
        appId: FirebaseEnv.firebaseAppIdIOS,
        messagingSenderId: FirebaseEnv.firebaseMessagingSenderId,
        projectId: FirebaseEnv.firebaseProjectId,
        storageBucket: FirebaseEnv.firebaseStorageBucket,
        iosBundleId: FirebaseEnv.firebaseIOSBundleId,
      );

  // You can add additional configurations for macOS, web, etc.
}
