import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../mezmur/domain/content_models.dart';

class DailyHymnPermissionStatus {
  const DailyHymnPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmsGranted,
    required this.unsupported,
  });

  final bool notificationsGranted;
  final bool exactAlarmsGranted;
  final bool unsupported;

  bool get canSchedule => notificationsGranted && exactAlarmsGranted;
}

class DailyHymnNotificationService {
  DailyHymnNotificationService._();

  static final DailyHymnNotificationService instance =
      DailyHymnNotificationService._();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static const int _notificationIdOffset = 100000000;
  static const int _scheduleDays = 30;

  static const String _timeZoneName = 'Africa/Addis_Ababa';
  static const String _fallbackTimeZoneName = 'Africa/Nairobi';

  bool _initialized = false;
  bool _timeZoneInitialized = false;

  void Function(String? payload)? _onNotificationTap;

  bool get _isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void _ensureTimeZoneInitialized() {
    if (_timeZoneInitialized) return;

    tz_data.initializeTimeZones();

    final locationName = tz.timeZoneDatabase.locations.containsKey(_timeZoneName)
        ? _timeZoneName
        : _fallbackTimeZoneName;
    tz.setLocalLocation(tz.getLocation(locationName));

    _timeZoneInitialized = true;
  }

  Future<void> initialize({
    required void Function(String? payload) onNotificationTap,
  }) async {
    if (!_isSupportedPlatform || _initialized) return;

    _onNotificationTap = onNotificationTap;
    _ensureTimeZoneInitialized();

    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await _notifications.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (response) {
        _onNotificationTap?.call(response.payload);
      },
    );

