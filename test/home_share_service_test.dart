import 'package:betamezmur/features/home/data/home_share_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('betamezmur/share');
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('shareApp invokes shareApk on Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    MethodCall? captured;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      captured = call;
      return true;
    });

    final result = await HomeShareService.shareApp(isOromo: true);

    expect(captured?.method, 'shareApk');
    expect(captured?.arguments, isNull);
    expect(result.ok, isTrue);
  });

  test('shareApp returns clear message on non-Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final result = await HomeShareService.shareApp(isOromo: false);
    expect(result.ok, isFalse);
    expect(result.message, contains('Android'));
  });

  test('maps split APK error to clear message', () {
    final oromo = HomeShareService.messageForCode('SPLIT_APK_UNSUPPORTED', isOromo: true);
    final amharic = HomeShareService.messageForCode('SPLIT_APK_UNSUPPORTED', isOromo: false);
    expect(oromo.toLowerCase(), contains('split apk'));
    expect(oromo.toLowerCase(), contains('arm64'));
    expect(amharic, contains('split APK'));
    expect(amharic, contains('ARM64'));
  });

  test('maps missing/unavailable APK errors', () {
    expect(HomeShareService.messageForCode('APK_NOT_FOUND', isOromo: false), contains('APK'));
    expect(
      HomeShareService.messageForCode('ARM64_APK_UNAVAILABLE', isOromo: true).toLowerCase(),
      contains('arm64'),
    );
  });

  test('maps no app and generic errors', () {
    expect(HomeShareService.messageForCode('NO_APP', isOromo: true).isNotEmpty, isTrue);
    expect(HomeShareService.messageForCode('UNKNOWN', isOromo: false), contains('APK'));
  });

  test('surfaces platform exception message mapping', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'SPLIT_APK_UNSUPPORTED', message: 'split');
    });

    final result = await HomeShareService.shareApp(isOromo: false);
    expect(result.ok, isFalse);
    expect(result.message, contains('split APK'));
  });
}
