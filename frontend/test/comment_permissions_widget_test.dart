import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:konnexus/features/post/widgets/comment_tile.dart';
import 'package:konnexus/models/interaction_model.dart';
import 'package:konnexus/models/post_model.dart';

/// Test menu tuỳ chọn của một bình luận. Trang chi tiết bài viết chỉ truyền
/// `onEdit` cho tác giả bình luận và `onDelete` cho tác giả/chủ bài/admin, nên
/// các mục không có quyền phải biến mất khỏi menu.
Widget _harness(Widget child) {
  return MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

CommentModel _comment() {
  return const CommentModel(
    id: 'c1',
    postId: 'p1',
    content: 'Nội dung bình luận',
    author: PostAuthor(id: 'u1', username: 'minhanh'),
  );
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Tuỳ chọn'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('người không có quyền chỉ thấy mục Báo cáo bình luận',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _harness(
        CommentTile(
          comment: _comment(),
          onReact: () {},
          onReply: () {},
          onReport: () {},
        ),
      ),
    );

    await _openMenu(tester);

    expect(find.text('Báo cáo bình luận'), findsOneWidget);
    expect(find.text('Chỉnh sửa bình luận'), findsNothing);
    expect(find.text('Xoá bình luận'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tác giả bình luận thấy đủ sửa, xoá và báo cáo',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _harness(
        CommentTile(
          comment: _comment(),
          isOwn: true,
          onEdit: () {},
          onDelete: () {},
          onReport: () {},
        ),
      ),
    );

    await _openMenu(tester);

    expect(find.text('Chỉnh sửa bình luận'), findsOneWidget);
    expect(find.text('Xoá bình luận'), findsOneWidget);
    expect(find.text('Báo cáo bình luận'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chủ bài viết/admin chỉ thấy xoá và báo cáo (không sửa)',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _harness(
        CommentTile(
          comment: _comment(),
          onDelete: () {},
          onReport: () {},
        ),
      ),
    );

    await _openMenu(tester);

    expect(find.text('Xoá bình luận'), findsOneWidget);
    expect(find.text('Báo cáo bình luận'), findsOneWidget);
    expect(find.text('Chỉnh sửa bình luận'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
