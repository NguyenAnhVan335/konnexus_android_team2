import 'package:flutter_test/flutter_test.dart';
import 'package:konnexus/models/chat_model.dart';
import 'package:konnexus/models/interaction_model.dart';
import 'package:konnexus/models/notification_model.dart';
import 'package:konnexus/models/page_data.dart';
import 'package:konnexus/models/post_model.dart';
import 'package:konnexus/models/user_model.dart';
import 'package:konnexus/utils/formatters.dart';
import 'package:konnexus/utils/json_utils.dart';
import 'package:konnexus/utils/validators.dart';

void main() {
  group('PostModel.fromJson', () {
    test('đọc đúng payload snake_case của PostResponse', () {
      final PostModel post = PostModel.fromJson(<String, dynamic>{
        'id': 'post-1',
        'author': <String, dynamic>{
          'id': 'user-1',
          'username': 'minhanh',
          'avatar_url': null,
        },
        'content': 'Xin chào Konexus',
        'privacy': 'FRIENDS_ONLY',
        'like_count': 3,
        'comment_count': 2,
        'media_list': <dynamic>[
          <String, dynamic>{
            'id': 'media-1',
            'media_url': 'https://example.com/a.jpg',
            'media_type': 'IMAGE',
            'display_order': 0,
          },
        ],
        'created_at': '2026-10-19T09:30:00',
        'updated_at': '2026-10-19T09:35:00',
        'is_edited': true,
        'is_liked': true,
        'reactions': <String, dynamic>{
          'total': 3,
          'by_type': <String, dynamic>{'LIKE': 3},
          'my_reaction': 'LIKE',
        },
        'comments': <dynamic>[
          <String, dynamic>{
            'id': 'comment-1',
            'post_id': 'post-1',
            'parent_comment_id': null,
            'content': 'Hay quá',
            'image': null,
            'created_at': '2026-10-19T09:40:00',
          },
        ],
      });

      expect(post.id, 'post-1');
      expect(post.author.username, 'minhanh');
      expect(post.privacy, PostPrivacy.friends);
      expect(post.likeCount, 3);
      expect(post.media.single.kind, MediaKind.image);
      expect(post.liked, isTrue);
      expect(post.edited, isTrue);
      expect(post.reactions?.myReaction, 'LIKE');
      expect(post.comments?.single.content, 'Hay quá');
    });

    test('giá trị thiếu/không hợp lệ không làm sập parser', () {
      final PostModel post = PostModel.fromJson(<String, dynamic>{
        'id': 'post-2',
        'author': <String, dynamic>{},
        'privacy': null,
        'media_list': null,
      });

      expect(post.privacy, PostPrivacy.public);
      expect(post.content, isNull);
      expect(post.media, isEmpty);
      expect(post.author.displayName, 'Người dùng');
      expect(post.liked, isFalse);
    });
  });

  group('PageData.fromJson', () {
    test('đọc envelope phân trang', () {
      final PageData<PostModel> page = PageData<PostModel>.fromJson(
        <String, dynamic>{
          'items': <dynamic>[
            <String, dynamic>{
              'id': 'p1',
              'author': <String, dynamic>{'id': 'u1'}
            },
          ],
          'page': 0,
          'size': 10,
          'total_elements': 11,
          'total_pages': 2,
        },
        PostModel.fromJson,
      );

      expect(page.content.length, 1);
      expect(page.totalElements, 11);
      expect(page.hasMore, isTrue);
    });
  });

  group('Validators', () {
    test('kiểm tra đăng ký', () {
      expect(Validators.username('ab'), isNotNull);
      expect(Validators.username('konexus'), isNull);
      expect(Validators.email('sai-email'), isNotNull);
      expect(Validators.email('a@b.com'), isNull);
      expect(Validators.password('123'), isNotNull);
      expect(Validators.confirmPassword('123456', '123456'), isNull);
      expect(Validators.confirmPassword('123456', '654321'), isNotNull);
    });

    test('bài viết cần nội dung hoặc media', () {
      expect(Validators.postContent('   ', hasMedia: false), isNotNull);
      expect(Validators.postContent('   ', hasMedia: true), isNull);
      expect(Validators.postContent('Nội dung', hasMedia: false), isNull);
    });

    test('media URL chỉ nhận http/https', () {
      expect(Validators.mediaUrl('ftp://example.com/a.png'), isNotNull);
      expect(Validators.mediaUrl('khong-phai-url'), isNotNull);
      expect(Validators.mediaUrl('https://example.com/a.png'), isNull);
    });
  });

  group('utils', () {
    test('asMap/asList xử lý dữ liệu null', () {
      expect(asMap(null), isEmpty);
      expect(asList(null), isEmpty);
      expect(asString(42), '42');
      expect(asInt('7'), 7);
      expect(asBool('true'), isTrue);
    });

    test('initialsOf và formatCount', () {
      expect(initialsOf('Nguyễn Minh Anh'), 'NA');
      expect(initialsOf('Konexus'), 'K');
      expect(formatCount(1500), '1,5K');
      expect(formatCount(1200000), '1,2M');
    });
  });

  group('NotificationItem.fromApi', () {
    test('đọc is_read và _read (Lombok/Jackson) đúng', () {
      final NotificationItem direct =
          NotificationItem.fromApi(<String, dynamic>{
        'id': 'n1',
        'type': 'LIKE_POST',
        'created_at': '2026-11-10T09:00:00',
        'is_read': true,
      });
      expect(direct.isRead, isTrue);

      final NotificationItem legacy =
          NotificationItem.fromApi(<String, dynamic>{
        'id': 'n2',
        'type': 'COMMENT_POST',
        'created_at': '2026-11-10T09:00:00',
        '_read': true,
      });
      expect(legacy.isRead, isTrue);
    });
  });

  group('UserModel.fromJson', () {
    test('đọc is_online và _online đúng', () {
      final UserModel direct = UserModel.fromJson(<String, dynamic>{
        'id': 'u1',
        'username': 'a',
        'is_online': true,
      });
      expect(direct.isOnline, isTrue);

      final UserModel legacy = UserModel.fromJson(<String, dynamic>{
        'id': 'u2',
        'username': 'b',
        '_online': true,
      });
      expect(legacy.isOnline, isTrue);
    });
  });

  group('ChatThread.fromApi', () {
    test('đọc đủ unread/online/tin cuối của chat 1-1', () {
      final ChatThread thread = ChatThread.fromApi(<String, dynamic>{
        'id': 'conv-1',
        'conversation_type': 'DIRECT',
        'title': 'minhanh',
        'avatar_url': 'https://example.com/a.png',
        'other_user_id': 'user-2',
        'other_user_online': true,
        'other_user_last_seen': '2026-11-20T09:00:00',
        'last_message': 'Chào bạn',
        'last_message_at': '2026-11-20T09:30:00',
        'last_message_sender_id': 'user-2',
        'unread_count': 3,
        'member_count': 2,
      });

      expect(thread.id, 'conv-1');
      expect(thread.participantId, 'user-2');
      expect(thread.participantName, 'minhanh');
      expect(thread.lastMessage, 'Chào bạn');
      expect(thread.lastMessageAt, DateTime(2026, 11, 20, 9, 30));
      expect(thread.unreadCount, 3);
      expect(thread.hasUnread, isTrue);
      expect(thread.isOnline, isTrue);
      expect(thread.isGroup, isFalse);
      expect(thread.lastSenderId, 'user-2');
      expect(thread.lastSeen, DateTime(2026, 11, 20, 9));
      expect(thread.memberCount, 2);
    });

    test('nhận diện nhóm và chịu được field thiếu', () {
      final ChatThread thread = ChatThread.fromApi(<String, dynamic>{
        'id': 'conv-2',
        'conversation_type': 'GROUP',
        'member_count': 5,
      });

      expect(thread.isGroup, isTrue);
      expect(thread.participantId, isEmpty);
      expect(thread.participantName, 'Nhóm trò chuyện');
      expect(thread.unreadCount, 0);
      expect(thread.hasUnread, isFalse);
      expect(thread.memberCount, 5);
    });

    test('copyWith đổi số chưa đọc/tin cuối mà giữ nguyên thông tin khác', () {
      final ChatThread thread = ChatThread.fromApi(<String, dynamic>{
        'id': 'conv-3',
        'conversation_type': 'DIRECT',
        'title': 'quocbao',
        'other_user_id': 'user-3',
        'last_message': 'Cũ',
        'last_message_at': '2026-11-20T09:00:00',
        'unread_count': 2,
      });
      final ChatThread updated = thread.copyWith(
        unreadCount: 0,
        lastMessage: 'Mới',
        lastMessageAt: DateTime(2026, 11, 20, 10),
      );

      expect(updated.unreadCount, 0);
      expect(updated.hasUnread, isFalse);
      expect(updated.lastMessage, 'Mới');
      expect(updated.participantId, 'user-3');
      expect(updated.participantName, 'quocbao');
    });
  });

  group('ChatMessage.fromApi', () {
    test('đọc tên/ảnh người gửi và đánh dấu tin của mình', () {
      final ChatMessage mine = ChatMessage.fromApi(
        <String, dynamic>{
          'id': 'msg-1',
          'conversation_id': 'conv-1',
          'user_id': 'me',
          'username': 'Minh Anh',
          'avatar_url': 'https://example.com/a.png',
          'content': 'Xin chào',
          'attachment_url': null,
          'created_at': '2026-11-20T09:30:00',
        },
        threadId: 'conv-1',
        myUserId: 'me',
      );

      expect(mine.isMine, isTrue);
      expect(mine.senderId, 'me');
      expect(mine.senderName, 'Minh Anh');
      expect(mine.senderAvatarUrl, 'https://example.com/a.png');
      expect(mine.threadId, 'conv-1');
      expect(mine.text, 'Xin chào');
      expect(mine.attachmentUrl, isNull);
      expect(mine.sentAt, DateTime(2026, 11, 20, 9, 30));
    });

    test('tin của người khác + fallback id khi thiếu id', () {
      final ChatMessage other = ChatMessage.fromApi(
        <String, dynamic>{
          'conversation_id': 'conv-1',
          'user_id': 'user-2',
          'content': '',
          'attachment_url': 'https://example.com/b.jpg',
        },
        threadId: 'conv-1',
        myUserId: 'me',
        fallbackId: 'ws-1',
      );

      expect(other.isMine, isFalse);
      expect(other.id, 'ws-1');
      expect(other.senderName, isNull);
      expect(other.attachmentUrl, 'https://example.com/b.jpg');
    });
  });

  group('GroupMember.fromApi', () {
    test('đọc user_id/group_role/avatar_url và nhãn vai trò', () {
      final GroupMember admin = GroupMember.fromApi(<String, dynamic>{
        'user_id': 'user-1',
        'username': 'minhanh',
        'group_role': 'ADMIN',
        'avatar_url': 'https://example.com/a.png',
      });
      expect(admin.userId, 'user-1');
      expect(admin.username, 'minhanh');
      expect(admin.isAdmin, isTrue);
      expect(admin.roleLabel, 'Quản trị viên');
      expect(admin.avatarUrl, 'https://example.com/a.png');

      final GroupMember moderator = GroupMember.fromApi(<String, dynamic>{
        'user_id': 'user-2',
        'username': 'quocbao',
        'group_role': 'MODERATOR',
      });
      expect(moderator.isAdmin, isFalse);
      expect(moderator.roleLabel, 'Điều hành viên');
    });

    test('thiếu group_role mặc định là MEMBER', () {
      final GroupMember member = GroupMember.fromApi(<String, dynamic>{
        'userId': 'user-3',
        'username': 'thuan',
      });
      expect(member.userId, 'user-3');
      expect(member.role, 'MEMBER');
      expect(member.roleLabel, 'Thành viên');
    });
  });

  group('buildCommentTree', () {
    test('gắn trả lời vào đúng bình luận gốc theo parentId', () {
      final List<CommentModel> comments = <CommentModel>[
        CommentModel(
          id: 'root',
          postId: 'p1',
          content: 'Gốc',
          createdAt: DateTime(2026, 11, 10, 9),
        ),
        CommentModel(
          id: 'reply-1',
          postId: 'p1',
          content: 'Trả lời 1',
          parentId: 'root',
          createdAt: DateTime(2026, 11, 10, 9, 5),
        ),
        CommentModel(
          id: 'reply-2',
          postId: 'p1',
          content: 'Trả lời 2',
          parentId: 'reply-1',
          createdAt: DateTime(2026, 11, 10, 9, 10),
        ),
        CommentModel(
          id: 'orphan',
          postId: 'p1',
          content: 'Mồ côi',
          parentId: 'missing',
          createdAt: DateTime(2026, 11, 10, 9, 15),
        ),
      ];

      final List<CommentNode> tree = buildCommentTree(comments);

      // root + orphan (parent không nằm trong danh sách đã tải).
      expect(tree.length, 2);
      final CommentNode root =
          tree.firstWhere((CommentNode node) => node.comment.id == 'root');
      expect(root.replies.single.comment.id, 'reply-1');
      expect(root.replies.single.replies.single.comment.id, 'reply-2');
    });
  });
}