    _initialized = true;
  }

  Future<DailyHymnPermissionStatus> requestPermissions() async {
    if (!_isSupportedPlatform) {
      return const DailyHymnPermissionStatus(
        notificationsGranted: false,
        exactAlarmsGranted: false,
        unsupported: true,
      );
    }

    if (!_initialized) {
      throw StateError('Daily Hymn notifications must be initialized first.');
    }

    final android = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (android == null) {
      return const DailyHymnPermissionStatus(
        notificationsGranted: false,
        exactAlarmsGranted: false,
        unsupported: true,
      );
    }

    final notificationsGranted =
        await android.requestNotificationsPermission() ?? true;
    final exactAlarmsGranted =
        await android.requestExactAlarmsPermission() ?? true;

    return DailyHymnPermissionStatus(
      notificationsGranted: notificationsGranted,
      exactAlarmsGranted: exactAlarmsGranted,
      unsupported: false,
    );
  }

  Future<void> syncNotifications({
    required bool morningEnabled,
    required bool eveningEnabled,
    required bool isOromo,
    required List<HymnItem> hymns,
    bool exactAlarmsGranted = true,
  }) async {
    if (!_initialized) {
      throw StateError('Daily Hymn notifications must be initialized first.');
    }

    _ensureTimeZoneInitialized();

    // Cancel previously scheduled Daily Hymn notifications only.
    final pending = await _notifications.pendingNotificationRequests();

    for (final notification in pending) {
      if (notification.id >= _notificationIdOffset &&
          notification.id < _notificationIdOffset + 10000000) {
        await _notifications.cancel(id: notification.id);
      }
    }

    if (!morningEnabled && !eveningEnabled) return;

    if (hymns.length < 2) {
      throw StateError(
        'At least two live hymns are required for daily notifications.',
      );
    }

    final now = tz.TZDateTime.now(tz.local);
    final scheduleMode = exactAlarmsGranted
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    Future<void> scheduleAll(AndroidScheduleMode mode) async {
      for (var day = 0; day < _scheduleDays; day++) {
        final date = DateTime(now.year, now.month, now.day + day);

        final dayNumber = DateTime.utc(
          date.year,
          date.month,
          date.day,
        ).difference(DateTime.utc(2026, 1, 1)).inDays;

        final morningIndex = dayNumber % hymns.length;
        final eveningIndex = (morningIndex + 1) % hymns.length;

        final morningHymn = hymns[morningIndex];
        final eveningHymn = hymns[eveningIndex];

        if (morningEnabled) {
          final morningTime = tz.TZDateTime(
            tz.local,
            date.year,
            date.month,
            date.day,
            6,
          );

          if (morningTime.isAfter(now)) {
            await _scheduleHymn(
              id: _notificationId(date, false),
              scheduledDate: morningTime,
              hymnId: morningHymn.id,
              hymnNumber: morningHymn.hymnNumber,
              hymnTitle: isOromo
                  ? morningHymn.oromoTitle
                  : morningHymn.amharicTitle,
              isMorning: true,
              isOromo: isOromo,
              androidScheduleMode: mode,
            );
          }
        }

        if (eveningEnabled) {
          final eveningTime = tz.TZDateTime(
            tz.local,
            date.year,
            date.month,
            date.day,
            18,
          );

          if (eveningTime.isAfter(now)) {
            await _scheduleHymn(
              id: _notificationId(date, true),
              scheduledDate: eveningTime,
              hymnId: eveningHymn.id,
              hymnNumber: eveningHymn.hymnNumber,
              hymnTitle: isOromo
                  ? eveningHymn.oromoTitle
                  : eveningHymn.amharicTitle,
              isMorning: false,
              isOromo: isOromo,
              androidScheduleMode: mode,
            );
          }
        }
      }
    }

    try {
      await scheduleAll(scheduleMode);
    } catch (error) {
      if (scheduleMode == AndroidScheduleMode.exactAllowWhileIdle) {
        // Retry with inexact scheduling when exact alarms are not permitted.
        final pendingAfterFailure = await _notifications.pendingNotificationRequests();
        for (final notification in pendingAfterFailure) {
          if (notification.id >= _notificationIdOffset &&
              notification.id < _notificationIdOffset + 10000000) {
            await _notifications.cancel(id: notification.id);
          }
        }
        await scheduleAll(AndroidScheduleMode.inexactAllowWhileIdle);
        return;
      }
      rethrow;
    }
  }

  Future<List<PendingNotificationRequest>> pendingDailyHymnNotifications() async {
    if (!_initialized) return const <PendingNotificationRequest>[];
    final pending = await _notifications.pendingNotificationRequests();
    return pending
        .where(
          (notification) =>
              notification.id >= _notificationIdOffset &&
              notification.id < _notificationIdOffset + 10000000,
        )
        .toList(growable: false);
  }

  Future<void> _scheduleHymn({
    required int id,
    required tz.TZDateTime scheduledDate,
    required String hymnId,
    required int hymnNumber,
    required String hymnTitle,
    required bool isMorning,
    required bool isOromo,
    required AndroidScheduleMode androidScheduleMode,
  }) async {
    final notificationTitle = isOromo
        ? (isMorning ? 'Faaruu Ganamaa' : 'Faaruu Galgalaa')
        : (isMorning ? 'የጠዋት መዝሙር' : 'የማታ መዝሙር');

    final notificationBody = isOromo
        ? 'Faaruu Lakkoofsa $hymnNumber: $hymnTitle'
        : 'መዝሙር ቁጥር $hymnNumber: $hymnTitle';

    await _notifications.zonedSchedule(
      id: id,
      scheduledDate: scheduledDate,
      title: notificationTitle,
      body: notificationBody,
      payload: hymnId,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_hymn_notifications',
          'Daily Hymn',
          channelDescription: 'Morning and evening daily hymn reminders',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      androidScheduleMode: androidScheduleMode,
    );
  }

  int _notificationId(DateTime date, bool isEvening) {
    final dayNumber =
        DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;

    return _notificationIdOffset + (dayNumber * 2) + (isEvening ? 1 : 0);
  }

  Future<String?> getNotificationLaunchPayload() async {
    if (!_initialized) return null;

    final launchDetails = await _notifications
        .getNotificationAppLaunchDetails();

    if (launchDetails?.didNotificationLaunchApp != true) {
      return null;
    }

    return launchDetails?.notificationResponse?.payload;
  }
}
