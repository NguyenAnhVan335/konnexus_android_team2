import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/di/app_scope.dart';
import '../../core/api/api_exception.dart';
import '../../models/admin_model.dart';
import '../../state/admin_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/formatters.dart';
import '../../utils/share_utils.dart';
import '../../widgets/avatar_view.dart';
import '../../widgets/feedback.dart';
import '../../widgets/paging_bar.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface_card.dart';
import 'admin_page_scaffold.dart';
import 'user_detail_page.dart';

/// Thao tác trong menu từng dòng người dùng.
enum _UserAction { ban, unban, changeRole, delete }

/// Danh sách người dùng: tìm kiếm debounce, lọc role/trạng thái, phân trang
/// server-side và menu thao tác (khóa, đổi role, xóa).
class UsersPage extends StatefulWidget {
  const UsersPage({super.key, required this.controller});

  final AdminController controller;

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounce;
  String _role = '';
  String _status = '';
  String _sort = 'newest';

  @override
  void initState() {
    super.initState();
    widget.controller.loadUsers();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      widget.controller.loadUsers(keyword: value.trim(), page: 0);
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    widget.controller.loadUsers(keyword: '', page: 0);
  }

  void _onRoleChanged(String? value) {
    final String role = value ?? '';
    if (role == _role) {
      return;
    }
    setState(() => _role = role);
    widget.controller.loadUsers(role: role, page: 0);
  }

  void _onStatusChanged(String? value) {
    final String status = value ?? '';
    if (status == _status) {
      return;
    }
    setState(() => _status = status);
    widget.controller.loadUsers(status: status, page: 0);
  }

  void _onSortChanged(String? value) {
    final String sort = value ?? 'newest';
    if (sort == _sort) {
      return;
    }
    setState(() => _sort = sort);
    widget.controller.loadUsers(sort: sort, page: 0);
  }

