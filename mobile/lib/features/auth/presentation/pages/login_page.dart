import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../bloc/auth_bloc.dart';
import '../widgets/auth_text_field.dart';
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
  bool _rememberMe = false;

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

    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          current.errorMessage != null &&
          previous.errorMessage != current.errorMessage,
      listener: (context, state) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(state.errorMessage!)));
      },
      child: Scaffold(
        backgroundColor: AppColors.backgroundOf(context),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 900 && constraints.maxHeight >= 560) {
                return _buildWideLayout(context, constraints, isSubmitting);
              }
              return _buildStackedLayout(context, constraints, isSubmitting);
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWideLayout(
    BuildContext context,
    BoxConstraints constraints,
    bool isSubmitting,
  ) {
    final cardHeight = (constraints.maxHeight - 48).clamp(520.0, 760.0);
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Center(
          child: Container(
            width: double.infinity,
            height: cardHeight,
            margin: const EdgeInsets.all(24),
            constraints: const BoxConstraints(maxWidth: 1040),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.surfaceOf(context),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppColors.shadowOf(context),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: _LoginHero(
                    desktop: true,
                    color: AppColors.primaryTintOf(context),
                  ),
                ),
                Expanded(
                  flex: 5,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: SizedBox.expand(
                        child: _buildFormPanel(
                          context,
                          isSubmitting: isSubmitting,
                          desktop: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStackedLayout(
    BuildContext context,
    BoxConstraints constraints,
    bool isSubmitting,
  ) {
    final maxWidth = constraints.maxWidth >= 600 ? 680.0 : 480.0;
    final heroHeight = (constraints.maxHeight * 0.43).clamp(170.0, 280.0);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: LayoutBuilder(
          builder: (context, contentConstraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints:
                    BoxConstraints(minHeight: contentConstraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      SizedBox(
                        height: heroHeight,
                        child: _LoginHero(
                          color: AppColors.primaryTintOf(context),
                        ),
                      ),
                      Expanded(
                        child: Transform.translate(
                          offset: const Offset(0, -22),
                          child: _buildFormPanel(
                            context,
                            isSubmitting: isSubmitting,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFormPanel(
    BuildContext context, {
    required bool isSubmitting,
    bool desktop = false,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        desktop ? 36 : 20,
        desktop ? 32 : 16,
        desktop ? 36 : 20,
        desktop ? 32 : 16,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: desktop
            ? BorderRadius.zero
            : const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                'Masuk dengan email',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
            ),
            SizedBox(height: desktop ? 24 : 14),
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
            SizedBox(height: desktop ? 16 : 10),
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
            const SizedBox(height: 4),
            Row(
              children: [
                SizedBox(
                  width: 22,
                  height: 30,
                  child: Checkbox(
                    value: _rememberMe,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: isSubmitting
                        ? null
                        : (value) => setState(
                              () => _rememberMe = value ?? false,
                            ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  'Ingat saya',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondaryOf(context),
                    fontSize: 11,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => context.go(AppRoutes.forgotPassword),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(40, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(
                    'Lupa kata sandi?',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.primaryOf(context),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: desktop ? 14 : 8),
            PrimaryButton(
              label: 'Masuk',
              isLoading: isSubmitting,
              onPressed: _submit,
              showArrow: false,
              height: desktop ? 52 : 48,
            ),
            SizedBox(height: desktop ? 20 : 14),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Belum punya akun? ',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondaryOf(context),
                      fontSize: 11,
                    ),
                  ),
                  GestureDetector(
                    onTap: isSubmitting
                        ? null
                        : () => context.go(AppRoutes.register),
                    child: Text(
                      'Daftar',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primaryOf(context),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: AppColors.surfaceSecondaryOf(context),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    size: 12,
                    color: AppColors.textSecondaryOf(context),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Keamanan data inventaris toko terenkripsi',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondaryOf(context),
                        fontSize: 9,
                      ),
                    ),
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

class _LoginHero extends StatelessWidget {
  const _LoginHero({required this.color, this.desktop = false});

  final Color color;
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final illustrationWidth =
            (constraints.maxWidth * 0.43).clamp(132.0, 240.0);
        final desiredMobileImageWidth =
            (constraints.maxWidth * 0.55).clamp(190.0, 320.0);
        final maximumMobileImageWidth = constraints.maxHeight * 0.95;
        final double imageWidth = desktop
            ? (constraints.maxWidth * 0.5).clamp(200.0, 280.0).toDouble()
            : (desiredMobileImageWidth < maximumMobileImageWidth
                    ? desiredMobileImageWidth
                    : maximumMobileImageWidth)
                .toDouble();
        final imageHeight = imageWidth * (277 / 253);
        final textWidth =
            (constraints.maxWidth - illustrationWidth - 44).clamp(150.0, 440.0);
        final top = desktop
            ? constraints.maxHeight * 0.2
            : constraints.maxHeight * 0.34;
        return ClipRect(
          child: Stack(
            children: [
              Positioned.fill(child: ColoredBox(color: color)),
              Positioned(
                left: desktop ? 40 : 20,
                top: top,
                width: textWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Selamat datang\nkembali',
                      style: textTheme.titleLarge?.copyWith(
                        fontSize: desktop ? 28 : 22,
                        height: 1.12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Masuk untuk mengelola stok dan melihat prediksi kebutuhan toko.',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: desktop ? 14 : 12,
                        height: 1.45,
                        color: AppColors.textSecondaryOf(context),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: desktop ? 12 : -30,
                bottom: desktop ? 12 : -50,
                width: imageWidth,
                height: imageHeight,
                child: Image.asset(
                  'assets/images/Ilustrasi_toko_digital.png',
                  semanticLabel: 'Ilustrasi toko digital',
                  width: imageWidth,
                  height: imageHeight,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
