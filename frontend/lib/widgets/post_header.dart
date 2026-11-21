import 'package:flutter/material.dart';

import '../models/post_model.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'avatar_view.dart';
import 'privacy_icon.dart';

/// Phần đầu thẻ bài viết: avatar, tên, thời gian, quyền riêng tư và menu.
class PostHeader extends StatelessWidget {
  const PostHeader({
    super.key,
    required this.post,
    required this.name,
    this.avatarUrl,
    this.onAuthorTap,
    this.onEdit,
    this.onDelete,
    this.onReport,
    this.bookmarked = false,
    this.onBookmark,
  });

  final PostModel post;
  final String name;
  final String? avatarUrl;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;

  /// Trạng thái đã lưu bài viết của người dùng hiện tại.
  final bool bookmarked;

  /// Bật/tắt lưu bài viết (null để ẩn nút).
  final VoidCallback? onBookmark;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primary = Theme.of(context).colorScheme.primary;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textMuted;
    final Color onSurface =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 10),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primary.withAlpha(isDark ? 70 : 24),
            ),
            child: AvatarView(
              name: name,
              imageUrl: avatarUrl,
              size: 38,
              onTap: onAuthorTap,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        formatRelativeTime(post.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: muted, fontSize: 11.5),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(privacyIcon(post.privacy), size: 12, color: muted),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        post.privacy.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: muted, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onBookmark != null)
            IconButton(
              tooltip: bookmarked ? 'Bỏ lưu bài viết' : 'Lưu bài viết',
              icon: Icon(
                bookmarked ? Icons.bookmark : Icons.bookmark_border,
                size: 20,
                color: bookmarked ? primary : muted,
              ),
              onPressed: onBookmark,
            ),
          if (onEdit != null || onDelete != null || onReport != null)
            PopupMenuButton<String>(
              tooltip: 'Phân mở rộng',
              icon: Icon(Icons.more_horiz, color: muted),
              onSelected: (String value) {
                if (value == 'edit') {
                  onEdit?.call();
                } else if (value == 'delete') {
                  onDelete?.call();
                } else if (value == 'report') {
                  onReport?.call();
                }
              },
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                if (onEdit != null)
                  const PopupMenuItem<String>(
                    value: 'edit',
                    child: Text('Chỉnh sửa bài viết'),
                  ),
                if (onDelete != null)
                  const PopupMenuItem<String>(
                    value: 'delete',
                    child: Text('Xoá bài viết'),
                  ),
                if (onReport != null)
                  const PopupMenuItem<String>(
                    value: 'report',
                    child: Text('Báo cáo bài viết'),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
