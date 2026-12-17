import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../mezmur/data/daily_hymn_reminder_state_provider.dart';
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
        handleNotificationResponse(response);
      },
    );

    _initialized = true;
  }

  @visibleForTesting
  Future<void> handleNotificationResponse(
    NotificationResponse response,
  ) async {
    await dismissNotificationResponse(response);
    _onNotificationTap?.call(response.payload);
  }

  Future<void> dismissNotificationResponse(
    NotificationResponse response,
  ) async {
    final id = response.id;
    if (id != null) {
      await _notifications.cancel(id: id);
      return;
    }

    final payload = normalizePayload(response.payload);
    if (payload != null) {
      await dismissNotificationByPayload(payload);
    }
  }

  @visibleForTesting
  Future<void> dismissNotificationByPayload(String payload) async {
    if (!_initialized) return;
    final targetHymnId = normalizePayload(payload);
    if (targetHymnId == null) return;
    final pending = await _notifications.pendingNotificationRequests();
    for (final request in pending) {
      if (normalizePayload(request.payload) == targetHymnId) {
        await _notifications.cancel(id: request.id);
      }
    }
  }

  /// Returns a trimmed hymn id payload, or null when missing/invalid.
  /// Compatible with legacy "<hymnId>" and "<hymnId>|<slot>" and
  /// "<hymnId>|<slot>|<yyyy-MM-dd>" formats.
  static String? normalizePayload(String? payload) {
    final normalized = payload?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    final pipe = normalized.indexOf('|');
    final hymnId = (pipe >= 0 ? normalized.substring(0, pipe) : normalized).trim();
    if (hymnId.isEmpty) return null;
    return hymnId;
  }

  static DailyHymnSlot? payloadSlot(String? payload) {
    final normalized = payload?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    final parts = normalized.split('|');
    if (parts.length < 2) return null;
    switch (parts[1].trim()) {
      case 'morning':
        return DailyHymnSlot.morning;
      case 'evening':
        return DailyHymnSlot.evening;
      default:
        return null;
    }
  }

  static String? payloadDateKey(String? payload) {
    final normalized = payload?.trim();
    if (normalized == null || normalized.isEmpty) return null;
    final parts = normalized.split('|');
    if (parts.length < 3) return null;
    final date = parts[2].trim();
    return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ? date : null;
  }

  static bool shouldDismissReminderForPayload(
    String? payload, {
    required String todayKey,
  }) {
    final dateKey = payloadDateKey(payload);
    // Legacy/no-date payloads remain compatible.
    if (dateKey == null) return true;
    return dateKey == todayKey;
  }

  static String buildPayload({
    required String hymnId,
    required DailyHymnSlot slot,
    String? dateKey,
  }) {
    final slotName = slot == DailyHymnSlot.morning ? 'morning' : 'evening';
    if (dateKey == null || dateKey.isEmpty) {
      return '$hymnId|$slotName';
    }
    return '$hymnId|$slotName|$dateKey';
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
      if (scheduleMode != AndroidScheduleMode.exactAllowWhileIdle) rethrow;

      debugPrint(
        'Exact alarm scheduling failed, falling back to inexact: $error',
      );

      final pendingAfterFailure = await _notifications.pendingNotificationRequests();
      for (final notification in pendingAfterFailure) {
        if (notification.id >= _notificationIdOffset &&
            notification.id < _notificationIdOffset + 10000000) {
          await _notifications.cancel(id: notification.id);
        }
      }

      await scheduleAll(AndroidScheduleMode.inexactAllowWhileIdle);
    }
  }

  static ({String title, String body}) buildNotificationContent({
    required bool isMorning,
    required bool isOromo,
    required String hymnTitle,
  }) {
    final title = isOromo
        ? (isMorning ? 'Faarfannaa Ganama' : 'Faarfannaa Galgalaa')
        : (isMorning ? 'የጠዋት መዝሙር' : 'የማታ መዝሙር');
    return (title: title, body: hymnTitle);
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
    final content = buildNotificationContent(
      isMorning: isMorning,
      isOromo: isOromo,
      hymnTitle: hymnTitle,
    );

    await _notifications.zonedSchedule(
      id: id,
      scheduledDate: scheduledDate,
      title: content.title,
      body: content.body,
      payload: buildPayload(
        hymnId: hymnId,
        slot: isMorning ? DailyHymnSlot.morning : DailyHymnSlot.evening,
        dateKey: DailyHymnSchedule.dateKey(
          DateTime(scheduledDate.year, scheduledDate.month, scheduledDate.day),
        ),
      ),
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
    final response = await getNotificationLaunchResponse();
    return response?.payload;
  }

  Future<NotificationResponse?> getNotificationLaunchResponse() async {
    if (!_initialized) return null;

    final launchDetails = await _notifications.getNotificationAppLaunchDetails();
    return launchResponseFromDetails(launchDetails);
  }

  @visibleForTesting
  static NotificationResponse? launchResponseFromDetails(
    NotificationAppLaunchDetails? launchDetails,
  ) {
    if (launchDetails?.didNotificationLaunchApp != true) return null;
    return launchDetails?.notificationResponse;
  }
}
