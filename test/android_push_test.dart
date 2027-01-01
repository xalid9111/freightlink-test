// Notifications of the Android app (owner, 01.01.2027): the phone answers the
// same calls as the browser, Firebase carries them, the site gets nothing new.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:freightlink/core/notify/web_push.dart';
import 'package:freightlink/core/notify/web_push_stub.dart' as phone;

String src(String p) => File(p).readAsStringSync();

class _Repo extends PushRepository {
  PushSub? saved;
  String? removed;
  @override
  String get keyUrl => '';
  @override
  Future<void> save(PushSub s) async => saved = s;
  @override
  Future<void> remove(String endpoint) async => removed = endpoint;
}

const _channel = MethodChannel('app.tirlink/push');
const _token = 'cAbC_12-xyz:APA91bHun4MxP5egoKMwt2KZFBaFUH-1RYqx';

void _phone(Object? Function(MethodCall c) answer) {
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(_channel, (c) async => answer(c));
  addTearDown(() => m.setMockMethodCallHandler(_channel, null));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a phone app without the part (iPhone for now): unsupported, nothing thrown', () async {
    expect(await phone.pushState(), 'unsupported');
    expect(await phone.pushCurrent(), '');
    expect(await phone.pushDisable(), '');
    expect(await pushTurnOn(_Repo()), PushDevice.unsupported);
  });

  test('turned on: the device code is saved in the form the server already accepts (no SQL)', () async {
    _phone((c) => c.method == 'enable' ? {'status': 'granted', 'token': _token} : null);
    final repo = _Repo();
    expect(await pushTurnOn(repo), PushDevice.on);
    final s = repo.saved!;
    expect((s.endpoint, s.platform), ('https://fcm.googleapis.com/app/$_token', 'android-app'));
    // The checks of SQL 0121 (push_subscribe, _push_endpoint_ok).
    expect(s.p256dh.length, inInclusiveRange(20, 200));
    expect(s.auth.length, inInclusiveRange(8, 100));
    expect(src('supabase/migrations/0121_web_push.sql'), contains(r"'^https://(fcm\.googleapis\.com|"));
    // push-send reads the same start.
    expect(src('supabase/functions/_shared/push.ts'), contains(r'^https:\/\/fcm\.googleapis\.com\/app\/('));
    expect(phone.kAppPushStart, 'https://fcm.googleapis.com/app/');
  });

  test('refused, Firebase missing, an error: each said as on the site, nothing saved', () async {
    final repo = _Repo();
    for (final (status, want) in [
      ('denied', PushDevice.denied),
      ('not_ready', PushDevice.notReady),
      ('error', PushDevice.failed),
    ]) {
      _phone((c) => {'status': status, 'error': 'x'});
      expect(await pushTurnOn(repo), want);
    }
    expect(repo.saved, isNull);
    expect(pushDeviceOf('not_ready', subscribed: false), PushDevice.notReady);
  });

  test('turned off / signed out: the same address leaves the server', () async {
    _phone((c) => c.method == 'disable' ? _token : null);
    final repo = _Repo();
    await pushTurnOff(repo);
    expect(repo.removed, 'https://fcm.googleapis.com/app/$_token');
  });

  test('a tapped notification opens its page: at the start and while running; only own pages', () async {
    _phone((c) => c.method == 'opened' ? '/#/chat/abc-1' : null);
    final opened = <String>[];
    pushListenOpened(opened.add);
    await pumpEventQueue();
    expect(opened, ['/chat/abc-1']);
    Future<void> tap(String url) => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(_channel.name, _channel.codec.encodeMethodCall(MethodCall('open', url)), (_) {});
    await tap('/#/admin-reports');
    await tap('https://evil.example.com/#/x');
    await tap('/');
    expect(opened, ['/chat/abc-1', '/admin-reports']);
  });

  test('Android: asks only after the tap, no device code before, no file of Firebase in the repository', () {
    final m = src('android/app/src/main/AndroidManifest.xml');
    expect(m, contains('android.permission.POST_NOTIFICATIONS'));
    expect(m, contains('android:name="firebase_messaging_auto_init_enabled" android:value="false"'));
    expect(m, contains('android:name=".PushService" android:exported="false"'));
    final k = src('android/app/src/main/kotlin/app/tirlink/PushChannel.kt');
    expect('requestPermissions('.allMatches(k).length, 1, reason: 'only in enable()');
    expect(k.indexOf('requestPermissions('), greaterThan(k.indexOf('private fun enable(')));
    expect(src('android/.gitignore'), contains('google-services.json'));
    expect(File('android/app/google-services.json').existsSync() && Process.runSync('git', ['ls-files', 'android/app/google-services.json']).stdout != '', isFalse);
    expect(src('.github/workflows/android-build.yml'), contains(r'${{ secrets.GOOGLE_SERVICES_JSON }}'));
    // With Java 17 the build in GitHub stopped in Android's own check (02.01.2027).
    expect(src('.github/workflows/android-build.yml'), contains("java-version: '21'"));
    for (final l in ['', '-tr', '-en', '-ru', '-ka', '-zh']) {
      expect(src('android/app/src/main/res/values$l/push.xml'), contains('push_channel'));
    }
  });

  test('the site: no Firebase package; browsers are sent to as before', () {
    expect(RegExp(r'^\s+firebase', multiLine: true).hasMatch(src('pubspec.yaml')), isFalse, reason: 'it would make main.dart.js bigger');
    expect(src('lib/core/notify/web_push_web.dart'), contains('void pushOpened(void Function(String url) open) {}'));
    final fn = src('supabase/functions/push-send/index.ts');
    expect(fn, contains("Deno.env.get('FCM_SERVICE_ACCOUNT')"));
    expect(fn, contains("{ TTL: 86400, urgency: 'high', topic, timeout: 10000 }"));
    expect(RegExp(r'-----BEGIN|private_key"\s*:').hasMatch(fn), isFalse);
    expect(jsonDecode(src('assets/i18n/az.json'))['push_not_ready'], isNotEmpty);
  });
}
