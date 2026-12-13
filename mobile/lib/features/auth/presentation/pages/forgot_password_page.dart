import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../../data/repositories/auth_repository.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/brand_logo.dart';
import '../widgets/info_note.dart';
import '../widgets/primary_button.dart';

/// Halaman "Lupa kata sandi?": pengguna memasukkan email, lalu Supabase
/// mengirim tautan untuk membuat kata sandi baru.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  bool _sending = false;
  bool _sent = false;
  String _sentTo = '';

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    setState(() => _sending = true);

    try {
      await context.read<AuthRepository>().requestPasswordReset(email);
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sent = true;
        _sentTo = email;
      });
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      _showError(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      _showError('Gagal mengirim tautan reset. Coba lagi.');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.dangerOf(context),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Scaffold(
      backgroundColor: AppColors.surfaceOf(context),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                // Top bar minimal
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          onPressed: _sending
                              ? null
                              : () => context.go(AppRoutes.login),
                          icon: Icon(
                            Icons.chevron_left_rounded,
                            color: textPrimary,
                            size: 26,
                          ),
                          tooltip: 'Kembali',
                        ),
                      ),
                      Text(
                        'Pemulihan Sandi',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + bottomInset),
                    child: _sent ? _buildSent(context) : _buildForm(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final primary = AppColors.primaryOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrandLogo(size: 36),
          const SizedBox(height: 24),
          Text(
            'Lupa kata sandi?',
            style: TextStyle(
              fontSize: 24,
              height: 1.25,
              fontWeight: FontWeight.w700,
              color: textPrimary,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Masukkan email toko Anda. Kami akan mengirimkan tautan untuk membuat kata sandi baru.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: textMuted,
            ),
          ),
          const SizedBox(height: 28),
          AuthTextField(
            label: 'Email Toko',
            hint: 'nama@tokoberkah.com',
            controller: _emailController,
            prefixIcon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            inputFormatters: [
              FilteringTextInputFormatter.deny(RegExp(r'\s')),
            ],
            validator: Validators.email,
            onFieldSubmitted: (_) => _submit(),
            enabled: !_sending,
            compact: true,
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: 'Kirim tautan reset',
            isLoading: _sending,
            onPressed: _submit,
            height: 48,
          ),
          const SizedBox(height: 24),
          Center(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Ingat kata sandi? ',
                  style: TextStyle(fontSize: 13, color: textMuted),
                ),
                GestureDetector(
                  onTap: _sending ? null : () => context.go(AppRoutes.login),
                  child: Text(
                    'Masuk',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const InfoNote(
            icon: Icons.shield_outlined,
            text:
                'Demi keamanan, kami tidak menampilkan apakah email terdaftar.',
          ),
        ],
      ),
    );
  }

  Widget _buildSent(BuildContext context) {
    final primary = AppColors.primaryOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            Icons.mark_email_read_outlined,
            color: primary,
            size: 26,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Cek email Anda',
          style: TextStyle(
            fontSize: 24,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Jika $_sentTo terdaftar, kami sudah mengirim tautan untuk membuat '
          'kata sandi baru. Buka tautan tersebut, lalu masuk dengan kata '
          'sandi yang baru.',
          style: TextStyle(
            fontSize: 13.5,
            color: textMuted,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 28),
        PrimaryButton(
          label: 'Kembali ke Masuk',
          onPressed: () => context.go(AppRoutes.login),
          height: 48,
        ),
        const SizedBox(height: 20),
        const InfoNote(
          icon: Icons.schedule_rounded,
          text:
              'Tidak menerima email? Periksa folder spam atau tunggu beberapa saat.',
        ),
      ],
    );
  }
}
