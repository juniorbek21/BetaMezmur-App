import 'dart:async';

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
import 'features/mezmur/data/daily_hymn_provider.dart';
import 'features/mezmur/data/daily_hymn_reminder_state_provider.dart';
import 'features/mezmur/providers/content_all_hymns_provider.dart';
import 'features/settings/daily_hymn_notification_service.dart';

void main() {
  debugPrint('[Startup +0ms] main() started');
  runApp(const ProviderScope(child: BetaMezmurApp()));
}

class BetaMezmurApp extends ConsumerStatefulWidget {
  const BetaMezmurApp({super.key});

  @override
  ConsumerState<BetaMezmurApp> createState() => _BetaMezmurAppState();
}

class _BetaMezmurAppState extends ConsumerState<BetaMezmurApp> {
  final _routerRefresh = _RouterRefreshNotifier();
  final Stopwatch _startupWatch = Stopwatch()..start();

  late final ProviderSubscription<UserAuthState> _authSubscription;

  late final ProviderSubscription<DailyHymnNotificationSettings>
  _notificationSubscription;

  late final ProviderSubscription<AppLanguage> _languageSubscription;

  late final router = createAppRouter(ref, refreshListenable: _routerRefresh);

  bool _notificationServiceReady = false;
  bool _backgroundTasksStarted = false;
  String? _pendingNotificationHymnId;

  void _startupLog(String message) {
    debugPrint('[Startup +${_startupWatch.elapsedMilliseconds}ms] $message');
  }

  @override
  void initState() {
    super.initState();

    _startupLog('initState() started');

    _authSubscription = ref.listenManual<UserAuthState>(authDemoProvider, (
      previous,
      next,
    ) {
      if (previous?.isInitialized != next.isInitialized ||
          previous?.isRegistered != next.isRegistered) {
        _startupLog(
          'auth state: initialized=${next.isInitialized} registered=${next.isRegistered} signedIn=${next.isSignedIn}',
        );
      }
      _routerRefresh.refresh();
      _flushPendingNotificationNavigation();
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

      _startupLog('post-frame callback: starting essential startup');
      await _initializeEssentialServices();
    });
  }

