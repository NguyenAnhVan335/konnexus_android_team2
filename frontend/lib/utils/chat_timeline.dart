import '../models/chat_model.dart';
import 'formatters.dart';

/// Một phần tử trong danh sách tin nhắn đã được gom nhóm để hiển thị.
class ChatTimelineItem {
  const ChatTimelineItem({
    required this.message,
    this.dayLabel,
    this.isFirstInGroup = false,
    this.isLastInGroup = false,
    this.showSender = false,
    this.showTime = false,
  });

  final ChatMessage message;

  /// Nhãn ngày cần chèn phía trên tin này ("Hôm nay", "Hôm qua", ...).
  final String? dayLabel;

  final bool isFirstInGroup;
  final bool isLastInGroup;

  /// Chat nhóm: chỉ tin đầu của chuỗi mới hiện tên/avatar người gửi.
  final bool showSender;

  /// Chỉ tin cuối của chuỗi mới hiện giờ gửi.
  final bool showTime;
}

/// Gom tin nhắn liên tiếp của cùng một người (trong [groupWindow]) và chèn
/// nhãn ngày khi sang ngày mới. Hàm thuần, không phụ thuộc widget.
List<ChatTimelineItem> buildChatTimeline(
  List<ChatMessage> messages, {
  DateTime? now,
  bool isGroup = false,
  Duration groupWindow = const Duration(minutes: 5),
}) {
  final List<ChatTimelineItem> items = <ChatTimelineItem>[];
  for (int i = 0; i < messages.length; i++) {
    final ChatMessage current = messages[i];
    final ChatMessage? previous = i > 0 ? messages[i - 1] : null;
    final ChatMessage? next = i + 1 < messages.length ? messages[i + 1] : null;

    final String? dayLabel =
        previous == null || !isSameLocalDay(previous.sentAt, current.sentAt)
            ? formatDayLabel(current.sentAt, now: now)
            : null;

    if (current.isSystem) {
      items.add(ChatTimelineItem(
        message: current,
        dayLabel: dayLabel,
      ));
      continue;
    }

    final bool sameAsPrevious = _belongsToGroup(
      previous,
      current,
      groupWindow: groupWindow,
    );
    final bool sameAsNext = _belongsToGroup(
      current,
      next,
      groupWindow: groupWindow,
    );
    items.add(ChatTimelineItem(
      message: current,
      dayLabel: dayLabel,
      isFirstInGroup: !sameAsPrevious,
      isLastInGroup: !sameAsNext,
      showSender: isGroup && !current.isMine && !sameAsPrevious,
      showTime: !sameAsNext,
    ));
  }
  return items;
}

/// [current] có nối tiếp chuỗi của [previous] không (cùng người gửi, cùng
/// ngày và cách nhau dưới [groupWindow]).
bool _belongsToGroup(
  ChatMessage? previous,
  ChatMessage? current, {
  required Duration groupWindow,
}) {
  if (previous == null || current == null) {
    return false;
  }
  if (previous.isSystem || current.isSystem) {
    return false;
  }
  if (previous.isMine != current.isMine) {
    return false;
  }
  if (previous.senderId != current.senderId) {
    return false;
  }
  if (!isSameLocalDay(previous.sentAt, current.sentAt)) {
    return false;
  }
  final Duration gap = current.sentAt.difference(previous.sentAt);
  return !gap.isNegative && gap < groupWindow;
}
