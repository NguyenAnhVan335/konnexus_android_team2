import 'package:flutter/material.dart';

import '../core/api/api_exception.dart';
import '../core/di/app_scope.dart';
import '../models/interaction_model.dart';
import '../models/post_model.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'feedback.dart';
import 'media_gallery.dart';
import 'post_actions.dart';
import 'post_header.dart';
import 'surface_card.dart';

/// Thẻ bài viết theo wireframe: header xanh (tác giả + menu), thân trắng,
/// footer xanh (Cảm xúc / Bình luận / Chia sẻ).
class PostCard extends StatefulWidget {
  const PostCard({
    super.key,
    required this.post,
    this.authorName,
    this.authorAvatarUrl,
    this.onTap,
    this.onAuthorTap,
    this.onLike,
    this.onComment,
    this.onShare,
    this.onEdit,
    this.onDelete,
    this.onReport,
    this.showActions = true,
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  final PostModel post;
  final String? authorName;
  final String? authorAvatarUrl;
  final VoidCallback? onTap;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onShare;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;
  final bool showActions;
  final EdgeInsetsGeometry margin;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _expanded = false;
  late bool _bookmarked = widget.post.bookmarked;

  @override
  void didUpdateWidget(covariant PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.bookmarked != widget.post.bookmarked) {
      _bookmarked = widget.post.bookmarked;
    }
  }

  /// Lưu/bỏ lưu bài viết với cập nhật lạc quan; lỗi thì hoàn tác.
  Future<void> _toggleBookmark() async {
    final bool next = !_bookmarked;
    setState(() => _bookmarked = next);
    try {
      await AppScope.of(context)
          .postService
          .setBookmark(widget.post.id, bookmarked: next);
      if (mounted) {
        showAppSnackBar(
          context,
          next ? 'Đã lưu bài viết' : 'Đã bỏ lưu bài viết',
        );
      }
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _bookmarked = !next);
      showAppSnackBar(context, error.userMessage, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PostModel post = widget.post;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primary = Theme.of(context).colorScheme.primary;
    final Color textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final String name = widget.authorName ?? post.author.displayName;
    final String? avatarUrl = widget.authorAvatarUrl ?? post.author.avatarUrl;
    final String content = (post.content ?? '').trim();
    // Không cho tự báo cáo bài của mình; màn hình có thể truyền onReport riêng.
    final String currentUserId = AppScope.of(context).session.userId ?? '';
    final bool canReport = widget.onReport != null ||
        (currentUserId.isNotEmpty &&
            post.author.id.isNotEmpty &&
            post.author.id != currentUserId);
    final Map<String, int> reactions = _reactionSummary(post);

    return SurfaceCard(
      margin: widget.margin,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PostHeader(
            post: post,
            name: name,
            avatarUrl: avatarUrl,
            onAuthorTap: widget.onAuthorTap,
            onEdit: widget.onEdit,
            onDelete: widget.onDelete,
            onReport:
                canReport ? (widget.onReport ?? () => _reportPost()) : null,
            bookmarked: _bookmarked,
            onBookmark: _toggleBookmark,
          ),
          InkWell(
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (content.isNotEmpty)
                    _PostContent(
                      content: content,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.5,
                        color: textColor,
                      ),
                      primary: primary,
                      expanded: _expanded,
                      onToggle: () => setState(() => _expanded = !_expanded),
                    ),
                  if (post.media.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    MediaGallery(items: post.media),
                  ],
                  if (reactions.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: <Widget>[
                        for (final MapEntry<String, int> entry
                            in reactions.entries)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: primary.withAlpha(isDark ? 60 : 20),
                              borderRadius: AppSpacing.pillRadius,
                            ),
                            child: Text(
                              '${reactionEmojiText(entry.key)} ${entry.value}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.primarySoft
                                    : AppColors.primaryDark,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (post.edited)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Đã chỉnh sửa',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (widget.showActions)
            PostActionsBar(
              likeCount: post.likeCount,
              commentCount: post.commentCount,
              liked: post.liked,
              reactionType: post.myReaction,
              onLike: widget.onLike,
              onComment: widget.onComment,
              onShare: widget.onShare,
            ),
        ],
      ),
    );
  }

  /// Mở hộp thoại chọn lý do rồi gửi báo cáo bài viết lên backend.
  Future<void> _reportPost() async {
    final ReportReason? draft = await showReportReasonDialog(
      context,
      targetLabel: 'bài viết này',
    );
    if (draft == null || !mounted) {
      return;
    }
    try {
      await AppScope.of(context).reportService.createReport(
            targetType: ReportTargets.post,
            targetId: widget.post.id,
            reason: draft.reason,
          );
      if (mounted) {
        showAppSnackBar(context, 'Đã gửi báo cáo, quản trị viên sẽ xem xét.');
      }
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      // 409: người dùng đã báo cáo nội dung này và báo cáo còn chờ xử lý.
      showAppSnackBar(
        context,
        error.statusCode == 409
            ? 'Bạn đã báo cáo bài viết này và báo cáo đang chờ xử lý.'
            : error.userMessage,
        isError: error.statusCode != 409,
      );
    }
  }

  Map<String, int> _reactionSummary(PostModel post) {
    final ReactionSummary? summary = post.reactions;
    if (summary == null || summary.byType.isEmpty) {
      return const <String, int>{};
    }
    return summary.byType;
  }
}

/// Nội dung bài viết, tự rút gọn sau 6 dòng (đo theo text scale thực tế).
class _PostContent extends StatelessWidget {
  const _PostContent({
    required this.content,
    required this.style,
    required this.primary,
    required this.expanded,
    required this.onToggle,
  });

  final String content;
  final TextStyle style;
  final Color primary;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final TextPainter painter = TextPainter(
          text: TextSpan(text: content, style: style),
          maxLines: 6,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final bool canExpand = painter.didExceedMaxLines;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              content,
              maxLines: expanded ? null : 6,
              overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
              style: style,
            ),
            if (canExpand || expanded)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    expanded ? 'Thu gọn' : 'Xem thêm',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: primary,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
