import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/validators.dart';
import '../../core/theme/app_colors.dart';
import '../../features/auth/data/repositories/auth_repository.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/auth/presentation/widgets/profile_avatar.dart';
import '../widgets/app_shell.dart';

// =====================================================================
class ProfileScreens extends StatefulWidget {
  const ProfileScreens({super.key});

  @override
  State<ProfileScreens> createState() => _ProfileScreensState();
}

class _ProfileScreensState extends State<ProfileScreens> {
  static const _maxProfilePhotoBytes = 5 * 1024 * 1024;

  bool _lowStockAlert = true;
  bool _outOfStockAlert = true;
  bool _weeklyReport = false;
  int _thresholdDays = 3;

  String _passwordInfo = 'Ubah kata sandi akun Anda';

  int _activeItems = 0;
  int _monthlyTransactions = 0;
  String _joinedDate = '-';
  bool _statsLoading = true;
  bool _isSaving = false;
  SharedPreferences? _prefs;
  Uint8List? _avatarPreviewBytes;
  bool _isPickingAvatar = false;

  @override
  void initState() {
    super.initState();
    _loadFromAuth();
    _loadStats();
    _loadPasswordInfo();
  }

  void _loadFromAuth() {
    final store = context.read<AuthBloc>().state.user?.store;
    if (store == null) return;
    final createdAt = store.createdAt;
    if (createdAt != null) _joinedDate = _fmtJoined(createdAt);
    _lowStockAlert = store.notifyLowStock;
    _outOfStockAlert = store.notifyOutOfStock;
    _weeklyReport = store.notifyWeeklyReport;
    _thresholdDays = store.alertThresholdDays;
  }