  Future<void> _initializeEssentialServices() async {
    _startupLog('essential initialization started');

    // Initialize Notes database provider (lazy DB open; do not block on network).
    try {
      ref.read(appDatabaseProvider);
      _startupLog('notes database provider ready');
    } catch (error, stackTrace) {
      debugPrint('Notes database initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    // Load saved preferences needed for UI/notifications in parallel.
    try {
      final notificationNotifier = ref.read(dailyHymnNotificationProvider.notifier);
      await Future.wait<void>([
        notificationNotifier.ensureLoaded(),
        ref.read(languageProvider.notifier).ensureLoaded(),
      ]);
      _startupLog('local preferences loaded');
    } catch (error, stackTrace) {
      debugPrint('Preference loading failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    _startupLog('first usable screen unblocked (auth/router controls access)');
    _startBackgroundStartupTasks();

    // Initialize notifications off the critical path; preserve cold-start tap.
    unawaited(_initializeNotificationService());
  }

  Future<void> _initializeNotificationService() async {
    final service = DailyHymnNotificationService.instance;
    try {
      _startupLog('notification service init started');
      await service.initialize(onNotificationTap: _handleNotificationTap);
      if (!mounted) return;
      _notificationServiceReady = true;
      _startupLog('notification service initialized');

      final launchResponse = await service.getNotificationLaunchResponse();
      if (!mounted) return;

      if (launchResponse != null) {
        _startupLog('cold-start notification launch payload detected');
        await service.dismissNotificationResponse(launchResponse);
        if (!mounted) return;
        await _markDailyReminderOpenedFromPayload(launchResponse.payload);
        if (!mounted) return;
        _handleNotificationTap(launchResponse.payload);
      } else {
        // Service may be ready after startup sync started; ensure we resync.
        await _syncDailyNotifications();
      }
    } catch (error, stackTrace) {
      debugPrint('[Startup +${_startupWatch.elapsedMilliseconds}ms] notification init failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  void _startBackgroundStartupTasks() {
    if (_backgroundTasksStarted || !mounted) return;
    _backgroundTasksStarted = true;
    unawaited(_runBackgroundStartupTasks());
  }

  Future<void> _runBackgroundStartupTasks() async {
    _startupLog('background startup tasks started');

    // Schedule notifications from cached local content first (no network wait).
    await _syncDailyNotifications();

    // Sync remote content in background. Cached local content remains usable.
    bool synced = false;
    try {
      _startupLog('content sync started');
      await ref.read(contentSyncProvider.future);
      synced = true;
      _startupLog('content sync completed');
      try {
        final counts = await ref.read(contentRepositoryProvider).getContentCounts();
        debugPrint('[Startup +${_startupWatch.elapsedMilliseconds}ms] local content counts: $counts');
      } catch (_) {}
    } catch (error, stackTrace) {
      debugPrint('[Startup +${_startupWatch.elapsedMilliseconds}ms] content sync failed (cached content remains available): $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    if (!mounted) return;
    if (synced) {
      // Refresh hymns so next reads/schedules see synced content.
      ref.invalidate(contentAllHymnsProvider);
      ref.invalidate(dailyHymnsProvider);
      await _syncDailyNotifications();
    }
    _startupLog('background startup tasks finished');
  }

  void _handleNotificationTap(String? payload) {
    final hymnId = DailyHymnNotificationService.normalizePayload(payload);
    if (!mounted || hymnId == null) return;

    _markDailyReminderOpenedFromPayload(payload);
    _pendingNotificationHymnId = hymnId;
    _flushPendingNotificationNavigation();
  }

  Future<void> _markDailyReminderOpenedFromPayload(String? payload) async {
    final hymnId = DailyHymnNotificationService.normalizePayload(payload);
    if (!mounted || hymnId == null) return;

    final todayKey = DailyHymnSchedule.currentLocalDateKey();
    if (!DailyHymnNotificationService.shouldDismissReminderForPayload(
      payload,
      todayKey: todayKey,
    )) {
      // Old scheduled notification: open the hymn but do not dismiss today's reminder.
      return;
    }

    var slot = DailyHymnNotificationService.payloadSlot(payload);
    if (slot == null) {
      try {
        final daily = ref.read(dailyHymnsProvider).asData?.value ??
            await ref.read(dailyHymnsProvider.future);
        slot = dailyHymnSlotForId(daily, hymnId);
      } catch (_) {
        // If daily hymns cannot be resolved, do not guess the slot.
      }
    }
    if (slot == null || !mounted) return;

    await ref
        .read(dailyHymnReminderStateProvider.notifier)
        .markDismissed(slot: slot, localDate: todayKey);
  }

  void _flushPendingNotificationNavigation() {
    final hymnId = _pendingNotificationHymnId;
    if (!mounted || hymnId == null) return;

    final auth = ref.read(authDemoProvider);
    if (!auth.isInitialized) return;

    // Preserve destination while existing access rules require registration.
    if (!auth.isRegistered) return;

    final target = '/hymn/$hymnId';
    final current = router.routeInformationProvider.value.uri.path;
    if (current == target) {
      _pendingNotificationHymnId = null;
      return;
    }
    router.go(target);
  }

  Future<void> _syncDailyNotifications() async {
    if (!_notificationServiceReady || !mounted) return;

    final settings = ref.read(dailyHymnNotificationProvider);
    final language = ref.read(languageProvider);

    try {
      _startupLog('notification sync started');
      // Get hymns from the live backend content provider.
      final hymns = await ref.read(contentAllHymnsProvider.future);

      if (!mounted) return;

      await DailyHymnNotificationService.instance.syncNotifications(
        morningEnabled: settings.morningEnabled,
        eveningEnabled: settings.eveningEnabled,
        isOromo: language == AppLanguage.oromo,
        hymns: hymns,
      );
      _startupLog('notification sync completed');
    } catch (error, stackTrace) {
      debugPrint('[Startup +${_startupWatch.elapsedMilliseconds}ms] daily hymn notification scheduling failed: $error');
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
