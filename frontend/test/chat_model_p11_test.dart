import 'package:flutter_test/flutter_test.dart';
import 'package:konnexus/models/chat_model.dart';

void main() {
  group('ChatMessage P11', () {
    test('đọc message_type SYSTEM và trạng thái gửi mặc định', () {
      final ChatMessage system = ChatMessage.fromApi(
        <String, dynamic>{
          'id': 'm1',
          'conversation_id': 'c1',
          'user_id': 'u1',
          'content': 'An đã thêm Bình vào nhóm',
          'message_type': 'SYSTEM',
          'created_at': '2026-11-19T10:00:00',
        },
        threadId: 'c1',
        myUserId: 'u1',
      );
      expect(system.isSystem, isTrue);
      expect(system.status, ChatMessageStatus.sent);
      expect(system.isMine, isTrue);
    });

    test('thiếu message_type được coi là TEXT', () {
      final ChatMessage text = ChatMessage.fromApi(
        <String, dynamic>{
          'id': 'm2',
          'conversation_id': 'c1',
          'user_id': 'u2',
          'content': 'Xin chào',
        },
        threadId: 'c1',
        myUserId: 'u1',
      );
      expect(text.messageType, 'TEXT');
      expect(text.isSystem, isFalse);
      expect(text.isMine, isFalse);
    });

    test('copyWith giữ nội dung khi chuyển sang trạng thái gửi lỗi', () {
      final ChatMessage failed = ChatMessage(
        id: 'pending-1',
        threadId: 'c1',
        text: 'Giữ nội dung',
        sentAt: DateTime(2026, 11, 21),
        isMine: true,
        status: ChatMessageStatus.sending,
      ).copyWith(status: ChatMessageStatus.failed);
      expect(failed.isFailed, isTrue);
      expect(failed.text, 'Giữ nội dung');
    });
  });

  group('ChatThread P11', () {
    test('đọc last_message_type SYSTEM', () {
      final ChatThread thread = ChatThread.fromApi(<String, dynamic>{
        'id': 'c1',
        'conversation_type': 'GROUP',
        'title': 'Nhóm A',
        'last_message': 'An đã rời nhóm',
        'last_message_type': 'SYSTEM',
        'last_message_at': '2026-11-21T09:00:00',
        'member_count': 3,
      });
      expect(thread.lastMessageIsSystem, isTrue);
    });

    test('thiếu conversation_type nhưng không có other_user_id -> nhóm', () {
      final ChatThread thread = ChatThread.fromApi(<String, dynamic>{
        'id': 'c2',
        'title': 'Nhóm cũ',
        'member_count': 4,
      });
      expect(thread.isGroup, isTrue);
    });

    test('chat 1-1 vẫn nhận diện đúng khi thiếu conversation_type', () {
      final ChatThread thread = ChatThread.fromApi(<String, dynamic>{
        'id': 'c3',
        'title': 'minhanh',
        'other_user_id': 'u2',
        'member_count': 2,
      });
      expect(thread.isGroup, isFalse);
      expect(thread.participantId, 'u2');
    });
  });

  group('GroupMember P11', () {
    test('đọc is_online và vai trò', () {
      final GroupMember member = GroupMember.fromApi(<String, dynamic>{
        'user_id': 'u1',
        'username': 'minhanh',
        'group_role': 'ADMIN',
        'avatar_url': 'https://example.com/a.png',
        'is_online': true,
      });
      expect(member.isOnline, isTrue);
      expect(member.isAdmin, isTrue);
      expect(member.roleLabel, 'Quản trị viên');
    });
  });
}
