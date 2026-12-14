import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Tombol "Masuk/Daftar dengan Google" bergaya outline crisp selaras dengan
/// desain UMKM Sight (radius 6px, tinggi 48px, adaptif Light & Dark Mode).
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.disabled = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final surface = AppColors.surfaceOf(context);
    final border = AppColors.borderOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: disabled ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: surface,
          foregroundColor: textPrimary,
          side: BorderSide(color: border),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CustomPaint(painter: _GoogleLogoPainter()),
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: disabled
                    ? textPrimary.withValues(alpha: 0.45)
                    : textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Garis pemisah "atau" antara tombol utama dan tombol Google.
class AuthOrDivider extends StatelessWidget {
  const AuthOrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final border = AppColors.borderOf(context);
    final muted = AppColors.textSecondaryOf(context);

    return Row(
      children: [
        Expanded(child: Divider(height: 1, thickness: 1, color: border)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'atau',
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ),
        Expanded(child: Divider(height: 1, thickness: 1, color: border)),
      ],
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = s * 0.20;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      s - stroke,
      s - stroke,
    );

    Paint arcPaint(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Merah (atas)
    canvas.drawArc(
      rect,
      -math.pi * 0.78,
      math.pi * 0.56,
      false,
      arcPaint(const Color(0xFFEA4335)),
    );
    // Kuning (kiri)
    canvas.drawArc(
      rect,
      math.pi * 0.78,
      math.pi * 0.44,
      false,
      arcPaint(const Color(0xFFFBBC05)),
    );
    // Hijau (bawah)
    canvas.drawArc(
      rect,
      math.pi * 0.22,
      math.pi * 0.56,
      false,
      arcPaint(const Color(0xFF34A853)),
    );
    // Biru (kanan)
    canvas.drawArc(
      rect,
      -math.pi * 0.04,
      math.pi * 0.30,
      false,
      arcPaint(const Color(0xFF4285F4)),
    );
    // Garis horizontal biru di tengah kanan
    final barY = s * 0.50;
    canvas.drawLine(
      Offset(s * 0.50, barY),
      Offset(s * 0.96, barY),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