  Future<void> _loadStats() async {
    try {
      final repo = context.read<AuthRepository>();
      final stats = await repo.fetchProfileStats();
      if (!mounted) return;
      setState(() {
        _activeItems = stats.activeItems;
        _monthlyTransactions = stats.monthlyTransactions;
        _statsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _statsLoading = false);
    }
  }

  Future<void> _loadPasswordInfo() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final saved = _prefs!.getString('password_updated_info');
      if (!mounted || saved == null || saved.isEmpty) return;
      setState(() => _passwordInfo = saved);
    } catch (_) {}
  }

  Future<void> _updateNotificationPrefs({
    bool? lowStock,
    bool? outOfStock,
    bool? weeklyReport,
    int? thresholdDays,
  }) async {
    final prevLow = _lowStockAlert;
    final prevOut = _outOfStockAlert;
    final prevWeekly = _weeklyReport;
    final prevDays = _thresholdDays;

    final nextLow = lowStock ?? prevLow;
    final nextOut = outOfStock ?? prevOut;
    final nextWeekly = weeklyReport ?? prevWeekly;
    final nextDays = thresholdDays ?? prevDays;

    setState(() {
      _lowStockAlert = nextLow;
      _outOfStockAlert = nextOut;
      _weeklyReport = nextWeekly;
      _thresholdDays = nextDays;
    });

    try {
      final repo = context.read<AuthRepository>();
      final updatedUser = await repo.updateNotificationPreferences(
        notifyLowStock: nextLow,
        notifyOutOfStock: nextOut,
        notifyWeeklyReport: nextWeekly,
        alertThresholdDays: nextDays,
      );
      if (!mounted) return;
      context.read<AuthBloc>().add(AuthProfileUpdated(user: updatedUser));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _lowStockAlert = prevLow;
        _outOfStockAlert = prevOut;
        _weeklyReport = prevWeekly;
        _thresholdDays = prevDays;
      });
      _toast('$e', isError: true);
    }
  }

  String _fmtJoined(DateTime d) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${months[d.month - 1]} ${d.year}';
  }

  void _toast(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.dangerOf(context) : null,
      ));
  }

  Future<void> _editProfile() async {
    final user = context.read<AuthBloc>().state.user;
    final currentName = user?.name ?? '';
    final v = await _showFormSheet(
      context,
      title: 'Ubah Profil',
      subtitle: 'Perbarui nama pengguna.',
      fields: [_Field('Nama lengkap', initial: currentName)],
      validate: (v) {
        if (v[0].isEmpty) return 'Nama tidak boleh kosong';
        return null;
      },
    );
    if (v == null || !mounted || user == null) return;
    if (_isSaving || v[0] == currentName) return;
    setState(() => _isSaving = true);
    try {
      final repo = context.read<AuthRepository>();
      final res = await repo.updateProfile(name: v[0], email: user.email);
      if (!mounted) return;
      context.read<AuthBloc>().add(AuthProfileUpdated(user: res.user));
      _toast(
        res.emailConfirmationSent
            ? 'Profil diperbarui. Cek email baru untuk konfirmasi perubahan email.'
            : 'Profil berhasil diperbarui',
      );
    } catch (e) {
      if (!mounted) return;
      _toast('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _editEmail() async {
    final user = context.read<AuthBloc>().state.user;
    if (user == null) return;
    final v = await _showFormSheet(
      context,
      title: 'Ubah Email',
      subtitle: 'Email lama tetap aktif sampai perubahan dikonfirmasi.',
      fields: [
        _Field(
          'Email baru',
          initial: user.pendingEmail ?? user.email,
          keyboard: TextInputType.emailAddress,
        ),
      ],
      validate: (values) => Validators.email(values[0]),
    );
    if (v == null || !mounted || v[0] == (user.pendingEmail ?? user.email)) {
      return;
    }
    context.read<AuthBloc>().add(AuthEmailUpdateRequested(email: v[0]));
  }

  Future<void> _editStore() async {
    final user = context.read<AuthBloc>().state.user;
    final store = user?.store;
    if (user == null || store == null) {
      _toast('Informasi toko tidak tersedia.');
      return;
    }
    final v = await _showFormSheet(
      context,
      title: 'Ubah Informasi Toko',
      fields: [
        _Field('Nama toko', initial: store.storeName),
        _Field('Kategori usaha', initial: store.category ?? ''),
        _Field('Alamat operasional', initial: store.address ?? '', maxLines: 3),
        _Field('Nomor telepon', initial: store.phone ?? ''),
      ],
      validate: (values) {
        if (values[0].isEmpty) return 'Nama toko wajib diisi';
        if (values[1].isEmpty) return 'Kategori usaha wajib diisi';
        return null;
      },
    );
    if (v == null || !mounted) return;
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final repo = context.read<AuthRepository>();
      final updatedStore = await repo.updateStore(
        storeName: v[0],
        category: v[1],
        address: v[2],
        phone: v[3],
      );
      if (!mounted) return;
      context.read<AuthBloc>().add(
            AuthProfileUpdated(user: user.copyWith(store: updatedStore)),
          );
      _toast('Informasi toko berhasil diperbarui');
    } catch (e) {
      if (!mounted) return;
      _toast('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickProfilePhoto() async {
    setState(() => _isPickingAvatar = true);
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (image == null || !mounted) return;
      final size = await image.length();
      if (size == 0) {
        _toast('File foto kosong.');
        return;
      }
      if (size > _maxProfilePhotoBytes) {
        _toast('Ukuran foto maksimal 5 MB.');
        return;
      }
      final bytes = await image.readAsBytes();
      if (!mounted) return;
      setState(() => _avatarPreviewBytes = bytes);
      context
          .read<AuthBloc>()
          .add(AuthProfilePhotoUpdateRequested(image: image));
    } on PlatformException catch (error) {
      if (mounted) {
        _toast('Pemilih berkas tidak dapat dibuka: '
            '${error.message ?? error.code}');
      }
    } on Exception catch (error) {
      if (mounted) _toast('Gagal membaca foto: $error');
    } finally {
      if (mounted) setState(() => _isPickingAvatar = false);
    }
  }

  Future<void> _changePassword() async {
    final v = await _showFormSheet(
      context,
      title: 'Ubah Kata Sandi',
      subtitle: 'Gunakan minimal 8 karakter.',
      fields: const [
        _Field('Kata sandi saat ini', obscure: true),
        _Field('Kata sandi baru', obscure: true),
        _Field('Konfirmasi kata sandi baru', obscure: true),
      ],
      validate: (v) {
        if (v.any((e) => e.isEmpty)) return 'Semua kolom wajib diisi';
        if (v[1].length < 8) return 'Kata sandi baru minimal 8 karakter';
        if (v[1] != v[2]) return 'Konfirmasi kata sandi tidak cocok';
        return null;
      },
    );
    if (v == null || !mounted) return;
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final repo = context.read<AuthRepository>();
      await repo.changePassword(
        currentPassword: v[0],
        newPassword: v[1],
      );
      final now = DateTime.now();
      final info = 'Diperbarui ${_fmtJoined(now)}';
      _prefs ??= await SharedPreferences.getInstance();
      await _prefs!.setString('password_updated_info', info);
      if (!mounted) return;
      setState(() => _passwordInfo = info);
      _toast('Kata sandi berhasil diubah');
    } catch (e) {
      if (!mounted) return;
      _toast('$e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final danger = AppColors.dangerOf(ctx);
        final border = AppColors.borderOf(ctx);
        final muted = AppColors.textSecondaryOf(ctx);
        return Dialog(
          backgroundColor: AppColors.surfaceOf(ctx),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Keluar dari akun?',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimaryOf(ctx),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      icon: Icon(Icons.close_rounded, size: 20, color: muted),
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Anda perlu masuk kembali untuk membuka data toko di aplikasi ini.',
                  style: TextStyle(fontSize: 13, height: 1.45, color: muted),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: muted,
                          side: BorderSide(color: border),
                          minimumSize: const Size.fromHeight(42),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6)),
                        ),
                        child: const Text('Batal',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: FilledButton.styleFrom(
                          backgroundColor: danger,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(42),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6)),
                        ),
                        child: const Text('Keluar',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (ok != true || !mounted) return;
    context.read<AuthBloc>().add(const AuthLogoutRequested());
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.select((AuthBloc bloc) => bloc.state);
    final user = authState.user;
    final store = user?.store;
    final isUpdating =
        authState.profileUpdateStatus == ProfileUpdateStatus.loading;
    final isBusy = isUpdating || _isSaving;
    final storeCategory = store?.category;
    final storeAddress = store?.address?.trim();
    final storePhone = store?.phone?.trim();

    return Scaffold(
      backgroundColor: AppColors.backgroundOf(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const _ProfileBar(),
            if (isBusy) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  BlocListener<AuthBloc, AuthState>(
                    listenWhen: (previous, current) =>
                        previous.profileUpdateStatus !=
                            current.profileUpdateStatus &&
                        (current.profileUpdateStatus ==
                                ProfileUpdateStatus.success ||
                            current.profileUpdateStatus ==
                                ProfileUpdateStatus.failure),
                    listener: (context, state) {
                      if (state.profileUpdateStatus ==
                          ProfileUpdateStatus.success) {
                        if (_avatarPreviewBytes != null) {
                          setState(() => _avatarPreviewBytes = null);
                        }
                        _toast(state.profileUpdateMessage ??
                            'Perubahan profil berhasil disimpan.');
                      } else if (state.profileUpdateStatus ==
                          ProfileUpdateStatus.failure) {
                        if (_avatarPreviewBytes != null) {
                          setState(() => _avatarPreviewBytes = null);
                        }
                        _toast(state.profileUpdateError ??
                            'Gagal menyimpan perubahan profil.');
                      }
                    },
                    child: _ProfileCard(
                      name: user?.name ?? 'Pemilik Toko',
                      email: user?.email ?? '',
                      role: user?.role == 'OWNER' ? 'Owner' : user?.role ?? '',
                      avatarUrl: user?.avatarUrl,
                      avatarPreviewBytes: _avatarPreviewBytes,
                      onEdit: isBusy ? null : _editProfile,
                      onChangePhoto:
                          isBusy || _isPickingAvatar ? null : _pickProfilePhoto,
                      isPhotoBusy: _isPickingAvatar ||
                          (isUpdating && _avatarPreviewBytes != null),
                      isUpdating: isBusy,
                      activeItems: _activeItems,
                      monthlyTransactions: _monthlyTransactions,
                      joinedDate: _joinedDate,
                      statsLoading: _statsLoading,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SectionHeader(
                      title: 'Informasi Toko',
                      action: 'Ubah',
                      onAction: isBusy ? null : _editStore),
                  const SizedBox(height: 12),
                  SoftCard(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                    child: Column(
                      children: [
                        _InfoTile(
                            icon: Icons.storefront_outlined,
                            label: 'Nama Toko',
                            value: store?.storeName ?? 'Toko Saya'),
                        const _Divider(),
                        _InfoTile(
                            icon: Icons.category_outlined,
                            label: 'Kategori Usaha',
                            value: storeCategory == null ||
                                    storeCategory.trim().isEmpty
                                ? 'Belum diisi'
                                : storeCategory),
                        const _Divider(),
                        _InfoTile(
                            icon: Icons.location_on_outlined,
                            label: 'Alamat Operasional',
                            value: storeAddress?.isNotEmpty == true
                                ? storeAddress!
                                : 'Belum diisi'),
                        const _Divider(),
                        _InfoTile(
                            icon: Icons.phone_outlined,
                            label: 'Nomor Telepon',
                            value: storePhone?.isNotEmpty == true
                                ? storePhone!
                                : 'Belum diisi'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _SectionHeader(title: 'Preferensi Notifikasi'),
                  const SizedBox(height: 12),
                  SoftCard(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                    child: Column(
                      children: [
                        _SwitchTile(
                          title: 'Peringatan stok menipis',
                          subtitle:
                              'Notifikasi saat stok mendekati batas minimum',
                          value: _lowStockAlert,
                          onChanged: (v) =>
                              _updateNotificationPrefs(lowStock: v),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          alignment: Alignment.topCenter,
                          child: _lowStockAlert
                              ? _ThresholdPicker(
                                  value: _thresholdDays,
                                  onChanged: (d) => _updateNotificationPrefs(
                                      thresholdDays: d),
                                )
                              : const SizedBox(width: double.infinity),
                        ),
                        const _Divider(),
                        _SwitchTile(
                          title: 'Peringatan stok habis',
                          subtitle: 'Notifikasi segera saat stok mencapai 0',
                          value: _outOfStockAlert,
                          onChanged: (v) =>
                              _updateNotificationPrefs(outOfStock: v),
                        ),
                        const _Divider(),
                        _SwitchTile(
                          title: 'Laporan prediksi mingguan',
                          subtitle:
                              'Ringkasan kebutuhan barang setiap awal pekan',
                          value: _weeklyReport,
                          onChanged: (v) =>
                              _updateNotificationPrefs(weeklyReport: v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _SectionHeader(title: 'Keamanan Akun'),
                  const SizedBox(height: 12),
                  SoftCard(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                    child: Column(
                      children: [
                        _NavTile(
                          icon: Icons.email_outlined,
                          title: 'Ubah Email',
                          subtitle: user?.pendingEmail == null
                              ? 'Perbarui alamat email akun Anda'
                              : 'Menunggu konfirmasi: ${user!.pendingEmail}',
                          onTap: isUpdating ? null : _editEmail,
                        ),
                        const _Divider(),
                        _NavTile(
                          icon: Icons.lock_outline_rounded,
                          title: 'Ubah Kata Sandi',
                          subtitle: _passwordInfo,
                          onTap: _changePassword,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SoftCard(
                    onTap: _logout,
                    radius: 8,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.logout_rounded,
                            color: AppColors.dangerOf(context), size: 20),
                        const SizedBox(width: 8),
                        Text('Keluar Akun',
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.dangerOf(context))),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: Text('UMKM Sight  ·  Versi 1.0.0',
                        style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondaryOf(context))),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Bar atas dengan tombol kembali ----------
class _ProfileBar extends StatelessWidget {
  const _ProfileBar();

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 20, 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        border: Border(
          bottom: BorderSide(color: AppColors.borderOf(context), width: 1),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: Icon(Icons.arrow_back_rounded, color: textPrimary, size: 22),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text('Profil & Pengaturan',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: textPrimary)),
          ),
        ],
      ),
    );
  }
}

// ---------- Kartu profil ----------
class _ProfileCard extends StatelessWidget {
  final String name, email, role;
  final String? avatarUrl;
  final Uint8List? avatarPreviewBytes;
  final VoidCallback? onEdit;
  final VoidCallback? onChangePhoto;
  final bool isPhotoBusy, isUpdating;
  final int activeItems;
  final int monthlyTransactions;
  final String joinedDate;
  final bool statsLoading;

  const _ProfileCard({
    required this.name,
    required this.email,
    required this.role,
    required this.avatarUrl,
    required this.avatarPreviewBytes,
    required this.onEdit,
    required this.onChangePhoto,
    required this.isPhotoBusy,
    required this.isUpdating,
    required this.activeItems,
    required this.monthlyTransactions,
    required this.joinedDate,
    required this.statsLoading,
  });

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final primary = AppColors.primaryOf(context);
    final secondaryBg = AppColors.surfaceSecondaryOf(context);

    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  ProfileAvatar(
                    name: name,
                    imageUrl: avatarUrl,
                    imageBytes: avatarPreviewBytes,
                    size: 68,
                  ),
                  Material(
                    color: AppColors.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: onChangePhoto,
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: isPhotoBusy
                            ? const Padding(
                                padding: EdgeInsets.all(7),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.camera_alt_outlined,
                                size: 16,
                                color: Colors.white,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(name,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: textPrimary)),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primaryTintOf(context),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(role,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: primary)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: textMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: secondaryBg,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  onTap: onEdit,
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: isUpdating
                        ? const Padding(
                            padding: EdgeInsets.all(11),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            Icons.edit_outlined,
                            size: 19,
                            color: textMuted,
                          ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: secondaryBg,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    value: statsLoading ? '...' : '$activeItems',
                    label: 'Item aktif',
                  ),
                ),
                const _VLine(),
                Expanded(
                  child: _MiniStat(
                    value: statsLoading ? '...' : '$monthlyTransactions',
                    label: 'Transaksi/bln',
                  ),
                ),
                const _VLine(),
                Expanded(
                  child: _MiniStat(
                    value: joinedDate,
                    label: 'Bergabung',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String value, label;
  const _MiniStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimaryOf(context))),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label,
              style: TextStyle(
                  fontSize: 11.5, color: AppColors.textSecondaryOf(context))),
        ),
      ],
    );
  }
}

class _VLine extends StatelessWidget {
  const _VLine();

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 26, color: AppColors.borderOf(context));
}

// ---------- Judul seksi ----------
class _SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const _SectionHeader({required this.title, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(title,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimaryOf(context))),
          ),
          if (action != null)
            InkWell(
              onTap: onAction,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(action!,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryOf(context))),
              ),
            ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, thickness: 1, color: AppColors.borderOf(context));
}

class _IconBox extends StatelessWidget {
  final IconData icon;
  const _IconBox(this.icon);

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primaryOf(context);
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(icon, size: 19, color: primary),
    );
  }
}

// ---------- Baris informasi ----------
class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label, value;
  const _InfoTile(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IconBox(icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondaryOf(context))),
                const SizedBox(height: 2),
                Text(value,
                    style: TextStyle(
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimaryOf(context))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- Baris tombol navigasi ----------
class _NavTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;
  const _NavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.textSecondaryOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            _IconBox(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimaryOf(context))),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: TextStyle(fontSize: 12, color: muted)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: muted, size: 20),
          ],
        ),
      ),
    );
  }
}

