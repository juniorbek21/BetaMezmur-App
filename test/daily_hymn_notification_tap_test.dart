import 'package:betamezmur/features/settings/daily_hymn_notification_service.dart';
import 'package:betamezmur/features/mezmur/data/daily_hymn_reminder_state_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('normalizePayload trims and rejects missing/invalid payloads', () {
    expect(DailyHymnNotificationService.normalizePayload(null), isNull);
    expect(DailyHymnNotificationService.normalizePayload(''), isNull);
    expect(DailyHymnNotificationService.normalizePayload('   '), isNull);
    expect(DailyHymnNotificationService.normalizePayload(' hymn-42 '), 'hymn-42');
  });

  test('legacy and slot payloads remain compatible', () {
    expect(DailyHymnNotificationService.normalizePayload('hymn-42'), 'hymn-42');
    expect(DailyHymnNotificationService.payloadSlot('hymn-42'), isNull);
    expect(DailyHymnNotificationService.payloadDateKey('hymn-42'), isNull);

    const slotOnly = 'hymn-42|morning';
    expect(DailyHymnNotificationService.normalizePayload(slotOnly), 'hymn-42');
    expect(DailyHymnNotificationService.payloadSlot(slotOnly), DailyHymnSlot.morning);
    expect(DailyHymnNotificationService.payloadDateKey(slotOnly), isNull);
  });

  test('new payload includes slot and Addis Ababa calendar date', () {
    final payload = DailyHymnNotificationService.buildPayload(
      hymnId: 'hymn-99',
      slot: DailyHymnSlot.evening,
      dateKey: '2026-03-11',
    );

    expect(payload, 'hymn-99|evening|2026-03-11');
    expect(DailyHymnNotificationService.normalizePayload(payload), 'hymn-99');
    expect(DailyHymnNotificationService.payloadSlot(payload), DailyHymnSlot.evening);
    expect(DailyHymnNotificationService.payloadDateKey(payload), '2026-03-11');
  });

  test('date-boundary payload: dismiss only when payload date matches today', () {
    const oldPayload = 'hymn-99|evening|2026-03-10';
    const todayPayload = 'hymn-99|evening|2026-03-11';
    const legacyPayload = 'hymn-99|evening';
    const todayKey = '2026-03-11';

    expect(
      DailyHymnNotificationService.shouldDismissReminderForPayload(oldPayload, todayKey: todayKey),
      isFalse,
    );
    expect(
      DailyHymnNotificationService.shouldDismissReminderForPayload(todayPayload, todayKey: todayKey),
      isTrue,
    );
    expect(
      DailyHymnNotificationService.shouldDismissReminderForPayload(legacyPayload, todayKey: todayKey),
      isTrue,
    );
  });

  test('NotificationResponse carries hymn payload for warm/cold-start tap handlers', () {
    const warmStart = NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      id: 100000042,
      payload: 'mary-1|morning|2026-03-11',
    );
    const coldStart = NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      id: 100000001,
      payload: 'hymn-99|evening|2026-03-11',
    );
    const invalid = NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      id: 7,
      payload: '   ',
    );

    expect(DailyHymnNotificationService.normalizePayload(warmStart.payload), 'mary-1');
    expect(DailyHymnNotificationService.payloadSlot(warmStart.payload), DailyHymnSlot.morning);
    expect(DailyHymnNotificationService.payloadDateKey(warmStart.payload), '2026-03-11');
    expect(DailyHymnNotificationService.normalizePayload(coldStart.payload), 'hymn-99');
    expect(DailyHymnNotificationService.normalizePayload(invalid.payload), isNull);
  });

  test('cold-start launch details expose original response (id + payload)', () {
    const response = NotificationResponse(
      notificationResponseType: NotificationResponseType.selectedNotification,
      id: 100000001,
      payload: 'hymn-99|evening|2026-03-11',
    );
    const details = NotificationAppLaunchDetails(
      true,
      notificationResponse: response,
    );

    final launchResponse = DailyHymnNotificationService.launchResponseFromDetails(details);

    expect(launchResponse, same(response));
    expect(launchResponse?.id, 100000001);
    expect(launchResponse?.payload, 'hymn-99|evening|2026-03-11');
  });

  test('cold-start launch details are ignored when app was not launched by notification', () {
    const details = NotificationAppLaunchDetails(
      false,
      notificationResponse: NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        id: 100000001,
        payload: 'hymn-99',
      ),
    );

    expect(DailyHymnNotificationService.launchResponseFromDetails(details), isNull);
  });
}
