import 'package:flutter_test/flutter_test.dart';
import 'package:konnexus/models/chat_model.dart';
import 'package:konnexus/models/post_model.dart';
import 'package:konnexus/services/block_service.dart';

void main() {
  group('ChatMessage P13', () {
    test('đọc edited_at, is_recalled và reply_to', () {
      final ChatMessage message = ChatMessage.fromApi(
        <String, dynamic>{
          'id': 'm1',
          'conversation_id': 'c1',
          'user_id': 'u1',
          'content': 'Nội dung mới',
          'created_at': '2026-11-21T10:00:00',
          'edited_at': '2026-11-21T10:05:00',
          'is_recalled': false,
          'reply_to': <String, dynamic>{
            'id': 'm0',
            'username': 'an',
            'snippet': 'Tin gốc',
          },
        },
        threadId: 'c1',
        myUserId: 'u1',
      );
      expect(message.isEdited, isTrue);
      expect(message.editedAt, DateTime(2026, 11, 21, 10, 5));
      expect(message.isRecalled, isFalse);
      expect(message.replyTo, isNotNull);
      expect(message.replyTo!.id, 'm0');
      expect(message.replyTo!.displayName, 'an');
      expect(message.replyTo!.snippet, 'Tin gốc');
    });

    test('thiếu cờ mới thì mặc định chưa sửa/chưa thu hồi', () {
      final ChatMessage message = ChatMessage.fromApi(
        <String, dynamic>{
          'id': 'm2',
          'conversation_id': 'c1',
          'user_id': 'u2',
          'content': 'Xin chào',
        },
        threadId: 'c1',
        myUserId: 'u1',
      );
      expect(message.isEdited, isFalse);
      expect(message.isRecalled, isFalse);
      expect(message.replyTo, isNull);
    });

    test('copyWith đánh dấu tin đã thu hồi', () {
      final ChatMessage recalled = ChatMessage(
        id: 'm3',
        threadId: 'c1',
        text: 'Nội dung cũ',
        sentAt: DateTime(2026, 11, 21),
        isMine: true,
      ).copyWith(text: '', isRecalled: true);
      expect(recalled.isRecalled, isTrue);
      expect(recalled.text, isEmpty);
    });
  });

  group('ChatThread P13', () {
    test('đọc muted và pinned từ ConversationSummaryDTO', () {
      final ChatThread thread = ChatThread.fromApi(<String, dynamic>{
        'id': 'c1',
        'conversation_type': 'DIRECT',
        'other_user_id': 'u2',
        'title': 'Bình',
        'last_message': 'Chào',
        'last_message_at': '2026-11-21T09:00:00',
        'muted': true,
        'pinned': true,
      });
      expect(thread.muted, isTrue);
      expect(thread.pinned, isTrue);
    });

    test('copyWith đổi muted/pinned độc lập', () {
      final ChatThread thread = ChatThread.fromApi(<String, dynamic>{
        'id': 'c1',
        'conversation_type': 'DIRECT',
        'other_user_id': 'u2',
        'title': 'Bình',
      });
      final ChatThread muted = thread.copyWith(muted: true);
      expect(muted.muted, isTrue);
      expect(muted.pinned, isFalse);
      expect(muted.copyWith(pinned: true).pinned, isTrue);
    });
  });

  group('PostModel P13', () {
    test('đọc bookmarked từ PostResponseDTO', () {
      final PostModel post = PostModel.fromJson(<String, dynamic>{
        'id': 'p1',
        'author': <String, dynamic>{'id': 'u1', 'username': 'an'},
        'content': 'Bài viết',
        'privacy': 'PUBLIC',
        'like_count': 2,
        'comment_count': 1,
        'bookmarked': true,
      });
      expect(post.bookmarked, isTrue);
      expect(post.copyWith(bookmarked: false).bookmarked, isFalse);
      expect(
        post.withReaction(liked: true, likeCount: 3).bookmarked,
        isTrue,
      );
    });
  });

  group('BlockedUser P13', () {
    test('đọc BlockedUserDTO', () {
      final BlockedUser user = BlockedUser.fromJson(<String, dynamic>{
        'id': 'u9',
        'username': 'spam',
        'avatar_url': 'https://cdn.test/a.png',
        'created_at': '2026-11-21T08:00:00',
      });
      expect(user.id, 'u9');
      expect(user.displayName, 'spam');
      expect(user.avatarUrl, 'https://cdn.test/a.png');
      expect(user.createdAt, DateTime(2026, 11, 21, 8));
    });
  });
}
