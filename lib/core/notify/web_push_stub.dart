import 'dart:convert';

import 'package:flutter/services.dart';

/// Notifications of the phone app (owner, 01.01.2027): the same calls as the
/// browser's (web_push_web.dart), answered by PushChannel.kt. A phone app
/// without that part (iPhone for now) and the tests say 'unsupported'.
const _channel = MethodChannel('app.tirlink/push');

/// The phone's device code kept in the form the server already knows (SQL 0121:
/// an address of Google's push service + two fields a browser fills); push-send
/// tells it apart by this start and sends it through Firebase.
const kAppPushStart = 'https://fcm.googleapis.com/app/';

Map<String, Object?> _sub(String token) => {
      'endpoint': '$kAppPushStart$token',
      'keys': {'p256dh': 'tirlink-android-app-device', 'auth': 'tirlink-app'},
    };

Future<T?> _call<T>(String method, [Object? arg]) async {
  try {
    return await _channel.invokeMethod<T>(method, arg);
  } catch (_) {
    return null;
  }
}

Future<String> pushState() async => await _call<String>('state') ?? 'unsupported';

Future<String> pushEnable(String key, String keyUrl) async {
  final r = await _call<Map<Object?, Object?>>('enable');
  final token = r?['token'];
  return jsonEncode({
    'status': r?['status'] ?? 'unsupported',
    if (r?['error'] != null) 'error': r!['error'],
    if (token is String) 'sub': _sub(token),
    'platform': 'android-app',
  });
}

Future<String> pushCurrent() async {
  final token = await _call<String>('current');
  return token == null || token.isEmpty ? '' : jsonEncode({'sub': _sub(token), 'platform': 'android-app'});
}

Future<String> pushDisable() async {
  final token = await _call<String>('disable');
  return token == null || token.isEmpty ? '' : '$kAppPushStart$token';
}

Future<void> pushClear(String tag) => _call<void>('clear', tag);

/// Android counts the notifications in the shade by itself.
void pushBadge(int n) {}

/// A tapped notification: the one that started the app, then every later one.
void pushOpened(void Function(String url) open) {
  _channel.setMethodCallHandler((c) async {
    if (c.method == 'open' && c.arguments is String) open(c.arguments as String);
  });
  _call<String>('opened').then((url) {
    if (url != null) open(url);
  });
}
