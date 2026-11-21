import 'package:flutter/material.dart';

import '../../models/admin_model.dart';
import '../../state/admin_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/formatters.dart';
import '../../widgets/avatar_view.dart';
import '../../widgets/feedback.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface_card.dart';

/// Trang chi tiết một người dùng: hồ sơ, thống kê, hoạt động gần nhất và các
/// thao tác quản trị (khóa/mở khóa, đổi vai trò, xóa, gửi thông báo riêng).
class AdminUserDetailPage extends StatefulWidget {
  const AdminUserDetailPage({
    super.key,
    required this.controller,
    required this.user,
  });

  final AdminController controller;
  final AdminUser user;

  @override
  State<AdminUserDetailPage> createState() => _AdminUserDetailPageState();
}

class _AdminUserDetailPageState extends State<AdminUserDetailPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.loadUserDetail(widget.user.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết người dùng'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh),
            onPressed: () => widget.controller.loadUserDetail(
              widget.user.id,
              force: true,
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.controller,
        builder: (BuildContext context, Widget? _) {
          final AdminController controller = widget.controller;
          if (controller.userDetailLoading && controller.userDetail == null) {
            return const LoadingView();
          }
          if (controller.userDetailError != null &&
              controller.userDetail == null) {
            return ErrorView(
              message: controller.userDetailError!,
              onRetry: () =>
                  controller.loadUserDetail(widget.user.id, force: true),
            );
          }
          final AdminUserDetail? detail = controller.userDetail;
          if (detail == null) {
            return const EmptyView(message: 'Không có dữ liệu người dùng.');
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            children: <Widget>[
              _ProfileCard(user: detail.profile),
              const SizedBox(height: AppSpacing.lg),
              _StatsCard(stats: detail.stats),
              const SizedBox(height: AppSpacing.lg),
              _ActionsCard(
                user: detail.profile,
                controller: controller,
                onDeleted: () => Navigator.of(context).maybePop(),
                onChanged: () =>
                    controller.loadUserDetail(widget.user.id, force: true),
              ),
              const SizedBox(height: AppSpacing.lg),
              _ActivitiesCard(items: detail.recentActivities),
            ],
          );
        },
      ),
    );
  }
}

/// Hồ sơ cơ bản của người dùng.
class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textMuted;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              AvatarView(
                name: user.displayName,
                imageUrl: user.avatarUrl,
                size: 56,
                isOnline: user.isOnline,
                showOnlineDot: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      user.displayName,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email ?? 'Chưa có email',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: <Widget>[
                        _Chip(
                          label: user.isAdmin ? 'Quản trị viên' : 'Thành viên',
                          color: user.isAdmin
                              ? AppColors.warning
                              : AppColors.primary,
                        ),
                        _Chip(
                          label: user.isOnline ? 'Online' : 'Offline',
                          color: user.isOnline
                              ? AppColors.success
                              : AppColors.textMuted,
                        ),
                        if (user.isBanned)
                          const _Chip(
                              label: 'Đã khóa', color: AppColors.danger),
                        if (user.isDeleted)
                          const _Chip(
                              label: 'Đã xóa', color: AppColors.textMuted),
                        if (user.isUnverified)
                          const _Chip(
                              label: 'Chưa xác thực', color: AppColors.warning),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Ngày tạo: ${formatDate(user.createdAt)} · '
            'Lần cuối online: ${formatRelativeTime(user.lastSeen)}',
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ],
      ),
    );
  }
}

/// Lưới số liệu tổng hợp của người dùng.
class _StatsCard extends StatelessWidget {
  const _StatsCard({required this.stats});

  final AdminUserStats stats;

  @override
  Widget build(BuildContext context) {
    final List<_StatItem> items = <_StatItem>[
      _StatItem('Bài viết', stats.posts, Icons.article_outlined),
      _StatItem('Bình luận', stats.comments, Icons.mode_comment_outlined),
      _StatItem('Tin nhắn', stats.messages, Icons.chat_bubble_outline),
      _StatItem('Bạn bè', stats.friends, Icons.people_outline),
      _StatItem('Báo cáo bị nhận', stats.reportsReceived, Icons.flag_outlined),
      _StatItem('Báo cáo đã gửi', stats.reportsSent, Icons.outbox_outlined),
    ];
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Thống kê hoạt động',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: items
                .map((_StatItem item) => SizedBox(
                      width: 150,
                      child: _StatTile(item: item),
                    ))
                .toList(growable: false),
          ),
        ],
      ),
    );
  }
}

class _StatItem {
  const _StatItem(this.label, this.value, this.icon);

