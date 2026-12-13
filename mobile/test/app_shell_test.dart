import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:umkm_sight/presentasion/widgets/app_shell.dart';

void main() {
  testWidgets('bottom navigation renders the four core tabs without Notifikasi',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppBottomNav(current: 0),
        ),
      ),
    );

    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Produk'), findsOneWidget);
    expect(find.text('Transaksi'), findsOneWidget);
    expect(find.text('Analitik'), findsOneWidget);
    expect(find.text('Notifikasi'), findsNothing);
    expect(find.text('Profil'), findsNothing);
  });
}
