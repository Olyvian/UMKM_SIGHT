import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:umkm_sight/core/storage/session_storage.dart';
import 'package:umkm_sight/features/auth/data/repositories/auth_repository.dart';
import 'package:umkm_sight/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:umkm_sight/features/auth/presentation/pages/register_page.dart';

void main() {
  testWidgets('halaman registrasi mengikuti desain di berbagai ukuran layar',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final client = SupabaseClient(
      'https://example.supabase.co',
      'publishable-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final repository = AuthRepository(
      client: client,
      sessionStorage: SessionStorage(preferences),
    );
    final authBloc = AuthBloc(authRepository: repository);
    addTearDown(authBloc.close);

    final app = BlocProvider.value(
      value: authBloc,
      child: const MaterialApp(home: RegisterPage()),
    );

    for (final size in [
      const Size(390, 844),
      const Size(768, 1024),
      const Size(1000, 600),
      const Size(1280, 800),
    ]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();

      expect(find.text('Buat Akun\nUMKM Sight'), findsOneWidget);
      expect(find.text('Daftar dengan email'), findsOneWidget);
      expect(find.text('Nama lengkap'), findsOneWidget);
      expect(find.text('Nama toko'), findsOneWidget);
      expect(find.text('Wajib aktif'), findsOneWidget);
      expect(find.text('Ingat saya'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.semanticLabel == 'Ilustrasi toko digital',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