  /// Mở trang chi tiết người dùng (hồ sơ + thống kê + thao tác).
  Future<void> _openDetail(AdminUser user) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => AdminUserDetailPage(
          controller: widget.controller,
          user: user,
        ),
      ),
    );
  }

  /// Tải users.csv và mở share sheet để lưu/chia sẻ.
  Future<void> _exportUsers(AdminController controller) async {
    try {
      final bytes = await controller.downloadUsersCsv();
      if (!mounted) {
        return;
      }
      await shareCsvBytes(
        bytes,
        fileName: 'konnexus_users.csv',
        subject: 'Danh sách người dùng Konnexus',
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(context, error.userMessage, isError: true);
    }
  }

  Future<void> _handleAction(
    AdminController controller,
    AdminUser user,
    _UserAction action,
  ) async {
    switch (action) {
      case _UserAction.ban:
        await _confirmBan(controller, user, true);
        return;
      case _UserAction.unban:
        await _confirmBan(controller, user, false);
        return;
      case _UserAction.changeRole:
        await _chooseRole(controller, user);
        return;
      case _UserAction.delete:
        await _confirmDelete(controller, user);
        return;
    }
  }

  Future<void> _confirmBan(
    AdminController controller,
    AdminUser user,
    bool ban,
  ) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: ban ? 'Khóa tài khoản' : 'Mở khóa tài khoản',
      message: ban
          ? 'Tài khoản "${user.displayName}" sẽ bị khóa và không thể đăng nhập.'
          : 'Mở khóa để "${user.displayName}" có thể đăng nhập lại.',
      confirmLabel: ban ? 'Khóa' : 'Mở khóa',
      isDestructive: ban,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final String? error = await controller.setUserBanned(user, ban);
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? (ban ? 'Đã khóa tài khoản' : 'Đã mở khóa tài khoản'),
      isError: error != null,
    );
  }

  Future<void> _chooseRole(AdminController controller, AdminUser user) async {
    final String? role = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return SimpleDialog(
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
        );
      },
    );
    if (role == null || !mounted || role == user.role.trim().toUpperCase()) {
      return;
    }
    final String? error = await controller.updateUserRole(user, role);
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ??
          'Đã đổi vai trò thành ${role == 'ADMIN' ? 'quản trị viên' : 'thành viên'}',
      isError: error != null,
    );
  }

  Future<void> _confirmDelete(
    AdminController controller,
    AdminUser user,
  ) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Xóa người dùng',
      message:
          'Tài khoản "${user.displayName}" sẽ bị ẩn danh và không thể khôi phục.',
      confirmLabel: 'Xóa',
      isDestructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final String? error = await controller.deleteUser(user);
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? 'Đã xóa người dùng',
      isError: error != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? myId = AppScope.of(context).session.userId;
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AdminController controller = widget.controller;
        return AdminPageScaffold(
          title: 'Người dùng',
          actions: <Widget>[
            IconButton(
              tooltip: 'Xuất CSV',
              icon: const Icon(Icons.file_download_outlined),
              onPressed:
                  controller.exportBusy ? null : () => _exportUsers(controller),
            ),
            IconButton(
              tooltip: 'Làm mới',
              icon: const Icon(Icons.refresh),
              onPressed: () => controller.loadUsers(),
            ),
          ],
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                child: Column(
                  children: <Widget>[
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _searchController,
                      builder: (BuildContext context, TextEditingValue value,
                          Widget? _) {
                        return TextField(
                          controller: _searchController,
                          onChanged: _onSearchChanged,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Tìm theo tên hoặc email...',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: value.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Xóa tìm kiếm',
                                    icon: const Icon(Icons.clear),
                                    onPressed: _clearSearch,
                                  ),
                            border: const OutlineInputBorder(
                              borderRadius: AppSpacing.fieldRadius,
                            ),
                            isDense: true,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        SizedBox(width: 200, child: _buildRoleFilter()),
                        SizedBox(width: 200, child: _buildStatusFilter()),
                        SizedBox(width: 220, child: _buildSortFilter()),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(child: _buildList(controller, myId)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRoleFilter() {
    return DropdownButtonFormField<String>(
      initialValue: _role,
      decoration: const InputDecoration(
        labelText: 'Vai trò',
        isDense: true,
        border: OutlineInputBorder(borderRadius: AppSpacing.fieldRadius),
      ),
      items: const <DropdownMenuItem<String>>[
        DropdownMenuItem<String>(value: '', child: Text('Tất cả vai trò')),
        DropdownMenuItem<String>(value: 'USER', child: Text('Thành viên')),
        DropdownMenuItem<String>(value: 'ADMIN', child: Text('Quản trị viên')),
      ],
      onChanged: _onRoleChanged,
    );
  }

  Widget _buildStatusFilter() {
    return DropdownButtonFormField<String>(
      initialValue: _status,
      decoration: const InputDecoration(
        labelText: 'Trạng thái',
        isDense: true,
        border: OutlineInputBorder(borderRadius: AppSpacing.fieldRadius),
      ),
      items: const <DropdownMenuItem<String>>[
        DropdownMenuItem<String>(value: '', child: Text('Tất cả trạng thái')),
        DropdownMenuItem<String>(value: 'online', child: Text('Đang online')),
        DropdownMenuItem<String>(value: 'banned', child: Text('Bị khóa')),
      ],
      onChanged: _onStatusChanged,
    );
  }

  Widget _buildSortFilter() {
    return DropdownButtonFormField<String>(
      initialValue: _sort,
      // Co giãn theo bề rộng ô: nhãn dài "Hoạt động gần nhất" không còn đẩy
      // hàng bên trong vượt quá khung (RenderFlex overflowed).
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Sắp xếp',
        isDense: true,
        border: OutlineInputBorder(borderRadius: AppSpacing.fieldRadius),
      ),
      items: const <DropdownMenuItem<String>>[
        DropdownMenuItem<String>(value: 'newest', child: Text('Mới nhất')),
        DropdownMenuItem<String>(
            value: 'active', child: Text('Hoạt động gần nhất')),
        DropdownMenuItem<String>(value: 'name', child: Text('Tên A-Z')),
      ],
      onChanged: _onSortChanged,
    );
  }

  Widget _buildList(AdminController controller, String? myId) {
    if (controller.usersLoading && controller.users.isEmpty) {
      return const LoadingView();
    }
    if (controller.usersError != null && controller.users.isEmpty) {
      return ErrorView(
        message: controller.usersError!,
        onRetry: () => controller.loadUsers(),
      );
    }
    if (controller.usersTotal == 0) {
      return const EmptyView(
        message: 'Không tìm thấy người dùng phù hợp.',
        icon: Icons.people_outline,
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth - 48;
        final bool twoColumns = width >= 600;
        final double cardWidth =
            twoColumns ? (width - AppSpacing.lg) / 2 : width;
        return Column(
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                child: Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: AppSpacing.lg,
                  children: <Widget>[
                    for (final AdminUser user in controller.users)
                      SizedBox(
                        width: cardWidth,
                        child: _UserCard(
                          user: user,
                          isSelf: myId != null && user.id == myId,
                          onTap: () => _openDetail(user),
                          onAction: (_UserAction action) =>
                              _handleAction(controller, user, action),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: PagingBar(
                page: controller.usersPage,
                totalPages: controller.usersTotalPages,
                totalLabel: '${formatCount(controller.usersTotal)} người dùng',
                onPrevious: controller.usersPage > 0
                    ? () => controller.loadUsers(page: controller.usersPage - 1)
                    : null,
                onNext: controller.usersPage + 1 < controller.usersTotalPages
                    ? () => controller.loadUsers(page: controller.usersPage + 1)
                    : null,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Thẻ người dùng trong danh sách quản trị (thay cho dòng bảng khô).
class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.user,
    required this.isSelf,
    required this.onTap,
    required this.onAction,
  });

  final AdminUser user;
  final bool isSelf;
  final VoidCallback onTap;
  final ValueChanged<_UserAction> onAction;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textMuted;
    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.cardRadius,
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AvatarView(
                  name: user.displayName,
                  imageUrl: user.avatarUrl,
                  size: 44,
                  isOnline: user.isOnline,
                  showOnlineDot: true,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        user.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email ?? '—',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          _RoleChip(isAdmin: user.isAdmin),
                          _StatusBadges(user: user),
                        ],
                      ),
                    ],
                  ),
                ),
                if (isSelf)
                  const _Badge(label: 'Bạn', color: AppColors.textMuted)
                else
                  PopupMenuButton<_UserAction>(
                    tooltip: 'Thao tác',
                    icon: const Icon(Icons.more_vert, size: 20),
                    onSelected: onAction,
                    itemBuilder: (BuildContext context) =>
                        <PopupMenuEntry<_UserAction>>[
                      PopupMenuItem<_UserAction>(
                        value:
                            user.isBanned ? _UserAction.unban : _UserAction.ban,
                        child: Row(
                          children: <Widget>[
                            Icon(
                              user.isBanned
                                  ? Icons.lock_open
                                  : Icons.lock_outline,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Text(user.isBanned ? 'Mở khóa' : 'Khóa'),
                          ],
                        ),
                      ),
                      const PopupMenuItem<_UserAction>(
                        value: _UserAction.changeRole,
                        child: Row(
                          children: <Widget>[
                            Icon(Icons.manage_accounts_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Đổi role'),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem<_UserAction>(
                        value: _UserAction.delete,
                        child: Row(
                          children: <Widget>[
                            Icon(Icons.delete_outline,
                                size: 18, color: AppColors.danger),
                            SizedBox(width: 10),
                            Text('Xóa',
                                style: TextStyle(color: AppColors.danger)),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Tham gia: ${formatDate(user.createdAt)}',
              style: TextStyle(fontSize: 11, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip vai trò người dùng.
class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.isAdmin});

  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final Color color = isAdmin ? AppColors.warning : AppColors.primary;
    return _Badge(
      label: isAdmin ? 'Quản trị viên' : 'Thành viên',
      color: color,
    );
  }
}

/// Cụm huy hiệu trạng thái: online, đã khóa, chưa xác thực.
class _StatusBadges extends StatelessWidget {
  const _StatusBadges({required this.user});

  final AdminUser user;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        _Badge(
          label: user.isOnline ? 'Online' : 'Offline',
          color: user.isOnline ? AppColors.success : AppColors.textMuted,
        ),
        if (user.isBanned)
          const _Badge(label: 'Đã khóa', color: AppColors.danger),
        if (user.isDeleted)
          const _Badge(label: 'Đã xóa', color: AppColors.textMuted),
        if (user.isUnverified)
          const _Badge(label: 'Chưa xác thực', color: AppColors.warning),
      ],
    );
  }
}

/// Huy hiệu nhỏ dùng chung trong bảng người dùng.
class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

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
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
