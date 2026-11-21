import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_logo.dart';
import 'surface_card.dart';

/// Khung chung cho đăng nhập / đăng ký / quên mật khẩu.
///
/// Nền gradient nhẹ từ màu chủ đạo, logo + tiêu đề lớn, nội dung trong thẻ
/// bo tròn; dùng `SingleChildScrollView` + `SafeArea` nên bàn phím không che
/// mất nút gửi.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.showBack = false,
    this.footer,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final bool showBack;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primary = Theme.of(context).colorScheme.primary;
    final Color background =
        isDark ? AppColors.darkBackground : AppColors.background;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final Color headingColor =
        isDark ? AppColors.primarySoft : AppColors.primaryDark;
    return Scaffold(
      extendBodyBehindAppBar: showBack,
      appBar: showBack
          ? AppBar(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              iconTheme: IconThemeData(
                color:
                    isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
              ),
            )
          : null,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
            colors: <Color>[
              primary.withAlpha(isDark ? 46 : 26),
              background,
              background,
            ],
            stops: const <double>[0, 0.45, 1],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, showBack ? 8 : 28, 20, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const Center(child: AppLogo(size: 72)),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: headingColor,
                      ),
                    ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        subtitle!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: muted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SurfaceCard(
                      padding: const EdgeInsets.all(18),
                      child: child,
                    ),
                    if (footer != null) ...<Widget>[
                      const SizedBox(height: 14),
                      footer!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
