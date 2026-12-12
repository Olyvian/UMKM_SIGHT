import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/pages/forgot_password_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/onboarding_page.dart';
import '../../features/auth/presentation/pages/register_page.dart';
import '../../features/auth/presentation/pages/reset_password_page.dart';
import '../../presentasion/screens/home_screens.dart';
import '../../features/splash/presentation/pages/splash_page.dart';

abstract final class AppRoutes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const resetPassword = '/reset-password';
  static const dashboard = '/dashboard';
}

/// Router aplikasi. Perpindahan halaman mengikuti status [AuthBloc]:
///
/// - Saat dibuka, Splash memeriksa sesi tersimpan (status `unknown`).
/// - Belum login: hanya Login, Register, dan Lupa Kata Sandi yang boleh
///   dibuka; halaman lain (termasuk yang ditambahkan nanti) otomatis
///   dialihkan ke Login.
/// - Sudah login (sesi masih tersimpan): langsung ke Dashboard; Login,
///   Register, Lupa Kata Sandi, dan Splash tidak dapat dibuka lagi.
/// - Halaman atur kata sandi baru (`/reset-password`) selalu boleh dibuka:
///   halaman itu yang memeriksa sendiri apakah sesi pemulihan masih ada.
class AppRouter {
  AppRouter(this._authBloc, {String initialLocation = AppRoutes.splash})
      : _splashCompleted = initialLocation != AppRoutes.splash {
    _refresh = _GoRouterRefreshStream(_authBloc.stream);
    router = GoRouter(
      initialLocation: initialLocation,
      refreshListenable: _refresh,
      redirect: _redirect,
      routes: [
        GoRoute(
          path: AppRoutes.splash,
          builder: (context, state) => SplashPage(
            onFinished: completeSplash,
          ),
        ),
        GoRoute(
          path: AppRoutes.onboarding,
          builder: (context, state) => const OnboardingPage(),
        ),
        GoRoute(
          path: AppRoutes.login,
          builder: (context, state) => const LoginPage(),
        ),
        GoRoute(
          path: AppRoutes.register,
          builder: (context, state) => const RegisterPage(),
        ),
        GoRoute(
          path: AppRoutes.forgotPassword,
          builder: (context, state) => const ForgotPasswordPage(),
        ),
        GoRoute(
          path: AppRoutes.resetPassword,
          builder: (context, state) => const ResetPasswordPage(),
        ),
        GoRoute(
          path: AppRoutes.dashboard,
          builder: (context, state) => const HomeScreens(),
        ),
      ],
    );
  }

  final AuthBloc _authBloc;
  late final _GoRouterRefreshStream _refresh;
  late final GoRouter router;
  bool _splashCompleted;

  void completeSplash() {
    if (_splashCompleted) return;
    _splashCompleted = true;
    _refresh.trigger();
  }

  String? _redirect(BuildContext context, GoRouterState state) {
    final location = state.matchedLocation;
    // Sesi pemulihan kata sandi bukan Login biasa: jangan dialihkan ke
    // Dashboard sebelum pengguna menyimpan kata sandi baru.
    if (location == AppRoutes.resetPassword) return null;

    // Tahan di Splash hingga animasi motion logo selesai diputar.
    if (!_splashCompleted && location == AppRoutes.splash) return null;

    const publicRoutes = {
      AppRoutes.onboarding,
      AppRoutes.login,
      AppRoutes.register,
      AppRoutes.forgotPassword,
    };

    switch (_authBloc.state.status) {
      case AuthStatus.unknown:
        return location == AppRoutes.splash ? null : AppRoutes.splash;
      case AuthStatus.authenticated:
        final isGate =
            publicRoutes.contains(location) || location == AppRoutes.splash;
        return isGate ? AppRoutes.dashboard : null;
      case AuthStatus.unauthenticated:
        // Saat baru keluar dari Splash, tampilkan Onboarding 3 slide dulu.
        if (location == AppRoutes.splash) return AppRoutes.onboarding;
        // Default-deny: selain rute publik, semua halaman wajib login.
        return publicRoutes.contains(location) ? null : AppRoutes.login;
    }
  }

  void dispose() {
    router.dispose();
    _refresh.dispose();
  }
}

class _GoRouterRefreshStream extends ChangeNotifier {
  _GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  void trigger() => notifyListeners();

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
