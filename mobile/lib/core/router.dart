import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/providers/auth_controller.dart';
import '../features/auth/screens/home_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/splash_screen.dart';
import '../features/auth/screens/status_screen.dart';
import '../features/auth/screens/welcome_screen.dart';

/// Where the auth state allows the user to be (GR-01). The app only routes; the backend decides.
String? authRedirect(AuthState auth, String location) {
  const signedOutPages = {'/welcome', '/login'};
  return switch (auth) {
    AuthChecking() || AuthCheckFailed() => location == '/splash' ? null : '/splash',
    SignedOut() => signedOutPages.contains(location) ? null : (location == '/splash' ? '/welcome' : '/login'),
    SignedIn(:final account) when account.needsStatusScreen => location == '/status' ? null : '/status',
    SignedIn() => location == '/home' ? null : '/home',
  };
}

/// Bridges Riverpod auth changes to go_router's refresh.
class _AuthListenable extends ChangeNotifier {
  void notify() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthListenable();
  ref.listen(authControllerProvider, (_, _) => refresh.notify());
  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) => authRedirect(ref.read(authControllerProvider), state.matchedLocation),
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/status', builder: (_, _) => const StatusScreen()),
      GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
