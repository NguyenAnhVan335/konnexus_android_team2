import 'package:flutter/material.dart';

import '../../../core/di/app_scope.dart';
import '../../../models/chat_model.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/formatters.dart';
import '../../../widgets/avatar_view.dart';
import '../../../widgets/surface_card.dart';

/// Một dòng cuộc trò chuyện trong danh sách Tin nhắn.
class ChatThreadTile extends StatelessWidget {
  const ChatThreadTile({super.key, required this.thread, required this.onTap});

  final ChatThread thread;
  final VoidCallback onTap;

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
    final String preview = lastMessage.isEmpty
        ? 'Chưa có tin nhắn'
        : (myId.isNotEmpty && thread.lastSenderId == myId
            ? 'Bạn: $lastMessage'
            : lastMessage);
    return SurfaceCard(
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
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        thread.participantName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: unread ? FontWeight.w700 : FontWeight.w600,
                          color: strong,
                        ),
                      ),
                    ),
                    Text(
                      formatRelativeTime(thread.lastMessageAt),
                      style: TextStyle(
                        fontSize: 10.5,
                        color: unread ? AppColors.primary : muted,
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
                          color: unread ? strong : secondary,
                          fontWeight:
                              unread ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ),
                    if (unread) ...<Widget>[
                      const SizedBox(width: 8),
                      _UnreadBadge(count: thread.unreadCount),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Số tin chưa đọc của một hội thoại (tối đa hiển thị "99+").
class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.danger,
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

