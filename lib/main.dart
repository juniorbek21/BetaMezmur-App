import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_languages.dart';
import 'core/constants/language_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';

import 'data/repositories/content_sync_provider.dart';
import 'data/repositories/content_repository_provider.dart';

import 'features/notes/data/local/app_database_provider.dart';
import 'features/onboarding/data/auth_demo_provider.dart';
import 'features/mezmur/data/daily_hymn_notification_provider.dart';
import 'features/mezmur/providers/content_all_hymns_provider.dart';
import 'features/settings/daily_hymn_notification_service.dart';

void main() {
  debugPrint('BETA MEZMUR: main() started');
  runApp(const ProviderScope(child: BetaMezmurApp()));
}

class BetaMezmurApp extends ConsumerStatefulWidget {
  const BetaMezmurApp({super.key});

  @override
  ConsumerState<BetaMezmurApp> createState() => _BetaMezmurAppState();
}

class _BetaMezmurAppState extends ConsumerState<BetaMezmurApp> {
  final _routerRefresh = _RouterRefreshNotifier();

  late final ProviderSubscription<UserAuthState> _authSubscription;

  late final ProviderSubscription<DailyHymnNotificationSettings>
  _notificationSubscription;

  late final ProviderSubscription<AppLanguage> _languageSubscription;

  late final router = createAppRouter(ref, refreshListenable: _routerRefresh);

  bool _notificationServiceReady = false;

  @override
  void initState() {
    super.initState();

    debugPrint('BETA MEZMUR: initState() started');

    _authSubscription = ref.listenManual<UserAuthState>(authDemoProvider, (
      previous,
      next,
    ) {
      _routerRefresh.refresh();
    });

    _notificationSubscription = ref.listenManual<DailyHymnNotificationSettings>(
      dailyHymnNotificationProvider,
      (previous, next) {
        _syncDailyNotifications();
      },
    );

    _languageSubscription = ref.listenManual<AppLanguage>(languageProvider, (
      previous,
      next,
    ) {
      _syncDailyNotifications();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      debugPrint('BETA MEZMUR: POST FRAME CALLBACK STARTED');

      await _initializeAppServices();
    });
  }

  Future<void> _initializeAppServices() async {
    debugPrint('BETA MEZMUR: APP INITIALIZATION STARTED');

    // Initialize Notes database.
    try {
      debugPrint('BETA MEZMUR: Initializing Notes database');

      ref.read(appDatabaseProvider);

      debugPrint('BETA MEZMUR: Notes database provider initialized');
    } catch (error, stackTrace) {
      debugPrint('Notes database initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    // Synchronize hymn content with the backend.
    // Existing local content remains available if synchronization fails.
    try {
      debugPrint('BETA MEZMUR: Starting hymn content synchronization');

      await ref.read(contentSyncProvider.future);

      debugPrint('BETA MEZMUR: Hymn content synchronization completed');

      final counts = await ref
          .read(contentRepositoryProvider)
          .getContentCounts();

      debugPrint('BETA MEZMUR LOCAL CONTENT COUNTS: $counts');
    } catch (error, stackTrace) {
      debugPrint('BETA MEZMUR: Hymn content synchronization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    // Load saved notification and language preferences.
    debugPrint('BETA MEZMUR: Loading preferences');

    ref.read(languageProvider);
    final notificationNotifier = ref.read(dailyHymnNotificationProvider.notifier);
    await notificationNotifier.ensureLoaded();

    final service = DailyHymnNotificationService.instance;

    try {
      debugPrint('BETA MEZMUR: Initializing notification service');

      await service.initialize(onNotificationTap: _handleNotificationTap);

      if (!mounted) return;

      _notificationServiceReady = true;

      final launchPayload = await service.getNotificationLaunchPayload();

      if (!mounted) return;

      if (launchPayload != null && launchPayload.isNotEmpty) {
        _handleNotificationTap(launchPayload);
      }

      await _syncDailyNotifications();

      debugPrint('BETA MEZMUR: App services initialization completed');
    } catch (error, stackTrace) {
      debugPrint('Daily Hymn notification initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  void _handleNotificationTap(String? payload) {
    if (!mounted || payload == null || payload.isEmpty) return;

    router.go('/hymn/$payload');
  }

  Future<void> _syncDailyNotifications() async {
    if (!_notificationServiceReady || !mounted) return;

    final settings = ref.read(dailyHymnNotificationProvider);
    final language = ref.read(languageProvider);

    try {
      // Get hymns from the live backend content provider.
      final hymns = await ref.read(contentAllHymnsProvider.future);

      if (!mounted) return;

      await DailyHymnNotificationService.instance.syncNotifications(
        morningEnabled: settings.morningEnabled,
        eveningEnabled: settings.eveningEnabled,
        isOromo: language == AppLanguage.oromo,
        hymns: hymns,
      );
    } catch (error, stackTrace) {
      debugPrint('Daily Hymn notification scheduling failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  @override
  void dispose() {
    _authSubscription.close();
    _notificationSubscription.close();
    _languageSubscription.close();

    router.dispose();
    _routerRefresh.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);

    return MaterialApp.router(
      title: 'BetaMezmur',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() {
    notifyListeners();
  }
}
