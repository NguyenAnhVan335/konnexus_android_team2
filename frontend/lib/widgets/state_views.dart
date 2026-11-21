import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'app_button.dart';

/// Trạng thái đang tải.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message = 'Đang tải...'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Icon trạng thái đặt trong vòng tròn nền nhạt.
class _StateBadge extends StatelessWidget {
  const _StateBadge({required this.icon, required this.color, this.size = 72});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withAlpha(isDark ? 46 : 20),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: size * 0.46, color: color),
    );
  }
}

/// Trạng thái lỗi: icon trong vòng tròn, tiêu đề, mô tả và nút thử lại.
class ErrorView extends StatelessWidget {
  const ErrorView({
    super.key,
    required this.message,
    this.onRetry,
    this.title = 'Đã xảy ra lỗi',
    this.icon = Icons.cloud_off_outlined,
    this.compact = false,
  });

  final String message;
  final VoidCallback? onRetry;
  final String title;
  final IconData icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 24,
        vertical: compact ? 18 : 30,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _StateBadge(
            icon: icon,
            color: AppColors.danger,
            size: compact ? 56 : 72,
          ),
          SizedBox(height: compact ? 10 : 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, height: 1.45, color: muted),
          ),
          if (onRetry != null) ...<Widget>[
            const SizedBox(height: 16),
            AppButton(
              label: 'Thử lại',
              icon: Icons.refresh,
              variant: AppButtonVariant.outlined,
              expand: false,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}

/// Trạng thái danh sách rỗng.
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
    this.actionIcon,
    this.title,
    this.description,
    this.compact = false,
  });

  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? actionIcon;

  /// Tiêu đề lớn (tuỳ chọn). Khi có, [message] được dùng làm mô tả nếu
  /// [description] chưa được truyền.
  final String? title;
  final String? description;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primary = Theme.of(context).colorScheme.primary;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final String heading = title ?? message;
    final String? body = description ?? (title == null ? null : message);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 24,
        vertical: compact ? 18 : 30,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _StateBadge(
            icon: icon,
            color: primary,
            size: compact ? 56 : 72,
          ),
          SizedBox(height: compact ? 10 : 14),
          Text(
            heading,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: title == null ? 14 : 16,
              fontWeight: FontWeight.w700,
              height: 1.35,
              color: title == null ? muted : null,
            ),
          ),
          if (body != null && body.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.45, color: muted),
            ),
          ],
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: 16),
            AppButton(
              label: actionLabel!,
              icon: actionIcon,
              variant: AppButtonVariant.outlined,
              expand: false,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}

/// Nhãn ghi chú cho phần dữ liệu mẫu (legacy).
class MockDataBanner extends StatelessWidget {
  const MockDataBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withAlpha(24),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.warning.withAlpha(70)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.info_outline, size: 16, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                  fontSize: 11.5, height: 1.4, color: AppColors.warning),
            ),
          ),
        ],
      ),
    );
  }
}
