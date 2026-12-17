import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

enum DailyHymnSlot { morning, evening }

class DailyHymnReminderState {
  const DailyHymnReminderState({
    this.morningDismissedDate,
    this.eveningDismissedDate,
  });

  final String? morningDismissedDate;
  final String? eveningDismissedDate;

  bool isDismissed(DailyHymnSlot slot, String localDate) {
    switch (slot) {
      case DailyHymnSlot.morning:
        return morningDismissedDate == localDate;
      case DailyHymnSlot.evening:
        return eveningDismissedDate == localDate;
    }
  }

  DailyHymnReminderState copyWith({
    String? morningDismissedDate,
    String? eveningDismissedDate,
    bool clearMorning = false,
    bool clearEvening = false,
  }) {
    return DailyHymnReminderState(
      morningDismissedDate:
          clearMorning ? null : (morningDismissedDate ?? this.morningDismissedDate),
      eveningDismissedDate:
          clearEvening ? null : (eveningDismissedDate ?? this.eveningDismissedDate),
    );
  }
}

class DailyHymnSchedule {
  static const String timeZoneName = 'Africa/Addis_Ababa';
  static const String fallbackTimeZoneName = 'Africa/Nairobi';
  static bool _timeZoneInitialized = false;

  static void ensureTimeZoneInitialized() {
    if (_timeZoneInitialized) return;
    tz_data.initializeTimeZones();
    final locationName = tz.timeZoneDatabase.locations.containsKey(timeZoneName)
        ? timeZoneName
        : fallbackTimeZoneName;
    tz.setLocalLocation(tz.getLocation(locationName));
    _timeZoneInitialized = true;
  }

  static tz.Location location() {
    ensureTimeZoneInitialized();
    return tz.local;
  }

  static DateTime addisAbabaNow() {
    return tz.TZDateTime.now(location());
  }

  static DateTime calendarDate(DateTime dateTime) {
    return DateTime(dateTime.year, dateTime.month, dateTime.day);
  }

  static DateTime currentLocalCalendarDate() {
    return calendarDate(addisAbabaNow());
  }

  static String dateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String currentLocalDateKey() {
    return dateKey(currentLocalCalendarDate());
  }

  static int dayNumberFor(DateTime calendarDate) {
    return DateTime.utc(
      calendarDate.year,
      calendarDate.month,
      calendarDate.day,
    ).difference(DateTime.utc(2026, 1, 1)).inDays;
  }
}

final dailyHymnReminderStateProvider =
    NotifierProvider<DailyHymnReminderStateNotifier, DailyHymnReminderState>(
  DailyHymnReminderStateNotifier.new,
);

class DailyHymnReminderStateNotifier extends Notifier<DailyHymnReminderState> {
  static const String morningKey = 'daily_hymn_reminder_morning_dismissed_date';
  static const String eveningKey = 'daily_hymn_reminder_evening_dismissed_date';

  bool _loaded = false;
  Future<void>? _loadFuture;

  @override
  DailyHymnReminderState build() {
    _loadFuture = _load();
    return const DailyHymnReminderState();
  }

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    await (_loadFuture ??= _load());
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted) return;
    state = DailyHymnReminderState(
      morningDismissedDate: prefs.getString(morningKey),
      eveningDismissedDate: prefs.getString(eveningKey),
    );
    _loaded = true;
  }

  bool isDismissed(DailyHymnSlot slot, String localDate) {
    return state.isDismissed(slot, localDate);
  }

  Future<void> markDismissed({
    required DailyHymnSlot slot,
    String? localDate,
  }) async {
    await ensureLoaded();
    final date = localDate ?? DailyHymnSchedule.currentLocalDateKey();
    final prefs = await SharedPreferences.getInstance();
    switch (slot) {
      case DailyHymnSlot.morning:
        await prefs.setString(morningKey, date);
        state = state.copyWith(morningDismissedDate: date);
        break;
      case DailyHymnSlot.evening:
        await prefs.setString(eveningKey, date);
        state = state.copyWith(eveningDismissedDate: date);
        break;
    }
  }

  @visibleForTesting
  static String keyForSlot(DailyHymnSlot slot) {
    return slot == DailyHymnSlot.morning ? morningKey : eveningKey;
  }
}
