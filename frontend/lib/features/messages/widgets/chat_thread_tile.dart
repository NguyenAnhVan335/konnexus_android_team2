import 'package:flutter/material.dart';

import '../../../core/di/app_scope.dart';
import '../../../models/chat_model.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/formatters.dart';
import '../../../widgets/avatar_view.dart';
import '../../../widgets/surface_card.dart';

/// Một dòng cuộc trò chuyện trong danh sách Tin nhắn.
class ChatThreadTile extends StatelessWidget {
  const ChatThreadTile({
    super.key,
    required this.thread,
    required this.onTap,
    this.onLongPress,
  });

  final ChatThread thread;
  final VoidCallback onTap;

  /// Bấm giữ để mở menu tắt thông báo/ghim hội thoại.
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textMuted;
    final Color strong =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final String myId = AppScope.of(context).session.userId ?? '';
    final bool unread = thread.hasUnread;
    final String lastMessage = thread.lastMessage.trim();
    final bool isSystemLast = thread.lastMessageIsSystem;
    final String preview = lastMessage.isEmpty
        ? 'Chưa có tin nhắn'
        : (!isSystemLast && myId.isNotEmpty && thread.lastSenderId == myId
            ? 'Bạn: $lastMessage'
            : lastMessage);
    return GestureDetector(
      onLongPress: onLongPress,
      child: SurfaceCard(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        onTap: onTap,
        child: Row(
          children: <Widget>[
            AvatarView(
              name: thread.participantName,
              imageUrl: thread.avatarUrl,
              size: 44,
              // Chỉ chat 1-1 mới có trạng thái online của một người cụ thể.
              showOnlineDot: !thread.isGroup,
              isOnline: thread.isOnline,
              fallbackIcon: thread.isGroup ? Icons.groups_outlined : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      if (thread.pinned) ...<Widget>[
                        const Icon(Icons.push_pin,
                            size: 13, color: AppColors.primary),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          thread.participantName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight:
                                unread ? FontWeight.w700 : FontWeight.w600,
                            color: strong,
                          ),
                        ),
                      ),
                      if (thread.muted) ...<Widget>[
                        Icon(Icons.notifications_off_outlined,
                            size: 13, color: muted),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        formatRelativeTime(thread.lastMessageAt),
                        style: TextStyle(
                          fontSize: 10.5,
                          color: unread && !thread.muted
                              ? AppColors.primary
                              : muted,
                          fontWeight:
                              unread ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontStyle: isSystemLast
                                ? FontStyle.italic
                                : FontStyle.normal,
                            color: unread ? strong : secondary,
                            fontWeight:
                                unread ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (unread) ...<Widget>[
                        const SizedBox(width: 8),
                        _UnreadBadge(
                            count: thread.unreadCount, muted: thread.muted),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Số tin chưa đọc của một hội thoại (tối đa hiển thị "99+").
/// Hội thoại tắt thông báo dùng màu xám để không cộng vào badge footer.
class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count, this.muted = false});

  final int count;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: muted
            ? (isDark ? AppColors.darkBorder : AppColors.textMuted)
            : AppColors.danger,
        borderRadius: BorderRadius.circular(10),
      ),
      constraints: const BoxConstraints(minWidth: 18),
      alignment: Alignment.center,
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