// ---------- Baris saklar ----------
class _SwitchTile extends StatelessWidget {
  final String title, subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primaryOf(context);
    final offTrack = AppColors.borderOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimaryOf(context))),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: AppColors.textSecondaryOf(context))),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(
            value: value,
            onChanged: onChanged,
            thumbColor: const WidgetStatePropertyAll(Colors.white),
            trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? primary : offTrack,
            ),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          ),
        ],
      ),
    );
  }
}

// ---------- Pilihan ambang peringatan ----------
class _ThresholdPicker extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const _ThresholdPicker({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primaryOf(context);
    final surface = AppColors.surfaceOf(context);
    final secondaryBg = AppColors.surfaceSecondaryOf(context);
    final border = AppColors.borderOf(context);
    final muted = AppColors.textSecondaryOf(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: secondaryBg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kirim peringatan saat estimasi habis dalam',
                style: TextStyle(fontSize: 12, color: muted)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final d in const [3, 5, 7]) ...[
                  GestureDetector(
                    onTap: () => onChanged(d),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: d == value ? primary : surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                            color: d == value ? primary : border),
                      ),
                      child: Text('$d hari',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: d == value ? Colors.white : muted)),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// =====================================================================
// Form isian dalam bentuk bottom sheet (dipakai untuk semua tombol "Ubah")
// =====================================================================
class _Field {
  final String label, initial;
  final bool obscure;
  final int maxLines;
  final TextInputType? keyboard;
  const _Field(
    this.label, {
    this.initial = '',
    this.obscure = false,
    this.maxLines = 1,
    this.keyboard,
  });
}

Future<List<String>?> _showFormSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<_Field> fields,
  String? Function(List<String> values)? validate,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => _FormSheet(
      title: title,
      subtitle: subtitle,
      fields: fields,
      validate: validate,
    ),
  );
}

