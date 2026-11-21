import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:konnexus/core/api/api_client.dart';
import 'package:konnexus/core/storage/preferences_store.dart';
import 'package:konnexus/models/chat_model.dart';
import 'package:konnexus/services/chat_service.dart';
import 'package:konnexus/state/session_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const Map<String, String> jsonHeaders = <String, String>{
    'content-type': 'application/json; charset=utf-8',
  };

  // `http.Response` mặc định mã hoá Latin-1; đặt charset UTF-8 để giữ tiếng Việt.
  http.Response jsonResponse(String body) {
    return http.Response(body, 200, headers: jsonHeaders);
  }

  /// `ApiChatService` thật + `ApiClient` dùng http client giả.
  Future<ApiChatService> buildService(MockClient client) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final PreferencesStore store = await PreferencesStore.create();
    final SessionController session = SessionController(store: store);
    final ApiClient api = ApiClient(
      headersProvider: () => session.authHeaders,
      httpClient: client,
      baseUrl: 'https://api.test',
    );
    return ApiChatService(api, session);
  }

  group('ApiChatService.fetchThreads', () {
    test('đọc unread_count, other_user_online và title', () async {
      late Uri captured;
      final ApiChatService service = await buildService(
        MockClient((http.Request request) async {
          captured = request.url;
          return jsonResponse(jsonEncode(<dynamic>[
            <String, dynamic>{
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
              'unread_count': 4,
              'member_count': 2,
            },
            <String, dynamic>{
              'id': 'conv-2',
              'conversation_type': 'GROUP',
              'title': 'Nhóm Mobile 07',
              'last_message': 'Đã cập nhật giao diện',
              'last_message_at': '2026-11-20T08:00:00',
              'unread_count': 0,
              'member_count': 5,
            },
          ]));
        }),
      );

      final List<ChatThread> threads = await service.fetchThreads();

      expect(captured.path, '/api/conversations');
      expect(threads.length, 2);

      final ChatThread direct = threads.first;
      expect(direct.id, 'conv-1');
      expect(direct.participantName, 'minhanh');
      expect(direct.participantId, 'user-2');
      expect(direct.unreadCount, 4);
      expect(direct.isOnline, isTrue);
      expect(direct.isGroup, isFalse);
      expect(direct.lastMessage, 'Chào bạn');
      expect(direct.lastMessageAt, DateTime(2026, 11, 20, 9, 30));

      final ChatThread group = threads.last;
      expect(group.isGroup, isTrue);
      expect(group.memberCount, 5);
      expect(group.unreadCount, 0);
      expect(group.isOnline, isFalse);
    });

    test('bóc được envelope {data: [...]}', () async {
      final ApiChatService service = await buildService(
        MockClient((http.Request request) async {
          return jsonResponse(jsonEncode(<String, dynamic>{
            'data': <dynamic>[
              <String, dynamic>{
                'id': 'conv-3',
                'conversation_type': 'DIRECT',
                'title': 'quocbao',
                'other_user_id': 'user-3',
                'unread_count': 1,
              },
            ],
          }));
        }),
      );

      final List<ChatThread> threads = await service.fetchThreads();

      expect(threads.single.participantName, 'quocbao');
      expect(threads.single.unreadCount, 1);
    });

    test('fetchMessages gửi page và đảo lại theo thời gian tăng dần', () async {
      late Uri captured;
      final ApiChatService service = await buildService(
        MockClient((http.Request request) async {
          captured = request.url;
          return jsonResponse(jsonEncode(<dynamic>[
            <String, dynamic>{
              'id': 'msg-2',
              'conversation_id': 'conv-1',
              'user_id': 'user-2',
              'username': 'minhanh',
              'content': 'Sau',
              'created_at': '2026-11-20T09:31:00',
            },
            <String, dynamic>{
              'id': 'msg-1',
              'conversation_id': 'conv-1',
              'user_id': 'user-9',
              'username': 'quocbao',
              'content': 'Trước',
              'created_at': '2026-11-20T09:30:00',
            },
          ]));
        }),
      );

      final List<ChatMessage> messages =
          await service.fetchMessages('conv-1', page: 2);

      expect(captured.path, '/api/messages/conv-1');
      expect(captured.queryParameters['page'], '2');
      expect(captured.queryParameters['size'], '50');
      expect(messages.first.id, 'msg-1');
      expect(messages.last.id, 'msg-2');
      expect(messages.last.senderName, 'minhanh');
      expect(messages.last.isMine, isFalse);
    });
  });

  group('ApiChatService thông tin nhóm', () {
    test('fetchMembers đọc group_role và bỏ bản ghi thiếu user_id', () async {
      late Uri captured;
      final ApiChatService service = await buildService(
        MockClient((http.Request request) async {
          captured = request.url;
          return jsonResponse(jsonEncode(<dynamic>[
            <String, dynamic>{
              'user_id': 'user-1',
              'username': 'admin01',
              'group_role': 'ADMIN',
              'avatar_url': 'https://example.com/a.png',
            },
            <String, dynamic>{
              'user_id': '',
              'username': 'thieu-id',
              'group_role': 'MEMBER',
            },
            <String, dynamic>{
              'user_id': 'user-2',
              'username': 'member01',
              'group_role': 'MEMBER',
              'avatar_url': null,
            },
          ]));
        }),
      );

      final List<GroupMember> members = await service.fetchMembers('conv-1');

      expect(captured.path, '/api/conversations/conv-1/members');
      expect(members.length, 2);
      expect(members.first.userId, 'user-1');
      expect(members.first.isAdmin, isTrue);
      expect(members.first.roleLabel, 'Quản trị viên');
      expect(members.last.roleLabel, 'Thành viên');
    });

    test('updateGroup chỉ gửi field được truyền (không xoá field còn lại)',
        () async {
      final List<Map<String, dynamic>> bodies = <Map<String, dynamic>>[];
      final ApiChatService service = await buildService(
        MockClient((http.Request request) async {
          bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
          return jsonResponse(jsonEncode(<String, dynamic>{'message': 'ok'}));
        }),
      );

      await service.updateGroup('conv-1', title: 'Nhóm mới');
      await service.updateGroup('conv-1',
          avatarUrl: 'https://example.com/group.png');

      expect(bodies, <Map<String, dynamic>>[
        <String, dynamic>{'title': 'Nhóm mới'},
        <String, dynamic>{'avatar_url': 'https://example.com/group.png'},
      ]);
    });

    test('addMembers trả số người đã thêm', () async {
      late http.Request captured;
      final ApiChatService service = await buildService(
        MockClient((http.Request request) async {
          captured = request;
          return jsonResponse(jsonEncode(<String, dynamic>{
            'message': 'ok',
            'added': 2,
          }));
        }),
      );

      final int added = await service.addMembers('conv-1', <String>[
        'user-2',
        'user-3',
      ]);

      expect(captured.method, 'POST');
      expect(captured.url.path, '/api/conversations/conv-1/members');
      expect(jsonDecode(captured.body), <String, dynamic>{
        'memberIds': <String>['user-2', 'user-3'],
      });
      expect(added, 2);
    });

    test('removeMember/changeRole dùng đúng method, path và body', () async {
      final List<String> calls = <String>[];
      final ApiChatService service = await buildService(
        MockClient((http.Request request) async {
          calls.add('${request.method} ${request.url.path}');
          if (request.method == 'PUT') {
            expect(jsonDecode(request.body), <String, dynamic>{
              'role': 'ADMIN',
            });
          }
          return jsonResponse(jsonEncode(<String, dynamic>{'message': 'ok'}));
        }),
      );

      await service.removeMember('conv-1', 'user-2');
      await service.changeRole('conv-1', 'user-2', 'admin');

      expect(calls, <String>[
        'DELETE /api/conversations/conv-1/members/user-2',
        'PUT /api/conversations/conv-1/members/user-2/role',
      ]);
    });

    test('markRead gọi POST /api/conversations/{id}/read', () async {
      late String method;
      late Uri captured;
      final ApiChatService service = await buildService(
        MockClient((http.Request request) async {
          method = request.method;
          captured = request.url;
          return jsonResponse('{"message":"ok"}');
        }),
      );

      await service.markRead('conv-1');

      expect(method, 'POST');
      expect(captured.path, '/api/conversations/conv-1/read');
    });
  });
}
