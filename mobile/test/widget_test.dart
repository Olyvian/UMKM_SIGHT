import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:umkm_sight/core/storage/session_storage.dart';
import 'package:umkm_sight/features/auth/data/repositories/auth_repository.dart';
import 'package:umkm_sight/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:umkm_sight/features/auth/presentation/pages/login_page.dart';

void main() {
  testWidgets('halaman login menampilkan form masuk', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final sessionStorage = SessionStorage(prefs);
    final client = SupabaseClient(
      'https://example.supabase.co',
      'publishable-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final authRepository = AuthRepository(
      client: client,
      sessionStorage: sessionStorage,
    );

    final loginApp = RepositoryProvider.value(
      value: authRepository,
      child: BlocProvider(
        create: (_) => AuthBloc(authRepository: authRepository),
        child: const MaterialApp(home: LoginPage()),
      ),
    );

    await tester.pumpWidget(loginApp);
    await tester.pumpAndSettle();

    expect(find.text('Selamat datang\nkembali'), findsOneWidget);
    expect(find.text('Masuk dengan email'), findsOneWidget);
    expect(find.text('Ingat saya'), findsOneWidget);
    expect(find.text('Masuk'), findsWidgets);
    expect(find.text('Daftar'), findsOneWidget);
    expect(find.text('Lupa kata sandi?'), findsOneWidget);

    for (final size in [
      const Size(390, 844),
      const Size(768, 1024),
      const Size(1280, 800),
    ]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(loginApp);
      await tester.pumpAndSettle();

      expect(find.text('Selamat datang\nkembali'), findsOneWidget);
      expect(find.text('Masuk dengan email'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
