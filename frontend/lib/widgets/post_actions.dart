import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/formatters.dart';

/// Emoji hiển thị cho một `emojiType` do backend trả về.
String reactionEmojiText(String? type) {
  switch ((type ?? '').toUpperCase()) {
    case 'LOVE':
      return '❤️';
    case 'HAHA':
      return '😆';
    case 'WOW':
      return '😮';
    case 'SAD':
      return '😢';
    case 'ANGRY':
      return '😡';
    default:
      return '👍';
  }
}

/// Lý do báo cáo mẫu hiển thị trong hộp thoại "Báo cáo".
const List<String> reportReasonPresets = <String>[
  'Spam hoặc quảng cáo',
  'Ngôn từ thù địch, xúc phạm',
  'Thông tin sai lệch',
  'Nội dung người lớn',
  'Quấy rối hoặc bắt nạt',
];

/// Kết quả hộp thoại báo cáo: lý do cuối cùng đã ghép lý do mẫu + ghi chú.
class ReportReason {
  const ReportReason(this.reason);

  final String reason;
}

/// Mở hộp thoại chọn lý do mẫu + ô nhập thêm (tổng cộng ≤ 500 ký tự).
///
/// Trả `null` khi người dùng huỷ. Dùng chung cho bài viết và bình luận.
Future<ReportReason?> showReportReasonDialog(
  BuildContext context, {
  String targetLabel = 'nội dung này',
}) {
  return showDialog<ReportReason>(
    context: context,
    builder: (BuildContext dialogContext) =>
        _ReportReasonDialog(targetLabel: targetLabel),
  );
}

class _ReportReasonDialog extends StatefulWidget {
  const _ReportReasonDialog({required this.targetLabel});

  final String targetLabel;

  @override
  State<_ReportReasonDialog> createState() => _ReportReasonDialogState();
}

class _ReportReasonDialogState extends State<_ReportReasonDialog> {
  static const int maxLength = 500;

  final TextEditingController _noteController = TextEditingController();
  String? _preset;
  String? _error;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  /// Ghép lý do mẫu với ghi chú, bỏ phần rỗng.
  String get _reason {
    final String note = _noteController.text.trim();
    final String preset = (_preset ?? '').trim();
    if (preset.isEmpty) {
      return note;
    }
    if (note.isEmpty) {
      return preset;
    }
    return '$preset - $note';
  }

  void _submit() {
    final String reason = _reason;
    if (reason.isEmpty) {
      setState(() => _error = 'Hãy chọn một lý do hoặc nhập mô tả.');
      return;
    }
    if (reason.length > maxLength) {
      setState(() => _error = 'Lý do báo cáo tối đa $maxLength ký tự.');
      return;
    }
    Navigator.of(context).pop(ReportReason(reason));
  }

  @override
  Widget build(BuildContext context) {
    final int length = _reason.length;
    return AlertDialog(
      title: const Text('Báo cáo'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Chọn lý do báo cáo ${widget.targetLabel}:',
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final String preset in reportReasonPresets)
                  ChoiceChip(
                    label: Text(preset),
                    selected: _preset == preset,
                    onSelected: (bool selected) {
                      setState(() {
                        _preset = selected ? preset : null;
                        _error = null;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              minLines: 2,
              maxLines: 4,
              maxLength: maxLength,
              onChanged: (_) => setState(() => _error = null),
              buildCounter: (
                BuildContext context, {
                required int currentLength,
                required bool isFocused,
                required int? maxLength,
              }) =>
                  null,
              decoration: const InputDecoration(
                labelText: 'Mô tả thêm (không bắt buộc)',
                hintText: 'Cho quản trị viên biết chi tiết vi phạm...',
              ),
            ),
            Text(
              '$length/$maxLength ký tự',
              style: const TextStyle(fontSize: 11.5),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _error!,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Gửi báo cáo'),
        ),
      ],
    );
  }
}

/// Thanh tác vụ dưới thẻ bài viết: Cảm xúc / Bình luận / Chia sẻ.
class PostActionsBar extends StatelessWidget {
  const PostActionsBar({
    super.key,
    required this.likeCount,
    required this.commentCount,
    required this.liked,
    this.reactionType,
    this.onLike,
    this.onComment,
    this.onShare,
  });

  final int likeCount;
  final int commentCount;
  final bool liked;
  final String? reactionType;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.white,
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _PostAction(
              emoji: liked ? reactionEmojiText(reactionType) : null,
              icon: liked ? null : Icons.thumb_up_alt_outlined,
              label: likeCount > 0
                  ? 'Cảm xúc ${formatCount(likeCount)}'
                  : 'Cảm xúc',
              onTap: onLike,
              isActive: liked,
            ),
          ),
          Expanded(
            child: _PostAction(
              icon: Icons.mode_comment_outlined,
              label: commentCount > 0
                  ? 'Bình luận ${formatCount(commentCount)}'
                  : 'Bình luận',
              onTap: onComment,
            ),
          ),
          Expanded(
            child: _PostAction(
              icon: Icons.share_outlined,
              label: 'Chia sẻ',
              onTap: onShare,
            ),
          ),
        ],
      ),
    );
  }
}

/// Một nút tác vụ, có hiệu ứng nảy khi chạm.
class _PostAction extends StatefulWidget {
  const _PostAction({
    this.icon,
    this.emoji,
    required this.label,
    this.onTap,
    this.isActive = false,
  });

  final IconData? icon;
  final String? emoji;
  final String label;
  final VoidCallback? onTap;
  final bool isActive;

  @override
  State<_PostAction> createState() => _PostActionState();
}

class _PostActionState extends State<_PostAction>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  late final Animation<double> _scale = TweenSequence<double>(
    <TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1, end: 1.28)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 40,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.28, end: 1)
            .chain(CurveTween(curve: Curves.elasticOut)),
        weight: 60,
      ),
    ],
  ).animate(_controller);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    _controller.forward(from: 0);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final Color primary = Theme.of(context).colorScheme.primary;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final Color foreground = widget.isActive ? primary : muted;
    return InkWell(
      onTap: widget.onTap == null ? null : _handleTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            ScaleTransition(
              scale: _scale,
              child: widget.emoji != null
                  ? Text(widget.emoji!, style: const TextStyle(fontSize: 16))
                  : Icon(widget.icon, size: 18, color: foreground),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: foreground,
                  fontWeight:
                      widget.isActive ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
