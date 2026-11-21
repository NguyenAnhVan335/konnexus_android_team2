import 'package:flutter/material.dart';

import '../../models/admin_model.dart';
import '../../state/admin_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/formatters.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/state_views.dart';
import 'admin_page_scaffold.dart';

/// Nhật ký thao tác quản trị (mới nhất trước), phân trang server-side.
class AuditPage extends StatefulWidget {
  const AuditPage({super.key, required this.controller});

  final AdminController controller;

  @override
  State<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends State<AuditPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.loadAudit();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AdminController controller = widget.controller;
        return AdminPageScaffold(
          title: 'Nhật ký admin',
          actions: <Widget>[
            IconButton(
              tooltip: 'Làm mới',
              icon: const Icon(Icons.refresh),
              onPressed: () => controller.loadAudit(),
            ),
          ],
          child: _buildBody(controller),
        );
      },
    );
  }

  Widget _buildBody(AdminController controller) {
    if (controller.auditLoading && controller.audit.isEmpty) {
      return const LoadingView();
    }
    if (controller.auditError != null && controller.audit.isEmpty) {
      return ErrorView(
        message: controller.auditError!,
        onRetry: () => controller.loadAudit(),
      );
    }
    if (controller.auditTotal == 0) {
      return const EmptyView(
        message: 'Chưa có thao tác quản trị nào.',
        icon: Icons.history,
      );
    }
    return Column(
      children: <Widget>[
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
            itemCount: controller.audit.length,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: AppSpacing.sm),
            itemBuilder: (BuildContext context, int index) =>
                _AuditRow(log: controller.audit[index]),
          ),
        ),
        _AuditPager(controller: controller),
      ],
    );
  }
}

/// Một dòng nhật ký: hành động, admin thực hiện, thời gian và chi tiết.
class _AuditRow extends StatelessWidget {
  const _AuditRow({required this.log});

  final AdminAuditLog log;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final Color color = _actionColor(log.action);
    final String? detail =
        (log.detail ?? '').trim().isEmpty ? null : log.detail;
    final String? target = (log.targetType ?? '').trim().isEmpty
        ? null
        : '${log.targetType}${(log.targetId ?? '').trim().isEmpty ? '' : ' · ${log.targetId}'}';

    return SurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withAlpha(28),
              borderRadius: AppSpacing.fieldRadius,
            ),
            child: Icon(_actionIcon(log.action), size: 18, color: color),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        _actionLabel(log.action),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      formatDateTime(log.createdAt),
                      style: TextStyle(fontSize: 11.5, color: secondary),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Bởi ${log.adminName}',
                  style: TextStyle(fontSize: 11.5, color: secondary),
                ),
                if (detail != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(detail, style: const TextStyle(fontSize: 12.5)),
                ],
                if (target != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    'Đối tượng: $target',
                    style: TextStyle(fontSize: 11.5, color: secondary),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Thanh chuyển trang cho nhật ký.
class _AuditPager extends StatelessWidget {
  const _AuditPager({required this.controller});

  final AdminController controller;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final int totalPages =
        controller.auditTotalPages <= 0 ? 1 : controller.auditTotalPages;
    final bool canPrev = controller.auditPage > 0;
    final bool canNext = controller.auditPage + 1 < totalPages;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          Text(
            'Trang ${controller.auditPage + 1}/$totalPages · '
            '${controller.auditTotal} mục',
            style: TextStyle(
              fontSize: 12.5,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton(
            tooltip: 'Trang trước',
            icon: const Icon(Icons.chevron_left),
            onPressed: canPrev
                ? () => controller.loadAudit(page: controller.auditPage - 1)
                : null,
          ),
          IconButton(
            tooltip: 'Trang sau',
            icon: const Icon(Icons.chevron_right),
            onPressed: canNext
                ? () => controller.loadAudit(page: controller.auditPage + 1)
                : null,
          ),
        ],
      ),
    );
  }
}

/// Tên tiếng Việt của mã hành động backend.
String _actionLabel(String action) {
  switch (action.trim().toUpperCase()) {
    case 'BAN_USER':
      return 'Khóa tài khoản';
    case 'UNBAN_USER':
      return 'Mở khóa tài khoản';
    case 'UPDATE_ROLE':
      return 'Đổi vai trò';
    case 'DELETE_USER':
      return 'Xóa người dùng';
    case 'DELETE_ROOM':
      return 'Xóa phòng chat';
    case 'ENABLE_BOT':
      return 'Bật trợ lý Charles';
    case 'DISABLE_BOT':
      return 'Tắt trợ lý Charles';
    case 'CREATE_ANNOUNCEMENT':
      return 'Gửi thông báo hệ thống';
    case 'DELETE_POST':
      return 'Xóa bài viết';
    case 'RESTORE_POST':
      return 'Khôi phục bài viết';
    case 'HANDLE_REPORT':
      return 'Xử lý báo cáo';
    default:
      final String value = action.trim();
      return value.isEmpty ? 'Thao tác' : value;
  }
}

/// Icon theo nhóm hành động.
IconData _actionIcon(String action) {
  final String value = action.toUpperCase();
  if (value.contains('BOT')) {
    return Icons.smart_toy_outlined;
  }
  if (value.contains('BAN')) {
    return Icons.lock_outline;
  }
  if (value.contains('ROLE')) {
    return Icons.manage_accounts_outlined;
  }
  if (value.contains('DELETE')) {
    return Icons.delete_outline;
  }
  if (value.contains('POST')) {
    return Icons.article_outlined;
  }
  return Icons.history;
}

/// Màu theo nhóm hành động.
Color _actionColor(String action) {
  final String value = action.toUpperCase();
  if (value.contains('DELETE')) {
    return AppColors.danger;
  }
  if (value.contains('BAN')) {
    return AppColors.warning;
  }
  if (value.contains('BOT')) {
    return AppColors.success;
  }
  return AppColors.primary;
}
