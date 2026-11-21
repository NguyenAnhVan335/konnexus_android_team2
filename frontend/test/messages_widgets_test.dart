import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:konnexus/core/di/app_scope.dart';
import 'package:konnexus/core/di/app_services.dart';
import 'package:konnexus/features/messages/widgets/chat_thread_tile.dart';
import 'package:konnexus/features/messages/widgets/message_bubble.dart';
import 'package:konnexus/models/chat_model.dart';
import 'package:konnexus/theme/app_colors.dart';
import 'package:konnexus/theme/app_theme.dart';

/// Bộ service giả: mọi request trả mảng rỗng để không chạm mạng thật.
Future<AppServices> _testServices() {
  final MockClient client = MockClient((http.Request request) async {
    return http.Response('[]', 200,
        headers: <String, String>{'content-type': 'application/json'});
  });
  return AppServices.bootstrapForTest(client);
}

Widget _harness(AppServices services, Widget child) {
  return MaterialApp(
    theme: AppTheme.light(AppColors.primary),
    home: AppScope(
      services: services,
      child: Scaffold(body: child),
    ),
  );
}

ChatThread _thread({
  int unread = 0,
  bool online = false,
  String lastMessage = 'Xin chào',
}) {
  return ChatThread(
    id: 'thread-1',
    participantId: 'u2',
    participantName: 'Nguyễn Văn B',
    lastMessage: lastMessage,
    lastMessageAt: DateTime(2026, 11, 21, 9, 30),
    unreadCount: unread,
    isOnline: online,
  );
}

ChatMessage _message({
  String text = 'Nội dung tin nhắn',
  bool isMine = false,
  String? attachmentUrl,
  String messageType = 'TEXT',
  ChatMessageStatus status = ChatMessageStatus.sent,
}) {
  return ChatMessage(
    id: 'm1',
    threadId: 'thread-1',
    text: text,
    sentAt: DateTime(2026, 11, 21, 9, 30),
    isMine: isMine,
    senderName: 'Nguyễn Văn B',
    attachmentUrl: attachmentUrl,
    messageType: messageType,
    status: status,
  );
}

/// Có chấm xanh online trong cây widget hay không.
bool _hasOnlineDot(WidgetTester tester) {
  return tester.widgetList<Container>(find.byType(Container)).any(
    (Container container) {
      final Decoration? decoration = container.decoration;
      return decoration is BoxDecoration &&
          decoration.color == AppColors.success &&
          decoration.shape == BoxShape.circle;
    },
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('ChatThreadTile hiện badge chưa đọc và giới hạn 99+',
      (WidgetTester tester) async {
    final AppServices services = await _testServices();
    await tester.pumpWidget(_harness(
      services,
      ChatThreadTile(thread: _thread(unread: 3), onTap: () {}),
    ));
    await tester.pump();

    expect(find.text('Nguyễn Văn B'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.pumpWidget(_harness(
      services,
      ChatThreadTile(thread: _thread(unread: 120), onTap: () {}),
    ));
    await tester.pump();

    expect(find.text('99+'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ChatThreadTile hiện chấm online chỉ khi người kia đang online',
      (WidgetTester tester) async {
    final AppServices services = await _testServices();
    await tester.pumpWidget(_harness(
      services,
      ChatThreadTile(thread: _thread(online: true), onTap: () {}),
    ));
    await tester.pump();
    expect(_hasOnlineDot(tester), isTrue);

    await tester.pumpWidget(_harness(
      services,
      ChatThreadTile(thread: _thread(online: false), onTap: () {}),
    ));
    await tester.pump();
    expect(_hasOnlineDot(tester), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ChatThreadTile với hội thoại rỗng hiện "Chưa có tin nhắn"',
      (WidgetTester tester) async {
    final AppServices services = await _testServices();
    await tester.pumpWidget(_harness(
      services,
      ChatThreadTile(thread: _thread(lastMessage: '   '), onTap: () {}),
    ));
    await tester.pump();

    expect(find.text('Chưa có tin nhắn'), findsOneWidget);
    expect(find.text('3'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MessageBubble hiện giờ gửi cho tin của mình và "Đã xem"',
      (WidgetTester tester) async {
    final AppServices services = await _testServices();
    await tester.pumpWidget(_harness(
      services,
      MessageBubble(
        message: _message(text: 'Tin của tôi', isMine: true),
        showSeen: true,
      ),
    ));
    await tester.pump();

    expect(find.text('Tin của tôi'), findsOneWidget);
    expect(find.text('09:30'), findsOneWidget);
    expect(find.text('Đã xem'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MessageBubble hiện nội dung tin của người khác',
      (WidgetTester tester) async {
    final AppServices services = await _testServices();
    await tester.pumpWidget(_harness(
      services,
      MessageBubble(message: _message(text: 'Tin của người khác')),
    ));
    await tester.pump();

    expect(find.text('Tin của người khác'), findsOneWidget);
    expect(find.text('Đã xem'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('MessageBubble dựng ảnh đính kèm kèm chú thích',
      (WidgetTester tester) async {
    final AppServices services = await _testServices();
    await tester.pumpWidget(_harness(
      services,
      MessageBubble(
        message: _message(
          text: 'Ảnh kỷ niệm',
          attachmentUrl: 'https://example.com/anh.png',
        ),
      ),
    ));
    await tester.pump();

    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(find.text('Ảnh kỷ niệm'), findsOneWidget);
  });

  testWidgets('MessageBubble tin hệ thống chỉ hiện một dòng chữ in nghiêng',
      (WidgetTester tester) async {
    final AppServices services = await _testServices();
    await tester.pumpWidget(_harness(
      services,
      MessageBubble(
        message: _message(text: 'Nhóm đã được tạo', messageType: 'SYSTEM'),
      ),
    ));
    await tester.pump();

    final Text text = tester.widget<Text>(find.text('Nhóm đã được tạo'));
    expect(text.style?.fontStyle, FontStyle.italic);
    expect(tester.takeException(), isNull);
  });
}
