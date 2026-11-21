import 'package:flutter/material.dart';

import '../../core/di/app_scope.dart';
import '../../state/admin_controller.dart';
import '../../state/session_controller.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_logo.dart';
import 'announcement_page.dart';
import 'audit_page.dart';
import 'bot_config_page.dart';
import 'dashboard_page.dart';
import 'posts_page.dart';
import 'reports_page.dart';
import 'rooms_page.dart';
import 'users_page.dart';

/// Khung chính của Admin Dashboard: sidebar trái + nội dung phải (IndexedStack).
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;
  AdminController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller == null) {
      _controller = AdminController(service: AppScope.of(context).adminService);
      // Badge số báo cáo chờ xử lý hiển thị ngay khi mở khu quản trị.
      _controller!.refreshPendingReportCount();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final SessionController session = AppScope.of(context).session;
    if (!session.isAdmin) {
      return const _AdminAccessDenied();
    }
    final AdminController controller = _controller!;
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? _) {
        final bool wide = MediaQuery.sizeOf(context).width >= 900;
        return Scaffold(
          body: Row(
            children: <Widget>[
              if (wide)
                _AdminSidebar(
                  index: _index,
                  pendingReports: controller.pendingReportCount,
                  onSelected: (int value) => setState(() => _index = value),
                )
              else
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: (int value) =>
                      setState(() => _index = value),
                  labelType: NavigationRailLabelType.all,
                  destinations: <NavigationRailDestination>[
                    const NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard),
                      label: Text('Tổng quan'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.article_outlined),
                      selectedIcon: Icon(Icons.article),
                      label: Text('Bài viết'),
                    ),
                    NavigationRailDestination(
                      icon: _RailBadgeIcon(
                        icon: Icons.flag_outlined,
                        count: controller.pendingReportCount,
                      ),
                      selectedIcon: _RailBadgeIcon(
                        icon: Icons.flag,
                        count: controller.pendingReportCount,
                      ),
                      label: const Text('Báo cáo'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.campaign_outlined),
                      selectedIcon: Icon(Icons.campaign),
                      label: Text('Thông báo'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.people_outline),
                      selectedIcon: Icon(Icons.people),
                      label: Text('Người dùng'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.forum_outlined),
                      selectedIcon: Icon(Icons.forum),
                      label: Text('Phòng chat'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.history_outlined),
                      selectedIcon: Icon(Icons.history),
                      label: Text('Nhật ký'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.smart_toy_outlined),
                      selectedIcon: Icon(Icons.smart_toy),
                      label: Text('Charles'),
                    ),
                  ],
                ),
              const VerticalDivider(width: 1),
              Expanded(
                child: IndexedStack(
                  index: _index,
                  children: <Widget>[
                    DashboardPage(controller: controller),
                    AdminPostsPage(controller: controller),
                    AdminReportsPage(controller: controller),
                    AnnouncementPage(controller: controller),
                    UsersPage(controller: controller),
                    RoomsPage(controller: controller),
                    AuditPage(controller: controller),
                    BotConfigPage(controller: controller),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({
    required this.index,
    required this.onSelected,
    this.pendingReports = 0,
  });

  final int index;
  final int pendingReports;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 232,
      color: isDark ? AppColors.darkSurface : AppColors.surfaceMuted,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Row(
              children: <Widget>[
                AppLogo(size: 32),
                SizedBox(width: 10),
                Text(
                  'Konnexus Admin',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          _SidebarTile(
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard,
            label: 'Tổng quan',
            selected: index == 0,
            onTap: () => onSelected(0),
          ),
          _SidebarTile(
            icon: Icons.article_outlined,
            selectedIcon: Icons.article,
            label: 'Bài viết',
            selected: index == 1,
            onTap: () => onSelected(1),
          ),
          _SidebarTile(
            icon: Icons.flag_outlined,
            selectedIcon: Icons.flag,
            label: 'Báo cáo',
            selected: index == 2,
            badgeCount: pendingReports,
            onTap: () => onSelected(2),
          ),
          _SidebarTile(
            icon: Icons.campaign_outlined,
            selectedIcon: Icons.campaign,
            label: 'Thông báo',
            selected: index == 3,
            onTap: () => onSelected(3),
          ),
          _SidebarTile(
            icon: Icons.people_outline,
            selectedIcon: Icons.people,
            label: 'Người dùng',
            selected: index == 4,
            onTap: () => onSelected(4),
          ),
          _SidebarTile(
            icon: Icons.forum_outlined,
            selectedIcon: Icons.forum,
            label: 'Phòng chat',
            selected: index == 5,
            onTap: () => onSelected(5),
          ),
          _SidebarTile(
            icon: Icons.history_outlined,
            selectedIcon: Icons.history,
            label: 'Nhật ký admin',
            selected: index == 6,
            onTap: () => onSelected(6),
          ),
          _SidebarTile(
            icon: Icons.smart_toy_outlined,
            selectedIcon: Icons.smart_toy,
            label: 'Cấu hình Charles',
            selected: index == 7,
            onTap: () => onSelected(7),
          ),
          const Spacer(),
          const Divider(height: 1),
          _SidebarTile(
            icon: Icons.arrow_back,
            label: 'Về ứng dụng',
            selected: false,
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedIcon,
    this.badgeCount = 0,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      selected: selected,
      leading: Icon(selected ? (selectedIcon ?? icon) : icon),
      title: Text(label),
      trailing: badgeCount <= 0
          ? null
          : Badge(label: Text(badgeCount > 99 ? '99+' : '$badgeCount')),
      onTap: onTap,
    );
  }
}

/// Icon điều hướng dạng rail kèm badge số báo cáo chờ xử lý.
class _RailBadgeIcon extends StatelessWidget {
  const _RailBadgeIcon({required this.icon, required this.count});

  final IconData icon;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Badge(
      isLabelVisible: count > 0,
      label: Text(count > 99 ? '99+' : '$count'),
      child: Icon(icon),
    );
  }
}

class _AdminAccessDenied extends StatelessWidget {
  const _AdminAccessDenied();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Konnexus Admin')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.lock_outline,
                  size: 48, color: AppColors.textMuted),
              const SizedBox(height: 12),
              const Text(
                'Bạn không có quyền truy cập trang quản trị.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Quay lại'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
