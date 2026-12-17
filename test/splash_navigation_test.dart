import 'package:betamezmur/core/router/app_router.dart';
import 'package:betamezmur/features/onboarding/data/auth_demo_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _TestAuthNotifier extends AuthDemoNotifier {
  _TestAuthNotifier(this._initial);
  final UserAuthState _initial;
  @override
  UserAuthState build() => _initial;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('auth ready: navigates without replaying a timed splash animation', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authDemoProvider.overrideWith(
          () => _TestAuthNotifier(const UserAuthState(
            isInitialized: true,
            isRegistered: true,
            isSignedIn: true,
            hasSeenWelcome: true,
          )),
        ),
      ],
    );
    addTearDown(container.dispose);

    late GoRouter router;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(builder: (context, ref, _) {
          router = createAppRouter(ref, refreshListenable: ChangeNotifier());
          return MaterialApp.router(routerConfig: router);
        }),
      ),
    );

    await tester.pump();
    await tester.pump();
    expect(router.routeInformationProvider.value.uri.path, '/home');

    // No delayed animation controller should move us later.
    await tester.pump(const Duration(milliseconds: 1200));
    expect(router.routeInformationProvider.value.uri.path, '/home');
  });

  testWidgets('auth not ready: stays on static splash then routes when auth initializes', (tester) async {
    final container = ProviderContainer(
      overrides: [
        authDemoProvider.overrideWith(
          () => _TestAuthNotifier(const UserAuthState(isInitialized: false)),
        ),
      ],
    );
    addTearDown(container.dispose);

    late GoRouter router;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(builder: (context, ref, _) {
          router = createAppRouter(ref, refreshListenable: ChangeNotifier());
          return MaterialApp.router(routerConfig: router);
        }),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    expect(router.routeInformationProvider.value.uri.path, '/splash');

    container.read(authDemoProvider.notifier).state = const UserAuthState(
      isInitialized: true,
      isRegistered: false,
      isSignedIn: false,
      hasSeenWelcome: false,
    );
    await tester.pump();
    await tester.pump();
    expect(router.routeInformationProvider.value.uri.path, '/register');
  });
}
