import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Push notifications via Firebase Cloud Messaging (push only - never as the database).
/// Web for now; Android/iOS use the same code once the app is shipped to a device.
class Push {
  static const _options = FirebaseOptions(
    apiKey: 'AIzaSyBCW57Wj_VcsYOXSwlQ9P_-3edfvNQOr0E',
    authDomain: 'masar-6fc50.firebaseapp.com',
    projectId: 'masar-6fc50',
    storageBucket: 'masar-6fc50.firebasestorage.app',
    messagingSenderId: '524192196910',
    appId: '1:524192196910:web:0d9dcdb14dd4f86adab2bf',
  );
  static const _vapidKey = 'BPfN7U0ZKQZBSc2lga72ESPSVyVr38rq9qc2IF1NQRys5tIGja_Z1hRcLKAxsemCuzuZNOuRCztvuQbuUsp3Nuc';
  static bool _started = false;

  /// Call after the user is signed in. Asks permission, gets the FCM token,
  /// and stores it in device_tokens so the server can push this user's alerts.
  static Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await Firebase.initializeApp(options: _options);
      final fm = FirebaseMessaging.instance;
      final perm = await fm.requestPermission();
      if (perm.authorizationStatus != AuthorizationStatus.authorized) return;
      final token = await fm.getToken(vapidKey: _vapidKey);
      if (token != null) await _save(token);
      fm.onTokenRefresh.listen(_save);
    } catch (e) {
      debugPrint('push init failed: $e');
    }
  }

  static Future<void> _save(String token) async {
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await Supabase.instance.client.from('device_tokens').upsert({
        'user_id': uid,
        'token': token,
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
      }, onConflict: 'token');
    } catch (e) {
      debugPrint('token save failed: $e');
    }
  }
}
