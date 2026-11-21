import 'package:flutter_test/flutter_test.dart';
import 'package:konnexus/models/admin_model.dart';

void main() {
  group('AdminStats.fromJson', () {
    test('đọc summary, series, top hashtag/user và bot', () {
      final AdminStats stats = AdminStats.fromJson(<String, dynamic>{
        'summary': <String, dynamic>{
          'totalUsers': 42,
          'onlineUsers': 7,
          'newUsersToday': 3,
          'totalPosts': 15,
          'postsToday': 2,
          'totalMessages': 90,
          'messagesToday': 9,
          'totalRooms': 5,
          'totalComments': 11,
          'totalReactions': 33,
        },
        'series': <String, dynamic>{
          'newUsers': <dynamic>[
            <String, dynamic>{'date': '20/11', 'count': 2},
            <String, dynamic>{'date': '21/11', 'count': 1},
          ],
          'posts': <dynamic>[
            <String, dynamic>{'date': '20/11', 'count': 4},
          ],
          'messages': <dynamic>[
            <String, dynamic>{'date': '21/11', 'count': 6},
          ],
        },
        'topHashtags': <dynamic>[
          <String, dynamic>{'name': 'flutter', 'count': 8},
        ],
        'topUsers': <dynamic>[
          <String, dynamic>{
            'id': 'u1',
            'username': 'minhanh',
            'posts': 3,
            'messages': 7,
          },
        ],
        'bot': <String, dynamic>{
          'enabled': true,
          'repliesTotal': 12,
          'estimatedTokens': 345,
        },
      });

      expect(stats.summary.totalUsers, 42);
      expect(stats.summary.onlineUsers, 7);
      expect(stats.summary.newUsersToday, 3);
      expect(stats.summary.totalPosts, 15);
      expect(stats.summary.totalMessages, 90);
      expect(stats.summary.totalRooms, 5);
      expect(stats.summary.totalComments, 11);
      expect(stats.summary.totalReactions, 33);
      expect(stats.series.newUsers.length, 2);
      expect(stats.series.newUsers.last.date, '21/11');
      expect(stats.series.posts.single.count, 4);
      expect(stats.series.messages.single.count, 6);
      expect(stats.topHashtags.single.name, 'flutter');
      expect(stats.topHashtags.single.count, 8);
      expect(stats.topUsers.single.displayName, 'minhanh');
      expect(stats.topUsers.single.total, 10);
      expect(stats.bot.enabled, isTrue);
      expect(stats.bot.repliesTotal, 12);
      expect(stats.bot.estimatedTokens, 345);
    });

    test('payload thiếu/sai kiểu không làm sập parser', () {
      final AdminStats stats = AdminStats.fromJson(<String, dynamic>{
        'summary': null,
        'series': null,
        'topHashtags': null,
        'topUsers': 'không phải danh sách',
        'bot': null,
      });

      expect(stats.summary.totalUsers, 0);
      expect(stats.series.newUsers, isEmpty);
      expect(stats.series.posts, isEmpty);
      expect(stats.topHashtags, isEmpty);
      expect(stats.topUsers, isEmpty);
      expect(stats.bot.enabled, isFalse);
      expect(stats.bot.estimatedTokens, 0);
    });

    test('copyWithBot chỉ thay trạng thái bot', () {
      const AdminStats stats = AdminStats(
        summary: AdminSummary(totalUsers: 5),
        bot: AdminBotInfo(repliesTotal: 2, estimatedTokens: 40),
      );

      final AdminStats updated = stats.copyWithBot(
        const AdminBotInfo(enabled: true, repliesTotal: 2, estimatedTokens: 40),
      );

      expect(updated.bot.enabled, isTrue);
      expect(updated.bot.repliesTotal, 2);
      expect(updated.summary.totalUsers, 5);
    });
  });

  group('AdminUser.fromJson', () {
    test('đọc DTO P5 snake_case và cờ khóa/xác thực', () {
      final AdminUser user = AdminUser.fromJson(<String, dynamic>{
        'id': 'u1',
        'username': 'minhanh',
        'email': 'minhanh@example.com',
        'avatar_url': 'https://example.com/a.png',
        'role': 'ADMIN',
        'is_online': true,
        'is_active': false,
        'is_banned': true,
        'created_at': '2026-11-19T08:30:00',
        'last_seen': '2026-11-21T09:00:00',
      });

      expect(user.id, 'u1');
      expect(user.email, 'minhanh@example.com');
      expect(user.avatarUrl, 'https://example.com/a.png');
      expect(user.isAdmin, isTrue);
      expect(user.isOnline, isTrue);
      expect(user.isActive, isFalse);
      expect(user.isBanned, isTrue);
      expect(user.isUnverified, isFalse);
      expect(user.createdAt, DateTime(2026, 11, 19, 8, 30));
      expect(user.lastSeen, DateTime(2026, 11, 21, 9));
    });

    test('tài khoản chưa kích hoạt được đánh dấu chưa xác thực', () {
      final AdminUser user = AdminUser.fromJson(<String, dynamic>{
        'id': 'u2',
        'username': 'quocbao',
        'is_online': false,
        'is_active': false,
        'is_banned': false,
      });

      expect(user.isUnverified, isTrue);
      expect(user.isBanned, isFalse);
    });

    test('tài khoản đã ẩn danh không bị coi là chưa xác thực', () {
      final AdminUser user = AdminUser.fromJson(<String, dynamic>{
        'id': 'u4',
        'username': 'deleted_ab12cd34',
        'is_active': false,
        'is_banned': false,
      });

      expect(user.isDeleted, isTrue);
      expect(user.isUnverified, isFalse);
    });

    test('hỗ trợ camelCase cũ và mặc định role USER', () {
      final AdminUser user = AdminUser.fromJson(<String, dynamic>{
        'id': 'u3',
        'username': '',
        'avatarUrl': 'https://example.com/b.png',
        'online': true,
        'active': true,
        'banned': false,
      });

      expect(user.avatarUrl, 'https://example.com/b.png');
      expect(user.role, 'USER');
      expect(user.isOnline, isTrue);
      expect(user.isBanned, isFalse);
      expect(user.displayName, 'Người dùng');
    });
  });

  group('AdminRoom.fromJson', () {
    test('đọc số thành viên, số tin và lần nhắn cuối', () {
      final AdminRoom room = AdminRoom.fromJson(<String, dynamic>{
        'id': 'c1',
        'type': 'GROUP',
        'title': 'Nhóm Mobile 07',
        'avatar_url': 'https://example.com/g.png',
        'created_by': 'u1',
        'created_at': '2026-11-18T10:00:00',
        'member_count': 5,
        'message_count': 21,
        'last_message_at': '2026-11-21T09:45:00',
      });

      expect(room.isGroup, isTrue);
      expect(room.displayName, 'Nhóm Mobile 07');
      expect(room.memberCount, 5);
      expect(room.messageCount, 21);
      expect(room.createdBy, 'u1');
      expect(room.lastMessageAt, DateTime(2026, 11, 21, 9, 45));
    });

    test('phòng không có tên dùng nhãn mặc định', () {
      final AdminRoom room = AdminRoom.fromJson(<String, dynamic>{
        'id': 'c2',
        'conversation_type': 'DIRECT',
      });

      expect(room.isGroup, isFalse);
      expect(room.displayName, 'Phòng chat');
      expect(room.memberCount, 0);
      expect(room.lastMessageAt, isNull);
    });
  });

  group('AdminAuditLog.fromJson', () {
    test('đọc nhật ký và suy ra tên admin hiển thị', () {
      final AdminAuditLog log = AdminAuditLog.fromJson(<String, dynamic>{
        'id': 'a1',
        'admin_id': 'u1',
        'admin_username': 'minhanh',
        'action': 'BAN_USER',
        'target_type': 'USER',
        'target_id': 'u2',
        'detail': 'Khóa tài khoản quocbao',
        'created_at': '2026-11-21T10:15:00',
      });

      expect(log.action, 'BAN_USER');
      expect(log.adminName, 'minhanh');
      expect(log.targetType, 'USER');
      expect(log.targetId, 'u2');
      expect(log.detail, 'Khóa tài khoản quocbao');
      expect(log.createdAt, DateTime(2026, 11, 21, 10, 15));
    });

    test('thiếu username thì hiển thị nhãn mặc định', () {
      final AdminAuditLog log = AdminAuditLog.fromJson(<String, dynamic>{
        'id': 'a2',
        'action': 'DELETE_ROOM',
      });

      expect(log.adminName, 'Quản trị viên');
      expect(log.createdAt, isNull);
    });
  });
}
