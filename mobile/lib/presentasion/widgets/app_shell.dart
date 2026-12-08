import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/widgets/profile_avatar.dart';
import '../../features/notifications/data/repositories/notification_repository.dart';
import '../../features/notifications/presentation/pages/notifications_page.dart';
import '../screens/analytics_screens.dart';
import '../screens/home_screens.dart';
import '../screens/product_screens.dart';
import '../screens/profile_screens.dart';
import '../screens/transaction_screens.dart';

// =====================================================================
// Widget bersama untuk semua halaman utama (Figma "Rapi & Padat" + Dark Mode).
// Simpan di: lib/presentasion/widgets/app_shell.dart
// =====================================================================

/// Kartu dengan garis tepi crisp (radius 6px sesuai Figma) & adaptif Dark Mode.
class SoftCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;

  const SoftCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.radius = 6,
    this.onTap,
    this.backgroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final surfaceColor = backgroundColor ?? AppColors.surfaceOf(context);
    final borderColor = this.borderColor ?? AppColors.borderOf(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: r,
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Bar atas sesuai komponen `C / TopBar` di Figma:
/// Kotak logo toko, label "TOKO UMKM", nama toko, lonceng, dan avatar inisial.
class AppTopBar extends StatefulWidget {
  const AppTopBar({super.key});

  @override
  State<AppTopBar> createState() => _AppTopBarState();
}

class _AppTopBarState extends State<AppTopBar> {
  NotificationRepository? _repository;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final repository = context.read<NotificationRepository>();
    if (_repository == repository) return;
    _repository?.unreadCountNotifier.removeListener(_onUnreadChanged);
    _repository = repository;
    _repository!.unreadCountNotifier.addListener(_onUnreadChanged);
    _refreshUnread();
  }

  void _onUnreadChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _repository?.unreadCountNotifier.removeListener(_onUnreadChanged);
    super.dispose();
  }

  Future<void> _refreshUnread() async {
    try {
      await _repository?.fetchUnreadCount();
    } catch (_) {
      // Badge notifikasi bersifat opsional.
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const NotificationsPage(),
        transitionDuration: Duration.zero,
      ),
    );
    if (mounted) await _refreshUnread();
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _repository?.unreadCountNotifier.value ?? 0;
    final user = context.select((AuthBloc bloc) => bloc.state.user);
    final storeName = user?.store?.storeName;
    final title = (storeName == null || storeName.trim().isEmpty)
        ? 'Toko Saya'
        : storeName;
    final surfaceColor = AppColors.surfaceOf(context);
    final secondaryBg = AppColors.surfaceSecondaryOf(context);
    final textColor = AppColors.textPrimaryOf(context);
    final mutedColor = AppColors.textSecondaryOf(context);
    final borderColor = AppColors.borderOf(context);
    final primaryColor = AppColors.primaryOf(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(bottom: BorderSide(color: borderColor, width: 1)),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                'assets/images/logo.png',
                width: 36,
                height: 36,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                errorBuilder: (context, error, stackTrace) => Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: secondaryBg,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.storefront_rounded,
                    color: primaryColor,
                    size: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'TOKO UMKM',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.8,
                      color: mutedColor,
                      height: 1.4,
                    ),
                  ),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: textColor,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.notifications_none_rounded,
                    color: unreadCount > 0 ? primaryColor : mutedColor,
                    size: 20,
                  ),
                  onPressed: _openNotifications,
                  tooltip: 'Notifikasi',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                ),
                if (unreadCount > 0)
                  Positioned(
                    right: 2,
                    top: 2,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        constraints: const BoxConstraints(minWidth: 16),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.danger,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          unreadCount > 99 ? '99+' : '$unreadCount',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 6),
            InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  PageRouteBuilder(
                    pageBuilder: (_, __, ___) => const ProfileScreens(),
                    transitionDuration: Duration.zero,
                  ),
                );
              },
              borderRadius: BorderRadius.circular(6),
              child: ProfileAvatar(
                name: user?.name ?? '',
                imageUrl: user?.avatarUrl,
                size: 32,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Navigation Bar bawah sesuai Figma (`C / BottomNav`).
class AppBottomNav extends StatelessWidget {
  final int currentIndex;

  const AppBottomNav({
    super.key,
    int? currentIndex,
    int? current,
  }) : currentIndex = currentIndex ?? current ?? 0;

  void _onItemTapped(BuildContext context, int index) {
    if (index == currentIndex) return;

    final Widget page;
    switch (index) {
      case 0:
        page = const HomeScreens();
        break;
      case 1:
        page = const ProductScreens();
        break;
      case 2:
        page = const TransactionScreens();
        break;
      case 3:
        page = const AnalyticsScreens();
        break;
      case 4:
        page = const NotificationsPage();
        break;
      default:
        return;
    }

    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => page,
        transitionDuration: Duration.zero,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final surfaceColor = AppColors.surfaceOf(context);
    final borderColor = AppColors.borderOf(context);
    final unselectedColor = AppColors.textSecondaryOf(context);
    final activeColor = AppColors.primaryOf(context);

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: borderColor, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: NavigationBar(
          height: 64,
          selectedIndex: currentIndex,
          onDestinationSelected: (i) => _onItemTapped(context, i),
          backgroundColor: Colors.transparent,
          elevation: 0,
          indicatorColor: activeColor.withValues(alpha: 0.12),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.home_outlined, color: unselectedColor, size: 20),
              selectedIcon:
                  Icon(Icons.home_rounded, color: activeColor, size: 20),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined,
                  color: unselectedColor, size: 20),
              selectedIcon:
                  Icon(Icons.inventory_2_rounded, color: activeColor, size: 20),
              label: 'Produk',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined,
                  color: unselectedColor, size: 20),
              selectedIcon: Icon(Icons.receipt_long_rounded,
                  color: activeColor, size: 20),
              label: 'Transaksi',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined,
                  color: unselectedColor, size: 20),
              selectedIcon:
                  Icon(Icons.bar_chart_rounded, color: activeColor, size: 20),
              label: 'Analitik',
            ),
            NavigationDestination(
              icon: Icon(
                Icons.notifications_none_rounded,
                color: unselectedColor,
                size: 20,
              ),
              selectedIcon:
                  Icon(Icons.notifications_rounded, color: activeColor, size: 20),
              label: 'Notifikasi',
            ),
          ],
        ),
      ),
    );
  }
}
