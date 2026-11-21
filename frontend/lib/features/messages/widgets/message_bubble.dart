import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../models/chat_model.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/avatar_view.dart';
import '../../../widgets/linkified_text.dart';
import '../../../widgets/skeleton.dart';
import 'chat_image_viewer.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.showSender = false,
    this.showSeen = false,
    this.showTime = true,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.isGroupChat = false,
    this.onLongPress,
    this.onRetry,
    this.onQuoteTap,
  });

  final ChatMessage message;

  /// Chat nhóm: hiện tên và avatar nhỏ ở tin đầu chuỗi của người gửi.
  final bool showSender;

  /// Chat 1-1: hiện "Đã xem" dưới tin cuối cùng của mình.
  final bool showSeen;

  /// Chỉ tin cuối của chuỗi mới hiện giờ gửi.
  final bool showTime;

  final bool isFirstInGroup;
  final bool isLastInGroup;

  /// Chat nhóm cần thụt lề cho các tin nối tiếp để thẳng hàng với avatar.
  final bool isGroupChat;

  /// Bấm giữ tin nhắn (màn chat dùng để sao chép nội dung).
  final VoidCallback? onLongPress;

  /// Chạm vào tin gửi lỗi để gửi lại.
  final VoidCallback? onRetry;

  /// Chạm vào khung trích dẫn để cuộn tới tin gốc.
  final VoidCallback? onQuoteTap;

  @override
  Widget build(BuildContext context) {
    if (message.isSystem) {
      return GestureDetector(
        onLongPress: onLongPress,
        child: _buildSystemMessage(context),
      );
    }
    final bool isMine = message.isMine;
    final Widget bubble = GestureDetector(
      onLongPress: onLongPress,
      child: _buildBubble(context),
    );
    if (isMine) {
      return Align(alignment: Alignment.centerRight, child: bubble);
    }
    if (!isGroupChat && !showSender) {
      return Align(alignment: Alignment.centerLeft, child: bubble);
    }
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String senderName = (message.senderName ?? '').trim();
    final String displayName = senderName.isEmpty ? 'Thành viên' : senderName;
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (showSender)
            AvatarView(
              name: displayName,
              imageUrl: message.senderAvatarUrl,
              size: 26,
            )
          else
            const SizedBox(width: 26),
          const SizedBox(width: 6),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (showSender)
                  Padding(
                    padding: const EdgeInsets.only(left: 2, bottom: 2),
                    child: Text(
                      displayName,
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

  /// Tin hệ thống: dòng chữ nhỏ căn giữa, không bong bóng, không giờ gửi.
  Widget _buildSystemMessage(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 6),
      child: Center(
        child: Text(
          message.text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.35,
            fontStyle: FontStyle.italic,
            color:
                isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
          ),
        ),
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
    final String text = message.text.trim();
    final String? imageUrl = (message.attachmentUrl ?? '').trim().isEmpty
        ? null
        : message.attachmentUrl!.trim();
    if (message.isRecalled) {
      // Tin thu hồi: in nghiêng, mờ, không hiện nội dung/ảnh cũ.
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.74,
        ),
        decoration: BoxDecoration(
          color: background.withAlpha(isMine ? 150 : 120),
          borderRadius: BorderRadius.circular(14),
          border:
              isMine ? null : Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.block, size: 13, color: foreground.withAlpha(190)),
            const SizedBox(width: 6),
            Text(
              'Tin nhắn đã thu hồi',
              style: TextStyle(
                fontSize: 12.5,
                fontStyle: FontStyle.italic,
                color: foreground.withAlpha(210),
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.74,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(!isMine && !isFirstInGroup ? 6 : 14),
          topRight: Radius.circular(isMine && !isFirstInGroup ? 6 : 14),
          bottomLeft: Radius.circular(!isMine && !isLastInGroup ? 6 : 14),
          bottomRight: Radius.circular(isMine && !isLastInGroup ? 6 : 14),
        ),
        border:
            isMine ? null : Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (message.replyTo != null)
            _buildReplyQuote(context, foreground, isMine),
          if (imageUrl != null) ...<Widget>[
            GestureDetector(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (BuildContext viewerContext) =>
                      ChatImageViewerPage(imageUrl: imageUrl),
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  width: 220,
                  height: 165,
                  fit: BoxFit.cover,
                  placeholder: (BuildContext context, String url) =>
                      const SkeletonBox(width: 220, height: 165, radius: 10),
                  errorWidget:
                      (BuildContext context, String url, Object error) =>
                          Container(
                    width: 220,
                    height: 120,
                    alignment: Alignment.center,
                    color: isMine
                        ? Colors.white.withAlpha(30)
                        : AppColors.primarySoft,
                    child: const Icon(Icons.broken_image_outlined, size: 28),
                  ),
                ),
              ),
            ),
            if (text.isNotEmpty) const SizedBox(height: 6),
          ],
          if (text.isNotEmpty)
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
          if (message.isFailed)
            InkWell(
              onTap: onRetry,
              borderRadius: BorderRadius.circular(6),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.error_outline, size: 12, color: AppColors.danger),
                  SizedBox(width: 4),
                  Text(
                    'Chạm để gửi lại',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.danger,
                    ),
                  ),
                ],
              ),
            )
          else if (showTime ||
              showSeen ||
              message.isSending ||
              message.isEdited)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (message.isSending)
                  Icon(
                    Icons.schedule,
                    size: 11,
                    color: isMine ? Colors.white70 : AppColors.textMuted,
                  )
                else if (showTime)
                  Text(
                    _timeOnly(message.sentAt),
                    style: TextStyle(
                      fontSize: 9.5,
                      color: isMine ? Colors.white70 : AppColors.textMuted,
                    ),
                  ),
                if (message.isEdited)
                  Text(
                    ' · đã chỉnh sửa',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontStyle: FontStyle.italic,
                      color: isMine ? Colors.white70 : AppColors.textMuted,
                    ),
                  ),
                if (showSeen) ...<Widget>[
                  const SizedBox(width: 5),
                  Text(
                    'Đã xem',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontStyle: FontStyle.italic,
                      color: isMine ? Colors.white70 : AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  /// Khung trích dẫn tin được trả lời; chạm để cuộn tới tin gốc.
  Widget _buildReplyQuote(
    BuildContext context,
    Color foreground,
    bool isMine,
  ) {
    final ReplyPreview reply = message.replyTo!;
    final Color accent =
        isMine ? Colors.white : Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onQuoteTap,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
        decoration: BoxDecoration(
          color: isMine
              ? Colors.white.withAlpha(30)
              : Theme.of(context).colorScheme.primary.withAlpha(18),
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: accent, width: 2.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              reply.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
            Text(
              reply.snippet.isEmpty ? '...' : reply.snippet,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.3,
                color: foreground.withAlpha(210),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _timeOnly(DateTime time) {
    final String hour = time.hour.toString().padLeft(2, '0');
    final String minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
