import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/di/app_scope.dart';
import '../../navigation/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/validators.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/auth_scaffold.dart';
import '../../widgets/feedback.dart';

/// Bước 1 của luồng quên mật khẩu: nhập email để backend tạo token (30 phút)
/// và ghi link đặt lại ra log (chưa cấu hình SMTP).
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  bool _isSending = false;
  bool _sent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _isSending = true);
    try {
      await AppScope.of(context)
          .authService
          .forgotPassword(_emailController.text);
      if (!mounted) {
        return;
      }
      setState(() => _sent = true);
      showAppSnackBar(
        context,
        'Nếu email tồn tại, hướng dẫn đặt lại mật khẩu đã được gửi.',
      );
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

  void _openResetPage() {
    Navigator.of(context).pushNamed(AppRoutes.resetPassword);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Quên mật khẩu',
      subtitle:
          'Nhập email đã đăng ký. Chúng tôi sẽ gửi mã đặt lại mật khẩu có hiệu lực 30 phút.',
      showBack: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (!_sent) ...<Widget>[
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AppTextField(
                    controller: _emailController,
                    label: 'Email',
                    hint: 'ban@example.com',
                    prefixIcon: Icons.mail_outline,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    validator: Validators.email,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Gửi hướng dẫn',
                    icon: Icons.send_outlined,
                    isLoading: _isSending,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ] else
            _SentNotice(onEnterToken: _openResetPage),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _openResetPage,
            child: const Text('Tôi đã có mã đặt lại'),
          ),
        ],
      ),
    );
  }
}

/// Thông báo sau khi gửi yêu cầu (không tiết lộ email có tồn tại hay không).
class _SentNotice extends StatelessWidget {
  const _SentNotice({required this.onEnterToken});

  final VoidCallback onEnterToken;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color subtitleColor =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.success.withAlpha(18),
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: AppColors.success.withAlpha(70)),
      ),
      child: Column(
        children: <Widget>[
          const Icon(Icons.mark_email_read_outlined,
              color: AppColors.success, size: 30),
          const SizedBox(height: 8),
          const Text(
            'Đã gửi yêu cầu đặt lại mật khẩu',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Mở email (hoặc log backend có nhãn [PasswordReset]) để lấy mã, '
            'sau đó nhập mã ở bước tiếp theo.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, height: 1.4, color: subtitleColor),
          ),
          const SizedBox(height: 12),
          AppButton(
            label: 'Nhập mã đặt lại',
            icon: Icons.password,
            onPressed: onEnterToken,
          ),
        ],
      ),
    );
  }
}
