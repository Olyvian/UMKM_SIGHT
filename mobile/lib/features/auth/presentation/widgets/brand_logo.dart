import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 52, this.showText = true});

  /// Sisi kotak ikon; ukuran teks mengikuti.
  final double size;

  /// Tampilkan tulisan "UMKM Sight" di samping logo.
  final bool showText;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/images/logo.png',
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (context, error, stackTrace) => Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(size * 0.28),
            ),
            child: Icon(
              Icons.inventory_2_rounded,
              color: Colors.white,
              size: size * 0.5,
            ),
          ),
        ),
        if (showText) ...[
          SizedBox(width: size * 0.25),
          Text(
            'UMKM Sight',
            style: TextStyle(
              fontSize: size * 0.46,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: AppColors.textPrimaryOf(context),
            ),
          ),
        ],
      ],
    );
  }
}
