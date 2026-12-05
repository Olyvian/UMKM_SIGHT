import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/validators.dart';
import '../bloc/auth_bloc.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/info_note.dart';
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
  bool _rememberMe = false;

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
                backgroundColor: AppColors.primary,
              ),
            );
          return;
        }
        if (state.errorMessage == null) return;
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
                child: _RegisterHero(
                  desktop: true,
                  onBack: () => context.go(AppRoutes.login),
                ),
              ),
              Expanded(
                flex: 5,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: SizedBox.expand(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        child: _buildRegistrationForm(
                          context,
                          isSubmitting: isSubmitting,
                          desktop: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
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
    final heroHeight =
        (constraints.maxHeight * 0.43).clamp(170.0, 280.0).toDouble();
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
                        width: double.infinity,
                        height: heroHeight,
                        child: _RegisterHero(
                          onBack: () => context.go(AppRoutes.login),
                        ),
                      ),
                      Expanded(
                        child: Transform.translate(
                          offset: const Offset(0, -22),
                          child: _buildRegistrationForm(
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

  Widget _buildRegistrationForm(
    BuildContext context, {
    required bool isSubmitting,
    bool desktop = false,
  }) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        desktop ? 36 : 24,
        desktop ? 28 : 18,
        desktop ? 36 : 24,
        24,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: desktop
            ? BorderRadius.zero
            : const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                'Daftar dengan email',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
            ),
            SizedBox(height: desktop ? 22 : 18),
            AuthTextField(
              label: 'Nama lengkap',
              hint: 'Budi Santoso',
              controller: _nameController,
              prefixIcon: Icons.person_outline_rounded,
              keyboardType: TextInputType.name,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              validator: (value) => Validators.name(value, 'Nama lengkap'),
              enabled: !isSubmitting,
              compact: true,
            ),
            const SizedBox(height: 12),
            AuthTextField(
              label: 'Nama toko',
              hint: 'Toko Berkah Jaya',
              controller: _storeController,
              prefixIcon: Icons.home_outlined,
              textInputAction: TextInputAction.next,
              validator: (value) => Validators.name(value, 'Nama toko'),
              enabled: !isSubmitting,
              compact: true,
            ),
            const SizedBox(height: 12),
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
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.primaryOf(context),
                  fontSize: 11,
                ),
              ),
            ),
            const SizedBox(height: 12),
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
                setState(() => _strength = Validators.passwordStrength(value));
              },
              enabled: !isSubmitting,
              compact: true,
            ),
            const SizedBox(height: 8),
            PasswordStrengthBar(level: _strength),
            const SizedBox(height: 12),
            AuthTextField(
              label: 'Konfirmasi kata sandi',
              hint: 'Masukkan ulang kata sandi',
              controller: _confirmController,
              prefixIcon: Icons.lock_outline_rounded,
              isPassword: true,
              textInputAction: TextInputAction.done,
              validator: (value) =>
                  Validators.confirmPassword(value, _passwordController.text),
              onFieldSubmitted: (_) => _submit(),
              enabled: !isSubmitting,
              compact: true,
            ),
            const SizedBox(height: 8),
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
              ],
            ),
            const SizedBox(height: 8),
            PrimaryButton(
              label: 'Daftar',
              isLoading: isSubmitting,
              onPressed: _submit,
              showArrow: false,
              height: 48,
            ),
            const SizedBox(height: 18),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Sudah punya akun? ',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondaryOf(context),
                    ),
                  ),
                  GestureDetector(
                    onTap:
                        isSubmitting ? null : () => context.go(AppRoutes.login),
                    child: Text(
                      'Masuk',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.primaryOf(context),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const InfoNote(
              icon: Icons.verified_user_rounded,
              text: 'Data bisnis Anda dienkripsi dan terlindungi aman.',
            ),
          ],
        ),
      ),
    );
  }
}

class _RegisterHero extends StatelessWidget {
  const _RegisterHero({required this.onBack, this.desktop = false});

  final VoidCallback onBack;
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final reservedIllustrationWidth =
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
            (constraints.maxWidth - reservedIllustrationWidth - 44)
                .clamp(150.0, 440.0);
        final textTop = desktop
            ? constraints.maxHeight * 0.2
            : constraints.maxHeight * 0.34;

        return ClipRect(
          child: Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(color: AppColors.primaryTintOf(context)),
              ),
              Positioned(
                left: desktop ? 40 : 12,
                top: 8,
                child: IconButton(
                  tooltip: 'Kembali ke halaman masuk',
                  onPressed: onBack,
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: AppColors.textPrimaryOf(context),
                  ),
                ),
              ),
              Positioned(
                left: desktop ? 40 : 24,
                top: textTop,
                width: textWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Buat Akun\nUMKM Sight',
                      style: textTheme.titleLarge?.copyWith(
                        fontSize: desktop ? 28 : 24,
                        height: 1.12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: AppColors.textPrimaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Mulai pantau risiko stok habis dengan prediksi cerdas.',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: desktop ? 14 : 13,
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
