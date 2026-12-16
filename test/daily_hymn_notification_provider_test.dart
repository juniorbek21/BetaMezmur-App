import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:betamezmur/features/mezmur/data/daily_hymn_notification_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('loads saved morning/evening settings independently', () async {
    SharedPreferences.setMockInitialValues({
      'daily_hymn_morning_notification': true,
      'daily_hymn_evening_notification': false,
    });

    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(dailyHymnNotificationProvider);
    await container.read(dailyHymnNotificationProvider.notifier).ensureLoaded();

    final state = container.read(dailyHymnNotificationProvider);
    expect(state.morningEnabled, isTrue);
    expect(state.eveningEnabled, isFalse);
  });

  test('persists morning and evening toggles independently', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(dailyHymnNotificationProvider.notifier);
    await notifier.ensureLoaded();

    await notifier.setMorningEnabled(true);
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('daily_hymn_morning_notification'), isTrue);
    expect(prefs.getBool('daily_hymn_evening_notification'), isNull);
    expect(container.read(dailyHymnNotificationProvider).morningEnabled, isTrue);
    expect(container.read(dailyHymnNotificationProvider).eveningEnabled, isFalse);

    await notifier.setEveningEnabled(true);
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('daily_hymn_morning_notification'), isTrue);
    expect(prefs.getBool('daily_hymn_evening_notification'), isTrue);

    await notifier.setMorningEnabled(false);
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('daily_hymn_morning_notification'), isFalse);
    expect(prefs.getBool('daily_hymn_evening_notification'), isTrue);
    expect(container.read(dailyHymnNotificationProvider).morningEnabled, isFalse);
    expect(container.read(dailyHymnNotificationProvider).eveningEnabled, isTrue);
  });
}
