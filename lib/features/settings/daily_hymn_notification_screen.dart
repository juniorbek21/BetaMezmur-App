import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_languages.dart';
import '../../../core/constants/language_provider.dart';
import '../mezmur/data/daily_hymn_notification_provider.dart';
import '../mezmur/providers/content_all_hymns_provider.dart';
import 'daily_hymn_notification_service.dart';

class DailyHymnNotificationScreen extends ConsumerStatefulWidget {
  const DailyHymnNotificationScreen({super.key});

  @override
  ConsumerState<DailyHymnNotificationScreen> createState() =>
      _DailyHymnNotificationScreenState();
}

class _DailyHymnNotificationScreenState
    extends ConsumerState<DailyHymnNotificationScreen> {
  bool _isUpdating = false;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _updateNotification({
    required bool isMorning,
    required bool enabled,
    required bool isOromo,
  }) async {
    if (_isUpdating || !_isAndroid) return;

    setState(() => _isUpdating = true);

    final service = DailyHymnNotificationService.instance;
    final notifier = ref.read(dailyHymnNotificationProvider.notifier);
    final previousSettings = ref.read(dailyHymnNotificationProvider);

    try {
      var exactAlarmsGranted = true;

      if (enabled) {
        await service.initialize(onNotificationTap: (_) {});

        final permissionStatus = await service.requestPermissions();

        if (!permissionStatus.notificationsGranted) {
          if (!mounted) return;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isOromo
                    ? "Hayyamni beeksisaa hin kennamne. Mee qindaa'ina Android keessatti beeksisa eeyyami."
                    : '?????? ??? ??????? ???? ?Android ????? ??? ?????? ?????',
              ),
            ),
          );

          return;
        }

        exactAlarmsGranted = permissionStatus.exactAlarmsGranted;

        if (!exactAlarmsGranted && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                isOromo
                    ? "Hayyamni sa'aatii sirrii hin kennamne. Beeksisni ni hojjetaa, garuu yeroo muraasa duubatti harkifachuu danda'a."
                    : '?????? ??? ??? ??????? ?????? ???? ?? ??? ???? ?????',
              ),
            ),
          );
        }
      }

      if (isMorning) {
        await notifier.setMorningEnabled(enabled);
      } else {
        await notifier.setEveningEnabled(enabled);
      }

      final settings = ref.read(dailyHymnNotificationProvider);
      final hymns = await ref.read(contentAllHymnsProvider.future);

      await service.syncNotifications(
        morningEnabled: settings.morningEnabled,
        eveningEnabled: settings.eveningEnabled,
        isOromo: isOromo,
        hymns: hymns,
        exactAlarmsGranted: exactAlarmsGranted,
      );
    } catch (error, stackTrace) {
      debugPrint('Daily Hymn notification update failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      // Restore the previous setting if scheduling fails.
      try {
        if (isMorning) {
          await notifier.setMorningEnabled(previousSettings.morningEnabled);
        } else {
          await notifier.setEveningEnabled(previousSettings.eveningEnabled);
        }

        final hymns = await ref.read(contentAllHymnsProvider.future);
        await service.syncNotifications(
          morningEnabled: previousSettings.morningEnabled,
          eveningEnabled: previousSettings.eveningEnabled,
          isOromo: isOromo,
          hymns: hymns,
        );
      } catch (rollbackError) {
        debugPrint('Notification rollback failed: $rollbackError');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isOromo
                  ? "Beeksisa jijjiiruun hin danda'amne. Mee yeroo muraasa booda irra deebi'i yaali."
                  : '??????? ???? ??????? ???? ??? ???? ????? ?????',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(dailyHymnNotificationProvider);
    final language = ref.watch(languageProvider);
    final isOromo = language == AppLanguage.oromo;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(isOromo ? 'Beeksisa Faarfannaa Guyyaa' : 'የዕለት መዝሙር ማሳወቂያ'),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notifications_active_outlined,
                    color: colors.primary,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isOromo
                          ? 'Beeksisa ganamaa fi galgalaa argadha. Yeroo barbaaddaan tokko tokkoon banachuu ykn cufuu dandeessu.'
                          : 'የጠዋትና የማታ ዕለታዊ የመዝሙር ማሳወቂያዎችን ያግኙ። እያንዳንዱን በተናጠል ማብራት ወይም ማጥፋት ይችላሉ።',
                      style: const TextStyle(height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            isOromo ? 'Yeroo beeksisaa' : 'የማሳወቂያ ሰዓት',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),

          if (!_isAndroid)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.phone_android, color: colors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        isOromo
                            ? 'Beeksisni guyyaa appii Android BetaMezmur irratti qofa  hojjeta. Mee appicha bilbila Android irratti fayyadama.'
                            : 'የዕለት መዝሙር ማሳወቂያ በAndroid BetaMezmur መተግበሪያ ላይ ብቻ ይሰራል። እባክዎ መተግበሪያውን በAndroid ስልክ ላይ ይጠቀሙ።',
                        style: const TextStyle(height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    secondary: Icon(
                      Icons.wb_sunny_outlined,
                      color: colors.primary,
                    ),
                    title: Text(isOromo ? 'Faaruu Ganamaa' : 'የጠዋት መዝሙር'),
                    subtitle: Text(isOromo ? 'Ganama 12:00' : 'ጠዋት 12:00'),
                    value: settings.morningEnabled,
                    onChanged: _isUpdating
                        ? null
                        : (value) => _updateNotification(
                            isMorning: true,
                            enabled: value,
                            isOromo: isOromo,
                          ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: Icon(
                      Icons.nightlight_outlined,
                      color: colors.primary,
                    ),
                    title: Text(isOromo ? 'Faaruu Galgalaa' : 'የማታ መዝሙር'),
                    subtitle: Text(isOromo ? 'Galgala 12:00' : 'ማታ 12:00'),
                    value: settings.eveningEnabled,
                    onChanged: _isUpdating
                        ? null
                        : (value) => _updateNotification(
                            isMorning: false,
                            enabled: value,
                            isOromo: isOromo,
                          ),
                  ),
                ],
              ),
            ),

          if (_isUpdating) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }
}
