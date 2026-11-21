import 'package:flutter_test/flutter_test.dart';
import 'package:konnexus/models/admin_model.dart';
import 'package:konnexus/models/notification_model.dart';

void main() {
  group('AdminPost.fromJson', () {
    test('đọc DTO kiểm duyệt snake_case của backend', () {
      final AdminPost post = AdminPost.fromJson(<String, dynamic>{
        'id': 'p1',
        'content_excerpt': 'Nội dung bài viết bị báo cáo',
        'author_id': 'u1',
        'author_username': 'minhanh',
        'created_at': '2026-11-21T09:30:00',
        'reaction_count': 4,
        'comment_count': 2,
        'is_deleted': true,
      });

      expect(post.id, 'p1');
      expect(post.displayContent, 'Nội dung bài viết bị báo cáo');
      expect(post.authorName, 'minhanh');
      expect(post.createdAt, DateTime(2026, 11, 21, 9, 30));
      expect(post.reactionCount, 4);
      expect(post.commentCount, 2);
      expect(post.isDeleted, isTrue);
    });

    test('payload thiếu trường dùng giá trị an toàn', () {
      final AdminPost post = AdminPost.fromJson(<String, dynamic>{
        'id': 'p2',
        'content_excerpt': '',
      });

      expect(post.authorName, 'Người dùng');
      expect(post.displayContent, '(Bài viết không có nội dung chữ)');
      expect(post.isDeleted, isFalse);
      expect(post.createdAt, isNull);
    });
  });

  group('AdminReport.fromJson', () {
    test('đọc báo cáo PENDING kèm người báo cáo và đối tượng', () {
      final AdminReport report = AdminReport.fromJson(<String, dynamic>{
        'id': 'r1',
        'reporter_id': 'u2',
        'reporter_username': 'quocbao',
        'target_type': 'POST',
        'target_id': 'p1',
        'target_excerpt': 'Nội dung vi phạm',
        'target_owner': 'minhanh',
        'reason': 'Spam hoặc quảng cáo',
        'status': 'PENDING',
        'handled_by': null,
        'handled_by_username': null,
        'handled_at': null,
        'created_at': '2026-11-21T10:00:00',
      });

      expect(report.reporterName, 'quocbao');
      expect(report.targetType, AdminReportTarget.post);
      expect(report.status, AdminReportStatus.pending);
      expect(report.status.isPending, isTrue);
      expect(report.targetOwnerName, 'minhanh');
      expect(report.displayTarget, 'Nội dung vi phạm');
      expect(report.displayReason, 'Spam hoặc quảng cáo');
      expect(report.canRemoveTarget, isTrue);
      expect(report.createdAt, DateTime(2026, 11, 21, 10));
    });

    test('báo cáo USER không cho gỡ nội dung và đọc trạng thái đã xử lý', () {
      final AdminReport report = AdminReport.fromJson(<String, dynamic>{
        'id': 'r2',
        'target_type': 'USER',
        'target_id': 'u3',
        'status': 'RESOLVED',
        'handled_by_username': 'admin01',
        'handled_at': '2026-11-21T11:00:00',
      });

      expect(report.targetType, AdminReportTarget.user);
      expect(report.status, AdminReportStatus.resolved);
      expect(report.canRemoveTarget, isFalse);
      expect(report.targetOwnerName, 'Không xác định');
      expect(report.displayReason, 'Không có lý do');
      expect(report.handledAt, DateTime(2026, 11, 21, 11));
    });

    test('trạng thái lạ trả unknown thay vì ném lỗi', () {
      final AdminReport report = AdminReport.fromJson(<String, dynamic>{
        'id': 'r3',
        'status': 'SOMETHING_ELSE',
        'target_type': 'GROUP',
      });

      expect(report.status, AdminReportStatus.unknown);
      expect(report.targetType, AdminReportTarget.unknown);
      expect(report.status.isPending, isFalse);
    });
  });

  group('NotificationItem SYSTEM', () {
    test('đọc message và dùng làm nội dung thông báo hệ thống', () {
      final NotificationItem item = NotificationItem.fromApi(<String, dynamic>{
        'id': 'n1',
        'type': 'SYSTEM',
        'message': 'Bài viết của bạn đã bị gỡ do vi phạm quy định.',
        'post_id': null,
        'is_read': false,
        'created_at': '2026-11-21T12:00:00',
      });

      expect(item.kind, NotificationKind.system);
      expect(item.title, 'Thông báo hệ thống');
      expect(item.message, 'Bài viết của bạn đã bị gỡ do vi phạm quy định.');
      expect(item.body, 'Bài viết của bạn đã bị gỡ do vi phạm quy định.');
      expect(item.hasPostTarget, isFalse);
      expect(item.isRead, isFalse);
    });

    test('SYSTEM không có message dùng câu mặc định', () {
      final NotificationItem item = NotificationItem.fromApi(<String, dynamic>{
        'id': 'n2',
        'type': 'SYSTEM',
        'message': '   ',
        'post_id': 'p1',
        'is_read': true,
      });

      expect(item.body, 'Bạn có một thông báo mới.');
      expect(item.hasPostTarget, isTrue);
      expect(item.copyWith(isRead: false).message, '   ');
    });
  });
}
