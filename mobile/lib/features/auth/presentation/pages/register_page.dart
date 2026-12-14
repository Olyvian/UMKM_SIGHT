import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../bloc/auth_bloc.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/brand_logo.dart';
import '../widgets/google_sign_in_button.dart';
import '../widgets/password_strength_bar.dart';
import '../widgets/primary_button.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _storeController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  int _strength = 0;

  @override
  void dispose() {
    _nameController.dispose();
    _storeController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
          AuthRegisterRequested(
            name: _nameController.text.trim(),
            storeName: _storeController.text.trim(),
            email: _emailController.text.trim(),
            password: _passwordController.text,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting =
        context.select((AuthBloc bloc) => bloc.state.isSubmitting);
    final primary = AppColors.primaryOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final textMuted = AppColors.textSecondaryOf(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          (current.errorMessage != null &&
              previous.errorMessage != current.errorMessage) ||
          (current.registrationStatus ==
                  RegistrationStatus.awaitingEmailVerification &&
              previous.registrationStatus != current.registrationStatus),
      listener: (context, state) {
        if (state.registrationStatus ==
                RegistrationStatus.awaitingEmailVerification &&
            state.registrationMessage != null) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(state.registrationMessage!),
                backgroundColor: AppColors.primaryOf(context),
              ),
            );
          return;
        }
        if (state.errorMessage == null) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: AppColors.dangerOf(context),
            ),
          );
      },
      child: Scaffold(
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
                            onPressed: isSubmitting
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
                          'Daftar',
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
                      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomInset),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const BrandLogo(size: 36),
                            const SizedBox(height: 20),
                            Text(
                              'Selamat datang di UMKM Sight',
                              style: TextStyle(
                                fontSize: 22,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Buat akun toko Anda untuk mulai memantau stok dan prediksi.',
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.45,
                                color: textMuted,
                              ),
                            ),
                            const SizedBox(height: 24),
                            AuthTextField(
                              label: 'Nama lengkap',
                              hint: 'Budi Santoso',
                              controller: _nameController,
                              prefixIcon: Icons.person_outline_rounded,
                              keyboardType: TextInputType.name,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.name],
                              validator: (value) =>
                                  Validators.name(value, 'Nama lengkap'),
                              enabled: !isSubmitting,
                              compact: true,
                            ),
                            const SizedBox(height: 14),
                            AuthTextField(
                              label: 'Nama toko',
                              hint: 'Toko Berkah Jaya',
                              controller: _storeController,
                              prefixIcon: Icons.storefront_outlined,
                              textInputAction: TextInputAction.next,
                              validator: (value) =>
                                  Validators.name(value, 'Nama toko'),
                              enabled: !isSubmitting,
                              compact: true,
                            ),
                            const SizedBox(height: 14),
                            AuthTextField(
                              label: 'Email',
                              hint: 'budi@tokoberkah.com',
                              controller: _emailController,
                              prefixIcon: Icons.mail_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              inputFormatters: [
                                FilteringTextInputFormatter.deny(RegExp(r'\s')),
                              ],
                              validator: Validators.email,
                              enabled: !isSubmitting,
                              compact: true,
                              trailingLabel: Text(
                                'Wajib aktif',
                                style: TextStyle(
                                  color: primary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            AuthTextField(
                              label: 'Kata sandi',
                              hint: 'Minimal 8 karakter',
                              controller: _passwordController,
                              prefixIcon: Icons.lock_outline_rounded,
                              isPassword: true,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.newPassword],
                              validator: Validators.newPassword,
                              onChanged: (value) {
                                setState(() => _strength =
                                    Validators.passwordStrength(value));
                              },
                              enabled: !isSubmitting,
                              compact: true,
                            ),
                            const SizedBox(height: 8),
                            PasswordStrengthBar(level: _strength),
                            const SizedBox(height: 14),
                            AuthTextField(
                              label: 'Konfirmasi kata sandi',
                              hint: 'Masukkan ulang kata sandi',
                              controller: _confirmController,
                              prefixIcon: Icons.lock_outline_rounded,
                              isPassword: true,
                              textInputAction: TextInputAction.done,
                              validator: (value) => Validators.confirmPassword(
                                value,
                                _passwordController.text,
                              ),
                              onFieldSubmitted: (_) => _submit(),
                              enabled: !isSubmitting,
                              compact: true,
                            ),
                            const SizedBox(height: 24),
                            PrimaryButton(
                              label: 'Daftar',
                              isLoading: isSubmitting,
                              onPressed: _submit,
                              height: 48,
                            ),
                            const SizedBox(height: 16),
                            const AuthOrDivider(),
                            const SizedBox(height: 16),
                            GoogleSignInButton(
                              label: 'Daftar dengan Google',
                              disabled: isSubmitting,
                              onPressed: () {
                                FocusScope.of(context).unfocus();
                                context
                                    .read<AuthBloc>()
                                    .add(const AuthGoogleSignInRequested());
                              },
                            ),
                            const SizedBox(height: 24),
                            Center(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Sudah punya akun? ',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: textMuted,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: isSubmitting
                                        ? null
                                        : () => context.go(AppRoutes.login),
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
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
