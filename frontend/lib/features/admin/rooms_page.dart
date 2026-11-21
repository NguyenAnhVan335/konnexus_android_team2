import 'package:flutter/material.dart';

import '../../models/admin_model.dart';
import '../../state/admin_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/formatters.dart';
import '../../widgets/avatar_view.dart';
import '../../widgets/feedback.dart';
import '../../widgets/paging_bar.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface_card.dart';
import 'admin_page_scaffold.dart';

/// Danh sách phòng chat: số thành viên/tin nhắn/lần nhắn cuối, xóa có xác nhận.
class RoomsPage extends StatefulWidget {
  const RoomsPage({super.key, required this.controller});

  final AdminController controller;

  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.loadRooms();
  }

  Future<void> _confirmDelete(
    AdminController controller,
    AdminRoom room,
  ) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Xóa phòng chat',
      message: 'Phòng "${room.displayName}" cùng ${room.messageCount} tin nhắn '
          'sẽ bị xóa vĩnh viễn.',
      confirmLabel: 'Xóa',
      isDestructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final String? error = await controller.deleteRoom(room);
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? 'Đã xóa phòng chat',
      isError: error != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AdminController controller = widget.controller;
        return AdminPageScaffold(
          title: 'Phòng chat',
          actions: <Widget>[
            IconButton(
              tooltip: 'Làm mới',
              icon: const Icon(Icons.refresh),
              onPressed: () => controller.loadRooms(),
            ),
          ],
          child: _buildList(controller),
        );
      },
    );
  }

  Widget _buildList(AdminController controller) {
    if (controller.roomsLoading && controller.rooms.isEmpty) {
      return const LoadingView();
    }
    if (controller.roomsError != null && controller.rooms.isEmpty) {
      return ErrorView(
        message: controller.roomsError!,
        onRetry: () => controller.loadRooms(),
      );
    }
    if (controller.roomsTotal == 0) {
      return const EmptyView(
        message: 'Chưa có phòng chat nào.',
        icon: Icons.forum_outlined,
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
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                child: Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: AppSpacing.lg,
                  children: <Widget>[
                    for (final AdminRoom room in controller.rooms)
                      SizedBox(
                        width: cardWidth,
                        child: _RoomCard(
                          room: room,
                          onDelete: () => _confirmDelete(controller, room),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
              child: PagingBar(
                page: controller.roomsPage,
                totalPages: controller.roomsTotalPages,
                totalLabel: '${formatCount(controller.roomsTotal)} phòng',
                onPrevious: controller.roomsPage > 0
                    ? () => controller.loadRooms(page: controller.roomsPage - 1)
                    : null,
                onNext: controller.roomsPage + 1 < controller.roomsTotalPages
                    ? () => controller.loadRooms(page: controller.roomsPage + 1)
                    : null,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Thẻ một phòng chat thay cho dòng bảng khô.
class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room, required this.onDelete});

  final AdminRoom room;
  final VoidCallback onDelete;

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
            children: <Widget>[
              AvatarView(
                name: room.displayName,
                imageUrl: room.avatarUrl,
                size: 40,
                fallbackIcon: room.isGroup ? Icons.groups : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      room.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: <Widget>[
                        _TypeChip(isGroup: room.isGroup),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            room.lastMessageAt == null
                                ? 'Chưa có tin nhắn'
                                : formatRelativeTime(room.lastMessageAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Xóa phòng',
                icon: const Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: AppColors.danger,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(height: 1, color: Theme.of(context).dividerColor),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              _RoomMetric(label: 'Thành viên', value: '${room.memberCount}'),
              _RoomMetric(label: 'Tin nhắn', value: '${room.messageCount}'),
              _RoomMetric(label: 'Ngày tạo', value: formatDate(room.createdAt)),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoomMetric extends StatelessWidget {
  const _RoomMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip loại phòng (nhóm / 1-1).
class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.isGroup});

  final bool isGroup;

  @override
  Widget build(BuildContext context) {
    final Color color = isGroup ? AppColors.primary : AppColors.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(30),
        borderRadius: AppSpacing.pillRadius,
      ),
      child: Text(
        isGroup ? 'Nhóm' : '1-1',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
