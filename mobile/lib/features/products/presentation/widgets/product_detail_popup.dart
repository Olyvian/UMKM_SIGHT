import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/product_overview.dart';

enum ProductPopupAction { stockIn, edit, fullDetail }

/// Menampilkan ringkasan detail produk dalam bentuk pop-up (modal bottom sheet)
/// yang cepat dan ringan tanpa harus meninggalkan halaman daftar.
Future<ProductPopupAction?> showProductDetailPopup(
  BuildContext context, {
  required ProductOverview product,
  bool showEdit = true,
  bool showStockIn = true,
}) {
  return showModalBottomSheet<ProductPopupAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => _ProductDetailPopup(
      product: product,
      showEdit: showEdit,
      showStockIn: showStockIn,
    ),
  );
}

class _ProductDetailPopup extends StatelessWidget {
  const _ProductDetailPopup({
    required this.product,
    required this.showEdit,
    required this.showStockIn,
  });

  final ProductOverview product;
  final bool showEdit;
  final bool showStockIn;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final secondaryBg = AppColors.surfaceSecondaryOf(context);
    final borderColor = AppColors.borderOf(context);
    final primary = AppColors.primaryOf(context);

    final (statusLabel, statusBg, statusFg) = switch (product.status) {
      ProductStockStatus.outOfStock => (
          'Stok habis',
          AppColors.dangerBgOf(context),
          AppColors.dangerOf(context),
        ),
      ProductStockStatus.restock => (
          'Segera restock',
          AppColors.warningBgOf(context),
          AppColors.warningOf(context),
        ),
      ProductStockStatus.monitor => (
          'Perlu dipantau',
          secondaryBg,
          textMuted,
        ),
      ProductStockStatus.safe => (
          'Stok aman',
          AppColors.successBgOf(context),
          AppColors.successOf(context),
        ),
    };

    final days = product.daysUntilStockout;
    final etaLabel = days == null
        ? 'Belum diprediksi'
        : days <= 0
            ? 'Hari ini'
            : '$days hari';
    final etaCaption = days == null
        ? 'Lihat di Analitik'
        : days <= 0
            ? 'Perlu restock segera'
            : 'Perkiraan ketahanan';

    final category = product.category?.trim();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: statusFg.withValues(alpha: 0.2),
                      ),
                    ),
                    child: product.imageUrl != null
                        ? Image.network(
                            product.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.inventory_2_outlined,
                              size: 24,
                              color: statusFg,
                            ),
                          )
                        : Icon(
                            Icons.inventory_2_outlined,
                            size: 24,
                            color: statusFg,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: statusFg,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      if (category != null && category.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          category,
                          style: TextStyle(fontSize: 12, color: textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, size: 18, color: textMuted),
                ),
              ],
            ),
            const SizedBox(height: 14),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: secondaryBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor, width: 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Stok saat ini',
                              style: TextStyle(fontSize: 12, color: textMuted)),
                          const SizedBox(height: 4),
                          Text(
                            '${product.currentStock} ${product.unit}',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: product.currentStock <= 0
                                  ? AppColors.dangerOf(context)
                                  : textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Min. ${product.reorderThreshold} ${product.unit}',
                            style: TextStyle(fontSize: 11, color: textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: secondaryBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: borderColor, width: 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Estimasi habis',
                              style: TextStyle(fontSize: 12, color: textMuted)),
                          const SizedBox(height: 4),
                          Text(
                            etaLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: days != null ? statusFg : textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            etaCaption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (showEdit || showStockIn) ...[
              Row(
                children: [
                  if (showEdit)
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context)
                              .pop(ProductPopupAction.edit),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: textPrimary,
                            side: BorderSide(color: borderColor),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (showEdit && showStockIn) const SizedBox(width: 8),
                  if (showStockIn)
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: FilledButton.icon(
                          onPressed: () => Navigator.of(context)
                              .pop(ProductPopupAction.stockIn),
                          icon: const Icon(Icons.add_circle_outline_rounded,
                              size: 16),
                          label: const Text('Stok Masuk'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              height: 40,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context)
                    .pop(ProductPopupAction.fullDetail),
                icon: Icon(Icons.bar_chart_rounded, size: 16, color: primary),
                label: Text(
                  'Lihat Grafik & Riwayat Lengkap',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: primary,
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.primaryTintOf(context),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
