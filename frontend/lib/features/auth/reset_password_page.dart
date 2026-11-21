import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/di/app_scope.dart';
import '../../theme/app_colors.dart';
import '../../utils/validators.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_scaffold.dart';
import '../../widgets/feedback.dart';

/// Bước 2 của luồng quên mật khẩu: nhập token trong email + mật khẩu mới.
/// Thành công thì quay về màn đăng nhập.
class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _tokenController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _isSending = false;

  @override
  void dispose() {
    _tokenController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    setState(() => _isSending = true);
    try {
      await AppScope.of(context).authService.resetPassword(
            token: _tokenController.text,
            newPassword: _passwordController.text,
          );
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Đặt lại mật khẩu thành công. Hãy đăng nhập lại.'),
        ),
      );
      // Quay về màn đăng nhập (route gốc của AppGate khi chưa có phiên).
      Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color subtitleColor =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    return AuthScaffold(
      title: 'Đặt lại mật khẩu',
      subtitle:
          'Dán mã đặt lại trong email (log backend có nhãn [PasswordReset]) rồi chọn mật khẩu mới.',
      showBack: true,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppTextField(
              controller: _tokenController,
              label: 'Mã đặt lại',
              hint: 'Dán mã trong email',
              prefixIcon: Icons.vpn_key_outlined,
              textInputAction: TextInputAction.next,
              validator: (String? value) =>
                  Validators.required(value, label: 'Mã đặt lại'),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _passwordController,
              label: 'Mật khẩu mới',
              hint: 'Tối thiểu 6 ký tự',
              prefixIcon: Icons.lock_outline,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.next,
              validator: Validators.password,
              suffix: IconButton(
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _confirmController,
              label: 'Nhập lại mật khẩu mới',
              hint: 'Nhập lại mật khẩu',
              prefixIcon: Icons.lock_reset,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              validator: (String? value) =>
                  Validators.confirmPassword(value, _passwordController.text),
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 18),
            AppButton(
              label: 'Đặt lại mật khẩu',
              icon: Icons.check_circle_outline,
              isLoading: _isSending,
              onPressed: _submit,
            ),
            const SizedBox(height: 10),
            Text(
              'Mã chỉ dùng được một lần và hết hạn sau 30 phút.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: subtitleColor),
            ),
          ],
        ),
      ),
    );
  }
}
