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
import '../widgets/primary_button.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    context.read<AuthBloc>().add(
          AuthLoginRequested(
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
          current.errorMessage != null &&
          previous.errorMessage != current.errorMessage,
      listener: (context, state) {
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
                                : () => context.go(AppRoutes.onboarding),
                            icon: Icon(
                              Icons.chevron_left_rounded,
                              color: textPrimary,
                              size: 26,
                            ),
                            tooltip: 'Kembali',
                          ),
                        ),
                        Text(
                          'Masuk',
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
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const BrandLogo(size: 36),
                            const SizedBox(height: 24),
                            Text(
                              'Masuk ke akun Anda',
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
                              'Selamat datang kembali, kelola stok dan prediksi toko Anda.',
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
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              inputFormatters: [
                                FilteringTextInputFormatter.deny(RegExp(r'\s')),
                              ],
                              validator: Validators.email,
                              enabled: !isSubmitting,
                              compact: true,
                            ),
                            const SizedBox(height: 16),
                            AuthTextField(
                              label: 'Kata Sandi',
                              hint: '••••••••',
                              controller: _passwordController,
                              prefixIcon: Icons.lock_outline_rounded,
                              isPassword: true,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [AutofillHints.password],
                              validator: Validators.loginPassword,
                              onFieldSubmitted: (_) => _submit(),
                              enabled: !isSubmitting,
                              compact: true,
                            ),
                            const SizedBox(height: 10),
                            GestureDetector(
                              onTap: isSubmitting
                                  ? null
                                  : () => context.go(AppRoutes.forgotPassword),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Text(
                                  'Lupa kata sandi?',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: primary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 28),
                            PrimaryButton(
                              label: 'Masuk',
                              isLoading: isSubmitting,
                              onPressed: _submit,
                              height: 48,
                            ),
                            const SizedBox(height: 16),
                            const AuthOrDivider(),
                            const SizedBox(height: 16),
                            GoogleSignInButton(
                              label: 'Masuk dengan Google',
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
                                    'Belum punya akun? ',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: textMuted,
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: isSubmitting
                                        ? null
                                        : () => context.go(AppRoutes.register),
                                    child: Text(
                                      'Daftar',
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