  final String label;
  final int value;
  final IconData icon;
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.item});

  final _StatItem item;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primary.withAlpha(isDark ? 26 : 16),
        borderRadius: AppSpacing.cardRadius,
      ),
      child: Row(
        children: <Widget>[
          Icon(item.icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${item.value}',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Huy hiệu nhỏ dùng trong trang chi tiết.
class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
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

/// Các thao tác quản trị trên người dùng.
class _ActionsCard extends StatefulWidget {
  const _ActionsCard({
    required this.user,
    required this.controller,
    required this.onDeleted,
    required this.onChanged,
  });

  final AdminUser user;
  final AdminController controller;
  final VoidCallback onDeleted;
  final VoidCallback onChanged;

  @override
  State<_ActionsCard> createState() => _ActionsCardState();
}

class _ActionsCardState extends State<_ActionsCard> {
  Future<void> _toggleBan() async {
    final bool ban = !widget.user.isBanned;
    final bool confirmed = await showConfirmDialog(
      context,
      title: ban ? 'Khóa tài khoản' : 'Mở khóa tài khoản',
      message: ban
          ? 'Tài khoản "${widget.user.displayName}" sẽ bị khóa và không thể đăng nhập.'
          : 'Mở khóa để "${widget.user.displayName}" có thể đăng nhập lại.',
      confirmLabel: ban ? 'Khóa' : 'Mở khóa',
      isDestructive: ban,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final String? error =
        await widget.controller.setUserBanned(widget.user, ban);
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? (ban ? 'Đã khóa tài khoản' : 'Đã mở khóa tài khoản'),
      isError: error != null,
    );
    if (error == null) {
      widget.onChanged();
    }
  }

  Future<void> _changeRole() async {
    final String? role = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => SimpleDialog(
        title: const Text('Đổi vai trò'),
        children: <Widget>[
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop('USER'),
            child: const Text('Thành viên (USER)'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop('ADMIN'),
            child: const Text('Quản trị viên (ADMIN)'),
          ),
        ],
      ),
    );
    if (role == null || role == widget.user.role || !mounted) {
      return;
    }
    final String? error =
        await widget.controller.updateUserRole(widget.user, role);
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? 'Đã cập nhật vai trò',
      isError: error != null,
    );
    if (error == null) {
      widget.onChanged();
    }
  }

  Future<void> _notify() async {
    final TextEditingController messageController = TextEditingController();
    final String? message = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text('Gửi thông báo cho ${widget.user.displayName}'),
          content: TextField(
            controller: messageController,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            maxLength: 500,
            decoration: const InputDecoration(
              hintText: 'Nhập nội dung thông báo...',
              border: OutlineInputBorder(),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext)
                  .pop(messageController.text.trim()),
              child: const Text('Gửi'),
            ),
          ],
        );
      },
    );
    messageController.dispose();
    if (message == null || message.isEmpty || !mounted) {
      return;
    }
    final String? error =
        await widget.controller.notifyUser(widget.user, message);
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? 'Đã gửi thông báo riêng',
      isError: error != null,
    );
  }

  Future<void> _delete() async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Xóa người dùng',
      message: 'Tài khoản "${widget.user.displayName}" sẽ bị ẩn danh và không '
          'thể đăng nhập. Thao tác này không thể hoàn tác.',
      confirmLabel: 'Xóa',
      isDestructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final String? error = await widget.controller.deleteUser(widget.user);
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? 'Đã xóa người dùng',
      isError: error != null,
    );
    if (error == null) {
      widget.onDeleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool busy = widget.controller.notifyUserBusy;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Thao tác quản trị',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              FilledButton.icon(
                onPressed: busy ? null : _toggleBan,
                icon: Icon(widget.user.isBanned
                    ? Icons.lock_open
                    : Icons.lock_outline),
                label: Text(widget.user.isBanned ? 'Mở khóa' : 'Khóa'),
              ),
              OutlinedButton.icon(
                onPressed: busy ? null : _changeRole,
                icon: const Icon(Icons.manage_accounts_outlined),
                label: const Text('Đổi vai trò'),
              ),
              OutlinedButton.icon(
                onPressed: busy ? null : _notify,
                icon: const Icon(Icons.mail_outline),
                label: const Text('Gửi thông báo riêng'),
              ),
              TextButton.icon(
                onPressed: busy ? null : _delete,
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Xóa'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 5 hoạt động gần nhất của người dùng.
class _ActivitiesCard extends StatelessWidget {
  const _ActivitiesCard({required this.items});

  final List<AdminActivityItem> items;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textMuted;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Hoạt động gần nhất',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Người dùng chưa có hoạt động nào.',
                style: TextStyle(fontSize: 12.5, color: muted),
              ),
            )
          else
            ...items.map(
              (AdminActivityItem item) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(_activityIcon(item), size: 20),
                title: Text(
                  item.preview.isEmpty
                      ? _activityLabel(item.actionType)
                      : item.preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
                subtitle: Text(
                  '${_activityLabel(item.actionType)} · '
                  '${formatRelativeTime(item.createdAt)}',
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

IconData _activityIcon(AdminActivityItem item) {
  if (item.isPost) {
    return Icons.article_outlined;
  }
  if (item.isComment) {
    return Icons.mode_comment_outlined;
  }
  if (item.isReaction) {
    return Icons.favorite_outline;
  }
  if (item.isFriendRequest) {
    return Icons.person_add_alt;
  }
  return Icons.history;
}

String _activityLabel(String actionType) {
  switch (actionType) {
    case 'POST':
      return 'Đăng bài viết';
    case 'COMMENT':
      return 'Bình luận';
    case 'REACTION':
      return 'Bày tỏ cảm xúc';
    case 'FRIEND_REQUEST':
      return 'Kết bạn';
    default:
      return 'Hoạt động';
  }
}
