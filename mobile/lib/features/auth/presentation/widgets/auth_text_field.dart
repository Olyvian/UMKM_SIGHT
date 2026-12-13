import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';

/// Kolom input bergaya desain UMKM Sight: label di atas, isian putih
/// membulat, ikon di kiri atau kanan, dan tombol lihat/sembunyi sandi.
class AuthTextField extends StatefulWidget {
  const AuthTextField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onChanged,
    this.onFieldSubmitted,
    this.prefixIcon,
    this.suffixIcon,
    this.isPassword = false,
    this.trailingLabel,
    this.helper,
    this.inputFormatters,
    this.enabled = true,
    this.compact = false,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final IconData? prefixIcon;
  final IconData? suffixIcon;
  final bool isPassword;

  /// Teks di sisi kanan label, mis. "Wajib aktif" atau tautan "Lupa kata sandi?".
  final Widget? trailingLabel;

  /// Petunjuk kecil di bawah kolom (dengan ikon info).
  final String? helper;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;
  final bool compact;

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  late bool _obscure = widget.isPassword;

  OutlineInputBorder _border(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(6),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget? suffix;
    if (widget.isPassword) {
      suffix = IconButton(
        tooltip: _obscure ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        visualDensity: VisualDensity.compact,
        icon: Icon(
          _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          color: AppColors.textSecondaryOf(context),
          size: widget.compact ? 19 : 22,
        ),
        onPressed: () => setState(() => _obscure = !_obscure),
      );
    } else if (widget.suffixIcon != null) {
      suffix = Icon(widget.suffixIcon,
          color: AppColors.textHintOf(context), size: 20);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              widget.label,
              style: textTheme.bodyMedium?.copyWith(
                fontSize: widget.compact ? 12 : null,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
            const Spacer(),
            if (widget.trailingLabel != null) widget.trailingLabel!,
          ],
        ),
        SizedBox(height: widget.compact ? 6 : 8),
        TextFormField(
          controller: widget.controller,
          enabled: widget.enabled,
          obscureText: _obscure,
          validator: widget.validator,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          autofillHints: widget.autofillHints,
          onChanged: widget.onChanged,
          onFieldSubmitted: widget.onFieldSubmitted,
          inputFormatters: widget.inputFormatters,
          style: TextStyle(
            fontSize: widget.compact ? 13 : 15,
            color: AppColors.textPrimaryOf(context),
          ),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: TextStyle(
              fontSize: widget.compact ? 13 : 15,
              color: AppColors.textHintOf(context),
            ),
            isDense: widget.compact,
            filled: true,
            fillColor: AppColors.surfaceSecondaryOf(context),
            contentPadding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: widget.compact ? 13 : 14,
            ),
            prefixIcon: widget.prefixIcon == null
                ? null
                : Icon(widget.prefixIcon,
                    color: AppColors.textSecondaryOf(context),
                    size: widget.compact ? 19 : 22),
            prefixIconConstraints: widget.compact
                ? const BoxConstraints(minWidth: 42, minHeight: 44)
                : const BoxConstraints(minWidth: 44, minHeight: 48),
            suffixIcon: suffix,
            suffixIconConstraints: widget.compact
                ? const BoxConstraints(minWidth: 42, minHeight: 44)
                : const BoxConstraints(minWidth: 44, minHeight: 48),
            border: _border(AppColors.fieldBorder),
            enabledBorder: _border(AppColors.fieldBorder),
            disabledBorder: _border(AppColors.fieldBorder),
            focusedBorder: _border(AppColors.primary, width: 1.5),
            errorBorder: _border(AppColors.danger),
            focusedErrorBorder: _border(AppColors.danger, width: 1.5),
            errorStyle: const TextStyle(fontSize: 12.5),
          ),
        ),
        if (widget.helper != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.primaryOf(context),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.helper!,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondaryOf(context),
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