class _FormSheet extends StatefulWidget {
  final String title;
  final String? subtitle;
  final List<_Field> fields;
  final String? Function(List<String> values)? validate;
  const _FormSheet({
    required this.title,
    required this.subtitle,
    required this.fields,
    required this.validate,
  });

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  late final List<TextEditingController> _ctrls = [
    for (final f in widget.fields) TextEditingController(text: f.initial),
  ];
  String? _error;

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final values = _ctrls.map((c) => c.text.trim()).toList();
    final err = widget.validate?.call(values);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    Navigator.pop(context, values);
  }

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primaryOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final secondaryBg = AppColors.surfaceSecondaryOf(context);
    final border = AppColors.borderOf(context);

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(widget.title,
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: textPrimary)),
              if (widget.subtitle != null) ...[
                const SizedBox(height: 4),
                Text(widget.subtitle!,
                    style: TextStyle(fontSize: 13, color: textMuted)),
              ],
              const SizedBox(height: 16),
              for (var i = 0; i < widget.fields.length; i++) ...[
                Text(widget.fields[i].label,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: textMuted)),
                const SizedBox(height: 6),
                TextField(
                  controller: _ctrls[i],
                  obscureText: widget.fields[i].obscure,
                  maxLines: widget.fields[i].maxLines,
                  keyboardType: widget.fields[i].keyboard,
                  cursorColor: primary,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  style: TextStyle(fontSize: 14, color: textPrimary),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: secondaryBg,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: BorderSide(color: border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: BorderSide(color: primary, width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (_error != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 14),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBgOf(context),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(_error!,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.dangerOf(context))),
                ),
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(46),
                  textStyle: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6)),
                ),
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
