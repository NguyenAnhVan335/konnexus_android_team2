import 'package:flutter_test/flutter_test.dart';
import 'package:konnexus/models/chat_model.dart';
import 'package:konnexus/utils/chat_timeline.dart';
import 'package:konnexus/utils/formatters.dart';

ChatMessage _message(
  String id,
  String? senderId,
  DateTime sentAt, {
  bool isMine = false,
  String type = 'TEXT',
  String text = 'nội dung',
}) {
  return ChatMessage(
    id: id,
    threadId: 'conv-1',
    text: text,
    sentAt: sentAt,
    isMine: isMine,
    senderId: senderId,
    messageType: type,
  );
}

void main() {
  group('formatDayLabel', () {
    final DateTime now = DateTime(2026, 11, 21, 10, 30);

    test('cùng ngày là Hôm nay, kể cả sát nửa đêm', () {
      expect(
        formatDayLabel(DateTime(2026, 11, 21, 0, 0), now: now),
        'Hôm nay',
      );
      expect(
        formatDayLabel(DateTime(2026, 11, 21, 23, 59), now: now),
        'Hôm nay',
      );
    });

    test('qua nửa đêm một phút là Hôm qua', () {
      expect(
        formatDayLabel(
          DateTime(2026, 11, 20, 23, 59, 59),
          now: DateTime(2026, 11, 21, 0, 0, 1),
        ),
        'Hôm qua',
      );
    });

    test('cùng năm hiển thị thứ + ngày/tháng', () {
      expect(
        formatDayLabel(DateTime(2026, 11, 19, 9), now: now),
        'thứ Năm, 19/11',
      );
      expect(
        formatDayLabel(DateTime(2026, 11, 22, 9), now: now),
        'Chủ nhật, 22/11',
      );
    });

    test('khác năm hiển thị đầy đủ ngày/tháng/năm', () {
      expect(
        formatDayLabel(DateTime(2025, 11, 19, 9), now: now),
        '19/11/2025',
      );
    });

    test('so sánh theo ngày lịch, không theo số giờ chênh lệch', () {
      // Cách nhau chưa tới 24 giờ nhưng khác ngày lịch -> vẫn là Hôm qua.
      expect(
        formatDayLabel(
          DateTime(2026, 11, 20, 23, 30),
          now: DateTime(2026, 11, 21, 1, 0),
        ),
        'Hôm qua',
      );
    });

    test('dùng đúng trường ngày của DateTime được truyền vào (múi giờ)', () {
      // Không tự đổi sang múi giờ khác: 20/11 (UTC) vẫn là ngày 20/11.
      expect(
        formatDayLabel(
          DateTime.utc(2026, 11, 20, 23, 30),
          now: DateTime(2026, 11, 21, 8, 0),
        ),
        'Hôm qua',
      );
    });
  });

  group('buildChatTimeline', () {
    final DateTime now = DateTime(2026, 11, 21, 12);
    final List<ChatMessage> messages = <ChatMessage>[
      _message('m0', 'a', DateTime(2026, 11, 20, 23, 50)),
      _message('m1', 'a', DateTime(2026, 11, 21, 0, 0)),
      _message('m2', 'a', DateTime(2026, 11, 21, 0, 3)),
      _message('m3', 'b', DateTime(2026, 11, 21, 0, 4), text: 'Tin của B'),
      _message('m4', 'a', DateTime(2026, 11, 21, 0, 5),
          type: 'SYSTEM', text: 'A đã thêm B vào nhóm'),
      _message('m5', 'a', DateTime(2026, 11, 21, 0, 6)),
      _message('m6', 'a', DateTime(2026, 11, 21, 0, 20)),
    ];

    test('chèn nhãn ngày khi sang ngày mới', () {
      final List<ChatTimelineItem> items =
          buildChatTimeline(messages, now: now, isGroup: true);
      expect(items.length, messages.length);
      expect(items[0].dayLabel, 'Hôm qua');
      expect(items[1].dayLabel, 'Hôm nay');
      expect(items[2].dayLabel, isNull);
      expect(items[3].dayLabel, isNull);
    });

    test('gom tin cùng người gửi trong 5 phút và chỉ hiện giờ ở tin cuối', () {
      final List<ChatTimelineItem> items =
          buildChatTimeline(messages, now: now, isGroup: true);
      final ChatTimelineItem m1 = items[1];
      final ChatTimelineItem m2 = items[2];
      final ChatTimelineItem m3 = items[3];

      expect(m1.isFirstInGroup, isTrue);
      expect(m1.isLastInGroup, isFalse);
      expect(m1.showTime, isFalse);
      expect(m1.showSender, isTrue);

      expect(m2.isFirstInGroup, isFalse);
      expect(m2.isLastInGroup, isTrue);
      expect(m2.showTime, isTrue);
      expect(m2.showSender, isFalse);

      expect(m3.isFirstInGroup, isTrue);
      expect(m3.isLastInGroup, isTrue);
      expect(m3.showSender, isTrue);
    });

    test('tin hệ thống tách chuỗi và không hiện tên/giờ', () {
      final List<ChatTimelineItem> items =
          buildChatTimeline(messages, now: now, isGroup: true);
      final ChatTimelineItem system = items[4];
      expect(system.message.isSystem, isTrue);
      expect(system.showSender, isFalse);
      expect(system.showTime, isFalse);
      // Tin sau tin hệ thống mở chuỗi mới dù cùng người gửi.
      expect(items[5].isFirstInGroup, isTrue);
    });

    test('quá 5 phút thì tách nhóm mới', () {
      final List<ChatTimelineItem> items =
          buildChatTimeline(messages, now: now, isGroup: true);
      expect(items[6].isFirstInGroup, isTrue);
      expect(items[6].isLastInGroup, isTrue);
      expect(items[6].showTime, isTrue);
    });

    test('chat 1-1 không hiện tên người gửi', () {
      final List<ChatTimelineItem> items =
          buildChatTimeline(messages, now: now);
      expect(items.every((ChatTimelineItem item) => !item.showSender), isTrue);
    });
  });
}
