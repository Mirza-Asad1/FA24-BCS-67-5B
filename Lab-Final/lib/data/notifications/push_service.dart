import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../domain/entities/entities.dart';
import '../../domain/enums/domain_enums.dart';

/// Asks the server to show saved notifications on the receivers' phones.
/// Null in local demo mode.
final pushSenderProvider = Provider<PushSender?>((ref) => null);

abstract interface class PushSender {
  /// Never throws: the notification is already saved and visible in the app.
  Future<void> send(List<String> notificationIds);
}

/// The phone may not send messages to other phones itself, because that needs
/// a secret key. The server has the key and reads the saved notification.
class HttpPushSender implements PushSender {
  HttpPushSender(this._serverUrl, {this.idToken, http.Client? client})
    : _client = client ?? http.Client();

  final String _serverUrl;
  final Future<String?> Function()? idToken;
  final http.Client _client;

  @override
  Future<void> send(List<String> notificationIds) async {
    try {
      final token = await (idToken?.call() ??
          FirebaseAuth.instance.currentUser?.getIdToken());
      if (token == null) return;
      await Future.wait([
        for (final id in notificationIds)
          _client
              .post(
                Uri.parse('$_serverUrl/push'),
                headers: {
                  'Content-Type': 'application/json',
                  'Authorization': 'Bearer $token',
                },
                body: jsonEncode({'notification_id': id}),
              )
              .timeout(const Duration(seconds: 60)),
      ]);
    } catch (err) {
      debugPrint('Phone notification not sent: ${err.runtimeType}');
    }
  }
}

/// Links this phone to the signed-in user, so notifications arrive while the
/// app is closed. Android only.
class PushRegistration {
  PushRegistration(this._db);

  final FirebaseFirestore _db;
  StreamSubscription<String>? _registered;
  String? _phoneId;
  int _session = 0;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> start(String uid) async {
    if (!supported) return;
    final session = ++_session;
    unawaited(_registered?.cancel());
    final messaging = FirebaseMessaging.instance;
    _registered = messaging.onRegistered.listen(
      (phoneId) => unawaited(_save(uid, phoneId, session)),
      onError: (Object err) =>
          debugPrint('Phone notifications are off: ${err.runtimeType}'),
    );
    try {
      await messaging.requestPermission();
      if (session == _session) await messaging.register();
    } catch (err) {
      debugPrint('Phone notifications are off: ${err.runtimeType}');
    }
  }

  Future<void> _save(String uid, String phoneId, int session) async {
    if (session != _session) return;
    try {
      _phoneId = phoneId;
      await _db.collection('device_tokens').doc(phoneId).set({
        'userId': uid,
        'platform': 'android',
        'updatedAt': DateTime.now(),
      });
    } catch (err) {
      debugPrint('Phone not registered: ${err.runtimeType}');
    }
  }

  /// Must run before signing out, while the user may still remove the entry.
  Future<void> stop() async {
    if (!supported) return;
    _session++;
    unawaited(_registered?.cancel());
    _registered = null;
    final phoneId = _phoneId;
    _phoneId = null;
    if (phoneId == null) return;
    try {
      await Future.wait([
        _db.collection('device_tokens').doc(phoneId).delete(),
        FirebaseMessaging.instance.unregister(),
      ]).timeout(const Duration(seconds: 5));
    } catch (err) {
      debugPrint('Phone not unregistered: ${err.runtimeType}');
    }
  }
}

/// The screen a tapped notification opens, or null when nobody is signed in.
String? pushRoute(Map<String, dynamic> data, AppUser? user) {
  if (user == null || user.role == UserRole.admin) return null;
  final home = '/${user.role.name}';
  final bookingId = data['bookingId'];
  return bookingId is String && bookingId.isNotEmpty
      ? '$home/booking/$bookingId'
      : '$home/notifications';
}

/// Calls [open] for each tapped notification, including the one that started
/// the app.
Future<void> listenToPushTaps(void Function(Map<String, dynamic>) open) async {
  if (!PushRegistration.supported) return;
  try {
    FirebaseMessaging.onMessageOpenedApp.listen((m) => open(m.data));
    final first = await FirebaseMessaging.instance.getInitialMessage();
    if (first != null) open(first.data);
  } catch (err) {
    debugPrint('Notification taps are off: ${err.runtimeType}');
  }
}
