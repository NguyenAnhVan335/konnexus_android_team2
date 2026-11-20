import 'package:flutter/material.dart';

import '../../../models/chat_model.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/avatar_view.dart';
import '../../../widgets/linkified_text.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.showSender = false,
  });

  final ChatMessage message;

  /// Chat nhóm: hiện tên và avatar nhỏ của người gửi cho tin của người khác.
  final bool showSender;

  @override
  Widget build(BuildContext context) {
    final bool isMine = message.isMine;
    final Widget bubble = _buildBubble(context);
    if (isMine || !showSender) {
      return Align(
        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
        child: bubble,
      );
    }
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String senderName = (message.senderName ?? '').trim();
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AvatarView(
            name: senderName.isEmpty ? 'Thành viên' : senderName,
            imageUrl: message.senderAvatarUrl,
            size: 26,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(left: 2, bottom: 2),
                  child: Text(
                    senderName.isEmpty ? 'Thành viên' : senderName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textMuted,
                    ),
                  ),
                ),
                bubble,
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBubble(BuildContext context) {
    final bool isMine = message.isMine;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color background = isMine
        ? Theme.of(context).colorScheme.primary
        : (isDark ? AppColors.darkSurface : AppColors.surfaceMuted);
    final Color foreground = isMine
        ? Colors.white
        : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary);
    // Tin chỉ có tệp đính kèm: backend cũng hiển thị "[Hình ảnh]" ở danh sách.
    final String text = message.text.isNotEmpty
        ? message.text
        : (message.attachmentUrl == null ? '' : '[Hình ảnh]');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.74,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(14),
          topRight: const Radius.circular(14),
          bottomLeft: Radius.circular(isMine ? 14 : 4),
          bottomRight: Radius.circular(isMine ? 4 : 14),
        ),
        border:
            isMine ? null : Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          LinkifiedText(
            text,
            style: TextStyle(fontSize: 13.5, height: 1.35, color: foreground),
            linkStyle: TextStyle(
              fontSize: 13.5,
              height: 1.35,
              color: foreground,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: foreground,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            _timeOnly(message.sentAt),
            style: TextStyle(
              fontSize: 9.5,
              color: isMine ? Colors.white70 : AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  String _timeOnly(DateTime time) {
    final String hour = time.hour.toString().padLeft(2, '0');
    final String minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

