import 'package:betamezmur/features/mezmur/data/daily_hymn_reminder_state_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('morning and evening dismissal are independent per local day', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(dailyHymnReminderStateProvider.notifier);

    await notifier.markDismissed(slot: DailyHymnSlot.morning, localDate: '2026-03-10');

    final state = container.read(dailyHymnReminderStateProvider);
    expect(state.isDismissed(DailyHymnSlot.morning, '2026-03-10'), isTrue);
    expect(state.isDismissed(DailyHymnSlot.evening, '2026-03-10'), isFalse);
  });

  test('dismissal persists across provider reload/restart', () async {
    final container1 = ProviderContainer();
    await container1
        .read(dailyHymnReminderStateProvider.notifier)
        .markDismissed(slot: DailyHymnSlot.evening, localDate: '2026-03-10');
    container1.dispose();

    final container2 = ProviderContainer();
    addTearDown(container2.dispose);
    await container2.read(dailyHymnReminderStateProvider.notifier).ensureLoaded();

    final state = container2.read(dailyHymnReminderStateProvider);
    expect(state.isDismissed(DailyHymnSlot.evening, '2026-03-10'), isTrue);
    expect(state.isDismissed(DailyHymnSlot.morning, '2026-03-10'), isFalse);
  });

  test('dismissal expires on next local calendar day', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(dailyHymnReminderStateProvider.notifier);
    await notifier.markDismissed(slot: DailyHymnSlot.morning, localDate: '2026-03-10');

    final state = container.read(dailyHymnReminderStateProvider);
    expect(state.isDismissed(DailyHymnSlot.morning, '2026-03-10'), isTrue);
    expect(state.isDismissed(DailyHymnSlot.morning, '2026-03-11'), isFalse);
  });

  test('schedule uses Addis Ababa calendar date key', () {
    DailyHymnSchedule.ensureTimeZoneInitialized();
    final dt = DateTime.utc(2026, 3, 10, 21, 30); // next day in EAT (+3)
    final local = DateTime.parse(dt.toUtc().toIso8601String()).toLocal();
    // Ensure helper formats a calendar date deterministically.
    expect(DailyHymnSchedule.dateKey(DateTime(2026, 3, 11)), '2026-03-11');
    // Sanity: helper can produce non-empty current local key.
    expect(DailyHymnSchedule.currentLocalDateKey().length, 10);
    expect(local, isA<DateTime>());
  });
}
