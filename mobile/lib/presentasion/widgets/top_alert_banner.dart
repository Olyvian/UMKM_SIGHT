import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

Future<void> showLowStockTopBanner(
  BuildContext context, {
  required String productName,
  required int remainingStock,
  required String unit,
  required int minStock,
  VoidCallback? onView,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return Future.value();

  final completer = Completer<void>();
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _TopAlertBanner(
      productName: productName,
      remainingStock: remainingStock,
      unit: unit,
      minStock: minStock,
      onView: () {
        entry.remove();
        if (!completer.isCompleted) completer.complete();
        onView?.call();
      },
      onDismiss: () {
        if (entry.mounted) entry.remove();
        if (!completer.isCompleted) completer.complete();
      },
    ),
  );
  overlay.insert(entry);
  return completer.future;
}

class _TopAlertBanner extends StatefulWidget {
  const _TopAlertBanner({
    required this.productName,
    required this.remainingStock,
    required this.unit,
    required this.minStock,
    required this.onView,
    required this.onDismiss,
  });

  final String productName;
  final int remainingStock;
  final String unit;
  final int minStock;
  final VoidCallback onView;
  final VoidCallback onDismiss;

  @override
  State<_TopAlertBanner> createState() => _TopAlertBannerState();
}

class _TopAlertBannerState extends State<_TopAlertBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 220),
    );
    final curve = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    _slide = Tween(begin: const Offset(0, -1.1), end: Offset.zero).animate(curve);
    _fade = Tween(begin: 0.0, end: 1.0).animate(curve);
    _controller.forward();
    _timer = Timer(const Duration(seconds: 4), _close);
  }

  Future<void> _close() async {
    _timer?.cancel();
    if (!mounted) return;
    await _controller.reverse();
    widget.onDismiss();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isOut = widget.remainingStock <= 0;
    final accent = isOut ? const Color(0xFFDC2626) : const Color(0xFFF59E0B);
    final accentSoft = isOut ? const Color(0xFFFEE2E2) : const Color(0xFFFEF3C7);
    final title = isOut ? 'Stok habis' : 'Stok menipis';
    final message = isOut
        ? '${widget.productName} sudah habis. Segera lakukan restock.'
        : '${widget.productName} tersisa ${widget.remainingStock} ${widget.unit} (batas min. ${widget.minStock}).';

    return Positioned(
      top: MediaQuery.of(context).padding.top + 10,
      left: 14,
      right: 14,
      child: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _fade,
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              onVerticalDragUpdate: (d) {
                if (d.primaryDelta != null && d.primaryDelta! < -6) _close();
              },
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceOf(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: accentSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isOut ? Icons.error_rounded : Icons.warning_amber_rounded,
                        color: accent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimaryOf(context),
                                  ),
                                ),
                              ),
                              Text(
                                'Sekarang',
                                style: TextStyle(fontSize: 10, color: AppColors.textSecondaryOf(context)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondaryOf(context), height: 1.35),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              GestureDetector(
                                onTap: widget.onView,
                                child: Text(
                                  'Lihat notifikasi',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accent),
                                ),
                              ),
                              const Spacer(),
                              GestureDetector(
                                onTap: _close,
                                child: Icon(Icons.close_rounded, size: 18, color: AppColors.textSecondaryOf(context)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
