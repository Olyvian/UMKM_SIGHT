import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Kerangka halaman autentikasi: hero opsional di atas, form di bawah,
/// scroll, dan lebar maksimum agar tetap rapi di tablet.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.child, this.hero});

  final Widget child;
  final Widget? hero;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final scroll = SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        children: [
          if (hero != null) hero!,
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottomInset),
                child: child,
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.backgroundOf(context),
      // Bila ada hero, biarkan hero menyentuh tepi atas (hero punya SafeArea
      // sendiri). Tanpa hero, beri SafeArea agar form tidak tertutup status bar.
      body: hero == null ? SafeArea(child: scroll) : scroll,
    );
  }
}
