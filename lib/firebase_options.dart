import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase configuration options for OMMC Gabaritos.
///
/// Run `flutterfire configure` in the project root to replace these placeholder
/// values with your real Firebase project credentials.
/// See `FIREBASE_SETUP.md` for complete setup instructions.
class DefaultFirebaseOptions {
  static const String _placeholderKey = 'REPLACE_WITH_YOUR_API_KEY';

  /// Returns `true` when real Firebase credentials have been generated via
  /// `flutterfire configure` or filled in manually.
  static bool get isConfigured {
    final opts = currentPlatform;
    return opts.apiKey.isNotEmpty &&
        opts.apiKey != _placeholderKey &&
        opts.projectId != 'ommc-gabaritos-demo';
  }

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        return web;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDga-2m9Fk86laWUaUGzjhncy9YdsLQGyA',
    appId: '1:814644829666:web:0e8cc4e971127de2f96dbb',
    messagingSenderId: '814644829666',
    projectId: 'obmep-app',
    authDomain: 'obmep-app.firebaseapp.com',
    storageBucket: 'obmep-app.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA2rWjSYC_bpFi3EiD8cFr5cStCrlowvkY',
    appId: '1:814644829666:android:96d8011bdd70ae82f96dbb',
    messagingSenderId: '814644829666',
    projectId: 'obmep-app',
    storageBucket: 'obmep-app.firebasestorage.app',
  );
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAWPaihNZhyhNB9nHk2rCSyXZKBcoy0PF0',
    appId: '1:814644829666:ios:76f369621d1cfef6f96dbb',
    messagingSenderId: '814644829666',
    projectId: 'obmep-app',
    storageBucket: 'obmep-app.firebasestorage.app',
    iosBundleId: 'br.edu.ifma.ommc.ommcGabaritos',
  );
  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyAWPaihNZhyhNB9nHk2rCSyXZKBcoy0PF0',
    appId: '1:814644829666:ios:76f369621d1cfef6f96dbb',
    messagingSenderId: '814644829666',
    projectId: 'obmep-app',
    storageBucket: 'obmep-app.firebasestorage.app',
    iosBundleId: 'br.edu.ifma.ommc.ommcGabaritos',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyDga-2m9Fk86laWUaUGzjhncy9YdsLQGyA',
    appId: '1:814644829666:web:81efe609c67a9e6bf96dbb',
    messagingSenderId: '814644829666',
    projectId: 'obmep-app',
    authDomain: 'obmep-app.firebaseapp.com',
    storageBucket: 'obmep-app.firebasestorage.app',
  );
}
