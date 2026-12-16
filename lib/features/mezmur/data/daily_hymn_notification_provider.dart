import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final dailyHymnNotificationProvider =
    NotifierProvider<
      DailyHymnNotificationNotifier,
      DailyHymnNotificationSettings
    >(DailyHymnNotificationNotifier.new);

class DailyHymnNotificationSettings {
  final bool morningEnabled;
  final bool eveningEnabled;

  const DailyHymnNotificationSettings({
    this.morningEnabled = false,
    this.eveningEnabled = false,
  });

  DailyHymnNotificationSettings copyWith({
    bool? morningEnabled,
    bool? eveningEnabled,
  }) {
    return DailyHymnNotificationSettings(
      morningEnabled: morningEnabled ?? this.morningEnabled,
      eveningEnabled: eveningEnabled ?? this.eveningEnabled,
    );
  }
}

class DailyHymnNotificationNotifier
    extends Notifier<DailyHymnNotificationSettings> {
  static const String _morningKey = 'daily_hymn_morning_notification';
  static const String _eveningKey = 'daily_hymn_evening_notification';

  bool _userChangedSettings = false;
  Future<void>? _loadFuture;

  @override
  DailyHymnNotificationSettings build() {
    _loadFuture = _loadSavedSettings();
    return const DailyHymnNotificationSettings();
  }

  Future<void> ensureLoaded() async {
    await (_loadFuture ?? Future<void>.value());
  }

  Future<void> _loadSavedSettings() async {
    final preferences = await SharedPreferences.getInstance();

    if (!ref.mounted || _userChangedSettings) return;

    state = DailyHymnNotificationSettings(
      morningEnabled: preferences.getBool(_morningKey) ?? false,
      eveningEnabled: preferences.getBool(_eveningKey) ?? false,
    );
  }

  Future<void> setMorningEnabled(bool enabled) async {
    _userChangedSettings = true;

    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_morningKey, enabled);

    state = state.copyWith(morningEnabled: enabled);
  }

  Future<void> setEveningEnabled(bool enabled) async {
    _userChangedSettings = true;

    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_eveningKey, enabled);

    state = state.copyWith(eveningEnabled: enabled);
  }
}
