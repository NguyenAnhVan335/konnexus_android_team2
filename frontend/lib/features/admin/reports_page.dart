import 'package:flutter/material.dart';

import '../../models/admin_model.dart';
import '../../state/admin_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/formatters.dart';
import '../../widgets/feedback.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface_card.dart';
import 'admin_page_scaffold.dart';

/// Hàng đợi báo cáo vi phạm theo trạng thái, kèm thao tác xử lý nhanh.
class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key, required this.controller});

  final AdminController controller;

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  String _status = 'PENDING';
  String _targetType = '';

  @override
  void initState() {
    super.initState();
    widget.controller.loadReports(status: _status);
  }

  void _onStatusChanged(String status) {
    if (status == _status) {
      return;
    }
    setState(() => _status = status);
    widget.controller.loadReports(status: status, page: 0);
  }

  void _onTargetTypeChanged(String? value) {
    final String targetType = value ?? '';
    if (targetType == _targetType) {
      return;
    }
    setState(() => _targetType = targetType);
    widget.controller.loadReports(targetType: targetType, page: 0);
  }

  /// Xác nhận rồi gửi quyết định xử lý báo cáo lên backend.
  Future<void> _handle(
    AdminReport report, {
    required String status,
    required String action,
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      isDestructive: destructive,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final String? error = await widget.controller.handleReport(
      report,
      status: status,
      action: action,
    );
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? 'Đã xử lý báo cáo',
      isError: error != null,
    );
  }

  Future<void> _removeContent(AdminReport report) {
    return _handle(
      report,
      status: 'RESOLVED',
      action: 'DELETE_TARGET',
      title: 'Gỡ nội dung bị báo cáo',
      message: 'Nội dung "${report.displayTarget}" sẽ bị gỡ và tác giả nhận '
          'thông báo. Tiếp tục?',
      confirmLabel: 'Gỡ nội dung',
      destructive: true,
    );
  }

  Future<void> _banAuthor(AdminReport report) {
    return _handle(
      report,
      status: 'RESOLVED',
      action: 'BAN_USER',
      title: 'Khóa tác giả',
      message: 'Tài khoản "${report.targetOwnerName}" sẽ bị khóa và không thể '
          'đăng nhập. Tiếp tục?',
      confirmLabel: 'Khóa tài khoản',
      destructive: true,
    );
  }

  Future<void> _dismiss(AdminReport report) {
    return _handle(
      report,
      status: 'DISMISSED',
      action: 'NONE',
      title: 'Bỏ qua báo cáo',
      message:
          'Báo cáo này sẽ được đánh dấu bỏ qua và không áp dụng hành động.',
      confirmLabel: 'Bỏ qua',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AdminController controller = widget.controller;
        return AdminPageScaffold(
          title: 'Báo cáo vi phạm',
          actions: <Widget>[
            IconButton(
              tooltip: 'Làm mới',
              icon: const Icon(Icons.refresh),
              onPressed: controller.reportsLoading
                  ? null
                  : () => controller.loadReports(),
            ),
          ],
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    for (final MapEntry<String, String> entry
                        in _statusLabels.entries)
                      FilterChip(
                        label: Text(entry.value),
                        selected: _status == entry.key,
                        onSelected: (_) => _onStatusChanged(entry.key),
                      ),
                    SizedBox(
                      width: 200,
                      child: DropdownButtonFormField<String>(
                        initialValue: _targetType,
                        decoration: const InputDecoration(
                          labelText: 'Loại đối tượng',
                          isDense: true,
                          border: OutlineInputBorder(
                              borderRadius: AppSpacing.fieldRadius),
                        ),
                        items: const <DropdownMenuItem<String>>[
                          DropdownMenuItem<String>(
                              value: '', child: Text('Tất cả đối tượng')),
                          DropdownMenuItem<String>(
                              value: 'POST', child: Text('Bài viết')),
                          DropdownMenuItem<String>(
                              value: 'COMMENT', child: Text('Bình luận')),
                          DropdownMenuItem<String>(
                              value: 'USER', child: Text('Tài khoản')),
                        ],
                        onChanged: _onTargetTypeChanged,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: _buildBody(controller)),
              _ReportsPager(controller: controller),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody(AdminController controller) {
    if (controller.reportsLoading && controller.reports.isEmpty) {
      return const LoadingView(message: 'Đang tải báo cáo...');
    }
    if (controller.reportsError != null && controller.reports.isEmpty) {
      return ErrorView(
        message: controller.reportsError!,
        onRetry: () => controller.loadReports(),
      );
    }
    if (controller.reports.isEmpty) {
      return const EmptyView(
        message: 'Không có báo cáo nào ở trạng thái này.',
        icon: Icons.flag_outlined,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      itemCount: controller.reports.length,
      itemBuilder: (BuildContext context, int index) {
        final AdminReport report = controller.reports[index];
        return _AdminReportTile(
          report: report,
          busy: controller.reportMutationBusy,
          onRemoveContent: () => _removeContent(report),
          onBanAuthor: () => _banAuthor(report),
          onDismiss: () => _dismiss(report),
        );
      },
    );
  }
}

/// Nhãn tiếng Việt của bộ lọc trạng thái (giữ thứ tự hiển thị).
const Map<String, String> _statusLabels = <String, String>{
  'PENDING': 'Chờ xử lý',
  'RESOLVED': 'Đã xử lý',
  'DISMISSED': 'Bỏ qua',
};

/// Một mục trong hàng đợi báo cáo: đối tượng, lý do, người báo cáo, thao tác.
class _AdminReportTile extends StatelessWidget {
  const _AdminReportTile({
    required this.report,
    required this.busy,
    required this.onRemoveContent,
    required this.onBanAuthor,
    required this.onDismiss,
  });

  final AdminReport report;
  final bool busy;
  final VoidCallback onRemoveContent;
  final VoidCallback onBanAuthor;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final Color statusColor = _statusColor(report.status);
    final bool pending = report.status.isPending;
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: statusColor.withAlpha(26),
                  borderRadius: AppSpacing.fieldRadius,
                ),
                child: Icon(
                  _targetIcon(report.targetType),
                  size: 18,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          '${report.targetType.label} '
                          '${_shortId(report.targetId)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        _StatusBadge(
                          label: report.status.label,
                          color: statusColor,
                        ),
                        Text(
                          formatRelativeTime(report.createdAt),
                          style: TextStyle(fontSize: 11.5, color: secondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Tác giả: ${report.targetOwnerName}',
                      style: TextStyle(fontSize: 12, color: secondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.surfaceMuted,
              borderRadius: AppSpacing.fieldRadius,
            ),
            child: Text(
              report.displayTarget,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Lý do: ${report.displayReason}',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, height: 1.4, color: secondary),
          ),
          const SizedBox(height: 4),
          Text(
            'Người báo cáo: ${report.reporterName}',
            style: TextStyle(fontSize: 12, color: secondary),
          ),
          if (report.handledAt != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              'Đã xử lý ${formatRelativeTime(report.handledAt)}'
              '${report.handledByUsername == null ? '' : ' bởi ${report.handledByUsername}'}',
              style: TextStyle(fontSize: 11.5, color: secondary),
            ),
          ],
          if (pending) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: <Widget>[
                FilledButton.tonalIcon(
                  onPressed:
                      busy || !report.canRemoveTarget ? null : onRemoveContent,
                  icon: const Icon(Icons.delete_outline, size: 17),
                  label: const Text('Gỡ nội dung'),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : onBanAuthor,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.warning,
                  ),
                  icon: const Icon(Icons.lock_outline, size: 17),
                  label: const Text('Khóa tác giả'),
                ),
                TextButton(
                  onPressed: busy ? null : onDismiss,
                  child: const Text('Bỏ qua'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Huy hiệu trạng thái báo cáo.
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: AppSpacing.pillRadius,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// Màu theo trạng thái báo cáo.
Color _statusColor(AdminReportStatus status) {
  switch (status) {
    case AdminReportStatus.pending:
      return AppColors.warning;
    case AdminReportStatus.resolved:
      return AppColors.success;
    case AdminReportStatus.dismissed:
      return AppColors.textMuted;
    case AdminReportStatus.unknown:
      return AppColors.primary;
  }
}

/// Icon theo loại đối tượng bị báo cáo.
IconData _targetIcon(AdminReportTarget target) {
  switch (target) {
    case AdminReportTarget.post:
      return Icons.article_outlined;
    case AdminReportTarget.comment:
      return Icons.mode_comment_outlined;
    case AdminReportTarget.user:
      return Icons.person_outline;
    case AdminReportTarget.unknown:
      return Icons.help_outline;
  }
}

/// UUID rút gọn để hiển thị cạnh nhãn loại đối tượng.
String _shortId(String? value) {
  final String id = (value ?? '').trim();
  if (id.isEmpty) {
    return '';
  }
  return '#${id.length > 8 ? id.substring(0, 8) : id}';
}

/// Thanh chuyển trang của hàng đợi báo cáo.
class _ReportsPager extends StatelessWidget {
  const _ReportsPager({required this.controller});

  final AdminController controller;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final int totalPages =
        controller.reportsTotalPages <= 0 ? 1 : controller.reportsTotalPages;
    final bool canPrev = controller.reportsPage > 0;
    final bool canNext = controller.reportsPage + 1 < totalPages;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          Text(
            'Trang ${controller.reportsPage + 1}/$totalPages · '
            '${controller.reportsTotal} báo cáo',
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
                ? () => controller.loadReports(page: controller.reportsPage - 1)
                : null,
          ),
          IconButton(
            tooltip: 'Trang sau',
            icon: const Icon(Icons.chevron_right),
            onPressed: canNext
                ? () => controller.loadReports(page: controller.reportsPage + 1)
                : null,
          ),
        ],
      ),
    );
  }
}
