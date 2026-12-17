import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/settings/presentation/edit_profile_screen.dart';
import '../../features/settings/presentation/about_screen.dart';
import '../../features/settings/presentation/help_feedback_screen.dart';

import '../../features/categories/presentation/catagories_screen.dart';
import '../../features/downloads/presentation/downloads_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/mezmur/presentation/category_hymns_screen.dart';
import '../../features/mezmur/presentation/hymn_reader_screen.dart';
import '../../features/onboarding/data/auth_demo_provider.dart';

import '../../features/onboarding/presentation/registration_screen.dart';
import '../../features/onboarding/presentation/welcome_screen.dart';
import '../../features/onboarding/presentation/forgot_password_screen.dart';
import '../../features/favorites/presentation/favorites_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/notes/presentation/screens/notes_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';

GoRouter createAppRouter(
  WidgetRef ref, {
  required Listenable refreshListenable,
}) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshListenable,

    redirect: (context, state) {
      final auth = ref.read(authDemoProvider);
      final currentPath = state.matchedLocation;

      debugPrint(
        'ROUTER: path=$currentPath, '
        'registered=${auth.isRegistered}, '
        'initialized=${auth.isInitialized}',
      );

      // Wait until authentication initialization is complete.
      if (!auth.isInitialized) {
        if (currentPath == '/splash') return null;
        return '/splash';
      }

      // Let the splash screen control its own navigation.
      if (currentPath == '/splash') return null;

      // Unregistered users can register or recover an existing account.
      if (!auth.isRegistered) {
        if (currentPath == '/register' || currentPath == '/recover') {
          return null;
        }

        return '/register';
      }

      // Registered users should continue through the welcome flow.
      if (currentPath == '/register' || currentPath == '/recover') {
        return '/welcome';
      }

      return null;
    },

    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const _SplashRedirect(),
      ),

      GoRoute(path: '/', redirect: (context, state) => '/home'),

      GoRoute(
        path: '/register',
        name: 'register',
        builder: (context, state) => const RegistrationScreen(),
      ),

      GoRoute(
        path: '/recover',
        name: 'recover',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),

      GoRoute(
        path: '/welcome',
        name: 'welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),

      GoRoute(
        path: '/home',
        name: 'home',
        builder: (context, state) => const HomeScreen(),
      ),

      GoRoute(
        path: '/categories',
        name: 'categories',
        builder: (context, state) => const CategoriesScreen(),
      ),

      GoRoute(
        path: '/categories/:categoryId',
        name: 'category-hymns',
        builder: (context, state) {
          final categoryId = state.pathParameters['categoryId'] ?? 'st-mary';

          return CategoryHymnsScreen(categoryId: categoryId);
        },
      ),

      GoRoute(
        path: '/hymn/:hymnId',
        name: 'hymn-reader',
        builder: (context, state) {
          final hymnId = state.pathParameters['hymnId'] ?? 'mary-1';

          return HymnReaderScreen(
            hymnId: hymnId,
            openedFromFavorites: state.extra == true,
          );
        },
      ),

      GoRoute(
        path: '/favorites',
        name: 'favorites',
        builder: (context, state) => const FavoritesScreen(),
      ),

      GoRoute(
        path: '/notes',
        name: 'notes',
        builder: (context, state) => const NotesScreen(),
      ),

      GoRoute(
        path: '/profile',
        name: 'profile',
        builder: (context, state) => const ProfileScreen(),
      ),

      GoRoute(
        path: '/edit-profile',
        name: 'edit-profile',
        builder: (context, state) => const EditProfileScreen(),
      ),

      GoRoute(
        path: '/settings',
        name: 'settings',
        builder: (context, state) => const SettingsScreen(),
      ),

      GoRoute(
        path: '/help',
        name: 'help',
        builder: (context, state) => const HelpFeedbackScreen(),
      ),

      GoRoute(
        path: '/about',
        name: 'about',
        builder: (context, state) => const AboutScreen(),
      ),

      GoRoute(
        path: '/downloads',
        name: 'downloads',
        builder: (context, state) => const DownloadsScreen(),
      ),
    ],
  );
}

class _SplashRedirect extends ConsumerStatefulWidget {
  const _SplashRedirect();

  @override
  ConsumerState<_SplashRedirect> createState() => _SplashRedirectState();
}

class _SplashRedirectState extends ConsumerState<_SplashRedirect> {
  bool _navigationScheduled = false;

  void _tryNavigate() {
    if (!mounted || _navigationScheduled) return;

    final auth = ref.read(authDemoProvider);
    if (!auth.isInitialized) return;

    _navigationScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final latestAuth = ref.read(authDemoProvider);
      if (!latestAuth.isInitialized) {
        _navigationScheduled = false;
        return;
      }

      if (latestAuth.isRegistered) {
        context.go('/home');
      } else {
        context.go('/register');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authDemoProvider);

    // Native startup branding (logo + letter-by-letter text) is shown once by
    // the Android launch presentation. Keep this route as a non-branded handoff
    // only to avoid a second splash/logo/text screen.
    if (auth.isInitialized) {
      _tryNavigate();
    }

    return const Scaffold(
      backgroundColor: Color(0xFFF1EFF4),
      body: SizedBox.expand(),
    );
  }
}
