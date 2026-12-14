import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:umkm_sight/bootstrap.dart';
import 'package:umkm_sight/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('TC-01: Login dengan akun valid', () {
    testWidgets('Login berhasil masuk ke beranda', (tester) async {
      await app.main();
      await tester.pumpAndSettle(const Duration(seconds: 5));

      // Cari field email berdasarkan hint
      final emailField = find.widgetWithText(TextFormField, 'nama@tokoberkah.com');
      expect(emailField, findsOneWidget);

      const testEmail = String.fromEnvironment(
        'QA_TEST_EMAIL',
        defaultValue: 'owner@example.com',
      );
      const testPassword = String.fromEnvironment(
        'QA_TEST_PASSWORD',
        defaultValue: 'CHANGE_ME',
      );

      // Isi email
      await tester.enterText(emailField, testEmail);
      await tester.pumpAndSettle();

      // Cari field password
      final passwordField = find.widgetWithText(TextFormField, '••••••••');
      expect(passwordField, findsOneWidget);

      // Isi password
      await tester.enterText(passwordField, testPassword);
      await tester.pumpAndSettle();

      // Tekan tombol Masuk
      final loginButton = find.widgetWithText(ElevatedButton, 'Masuk');
      // Fallback: cari berdasarkan text 'Masuk'
      if (loginButton.evaluate().isEmpty) {
        final loginBtn = find.text('Masuk');
        expect(loginBtn, findsWidgets);
        await tester.tap(loginBtn);
      } else {
        await tester.tap(loginButton);
      }
      await tester.pumpAndSettle(const Duration(seconds: 10));

      // Verifikasi berhasil masuk ke beranda
      final homeText = find.textContaining('Toko Saya');
      final berandaText = find.textContaining('Beranda');
      final produkText = find.textContaining('Produk');

      expect(
        homeText.evaluate().isNotEmpty ||
            berandaText.evaluate().isNotEmpty ||
            produkText.evaluate().isNotEmpty,
        true,
        reason: 'Harus masuk ke beranda setelah login',
      );
    });
  });
}
