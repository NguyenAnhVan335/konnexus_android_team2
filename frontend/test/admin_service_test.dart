import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:konnexus/core/api/api_client.dart';
import 'package:konnexus/core/api/api_exception.dart';
import 'package:konnexus/models/admin_model.dart';
import 'package:konnexus/models/page_data.dart';
import 'package:konnexus/services/admin_service.dart';

void main() {
  const Map<String, String> jsonHeaders = <String, String>{
    'content-type': 'application/json; charset=utf-8',
  };

  // `http.Response` mặc định mã hoá Latin-1; đặt charset UTF-8 để giữ tiếng Việt.
  http.Response jsonResponse(String body, {int status = 200}) {
    return http.Response(body, status, headers: jsonHeaders);
  }

  /// AdminService thật + ApiClient dùng http client giả.
  AdminService buildService(MockClient client) {
    final ApiClient api = ApiClient(
      headersProvider: () => const <String, String>{},
      httpClient: client,
      baseUrl: 'https://api.test',
    );
    return AdminService(api);
  }

  test('getStats gửi days và đọc envelope ApiResponse', () async {
    late Uri captured;
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        captured = request.url;
        return jsonResponse(jsonEncode(<String, dynamic>{
          'success': true,
          'message': 'Thao tác thành công',
          'data': <String, dynamic>{
            'summary': <String, dynamic>{'totalUsers': 10, 'onlineUsers': 4},
            'series': <String, dynamic>{
              'newUsers': <dynamic>[
                <String, dynamic>{'date': '21/11', 'count': 2},
              ],
              'posts': <dynamic>[],
              'messages': <dynamic>[],
            },
            'topHashtags': <dynamic>[],
            'topUsers': <dynamic>[],
            'bot': <String, dynamic>{
              'enabled': true,
              'repliesTotal': 3,
              'estimatedTokens': 120,
            },
          },
        }));
      }),
    );

    final AdminStats stats = await service.getStats(days: 30);

    expect(captured.path, '/api/admin/stats');
    expect(captured.queryParameters['days'], '30');
    expect(stats.summary.totalUsers, 10);
    expect(stats.summary.onlineUsers, 4);
    expect(stats.series.newUsers.single.date, '21/11');
    expect(stats.bot.enabled, isTrue);
    expect(stats.bot.estimatedTokens, 120);
  });

  test('getUsers đọc PageResponseDTO và bỏ tham số rỗng', () async {
    late Uri captured;
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        captured = request.url;
        return jsonResponse(jsonEncode(<String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'items': <dynamic>[
              <String, dynamic>{
                'id': 'u1',
                'username': 'minhanh',
                'email': 'minhanh@example.com',
                'role': 'USER',
                'is_online': true,
                'is_active': true,
                'is_banned': false,
                'created_at': '2026-11-19T08:30:00',
              },
            ],
            'page': 2,
            'size': 10,
            'total_elements': 23,
            'total_pages': 3,
            'is_last': false,
          },
        }));
      }),
    );

    final PageData<AdminUser> page = await service.getUsers(page: 2, size: 10);

    expect(captured.path, '/api/admin/users');
    expect(captured.queryParameters, <String, String>{
      'page': '2',
      'size': '10',
    });
    expect(page.page, 2);
    expect(page.size, 10);
    expect(page.totalElements, 23);
    expect(page.totalPages, 3);
    expect(page.content.single.username, 'minhanh');
    expect(page.content.single.isOnline, isTrue);
  });

  test('getUsers gửi keyword/role/status đã trim', () async {
    late Uri captured;
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        captured = request.url;
        return jsonResponse(jsonEncode(<String, dynamic>{
          'data': <String, dynamic>{
            'items': <dynamic>[],
            'page': 0,
            'size': 5,
            'total_elements': 0,
            'total_pages': 0,
          },
        }));
      }),
    );

    final PageData<AdminUser> page = await service.getUsers(
      keyword: '  minh ',
      role: 'ADMIN',
      status: 'banned',
      size: 5,
    );

    expect(captured.queryParameters['keyword'], 'minh');
    expect(captured.queryParameters['role'], 'ADMIN');
    expect(captured.queryParameters['status'], 'banned');
    expect(page.content, isEmpty);
    expect(page.totalElements, 0);
  });

  test('setUserBanned/updateUserRole gửi đúng method và body', () async {
    final List<http.Request> requests = <http.Request>[];
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        requests.add(request);
        if (request.url.path.endsWith('/role')) {
          return jsonResponse(jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{
              'id': 'u1',
              'username': 'minhanh',
              'role': 'ADMIN',
            },
          }));
        }
        return jsonResponse(jsonEncode(<String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'id': 'u1',
            'username': 'minhanh',
            'role': 'USER',
            'is_banned': true,
          },
        }));
      }),
    );

    final AdminUser banned = await service.setUserBanned('u1', true);
    final AdminUser promoted = await service.updateUserRole('u1', 'ADMIN');

    expect(requests[0].method, 'PUT');
    expect(requests[0].url.path, '/api/admin/users/u1/ban');
    expect(_asMapBody(requests[0].body)['banned'], isTrue);
    expect(banned.isBanned, isTrue);
    expect(requests[1].method, 'PUT');
    expect(requests[1].url.path, '/api/admin/users/u1/role');
    expect(_asMapBody(requests[1].body)['role'], 'ADMIN');
    expect(promoted.isAdmin, isTrue);
  });

  test('deleteUser/deleteRoom gọi DELETE đúng path', () async {
    final List<http.Request> requests = <http.Request>[];
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        requests.add(request);
        return jsonResponse('{"success":true,"message":"Đã xóa"}');
      }),
    );

    await service.deleteUser('u1');
    await service.deleteRoom('c1');

    expect(requests[0].method, 'DELETE');
    expect(requests[0].url.path, '/api/admin/users/u1');
    expect(requests[1].method, 'DELETE');
    expect(requests[1].url.path, '/api/admin/rooms/c1');
  });

  test('getRooms đọc member_count/message_count và phân trang', () async {
    late Uri captured;
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        captured = request.url;
        return jsonResponse(jsonEncode(<String, dynamic>{
          'data': <String, dynamic>{
            'items': <dynamic>[
              <String, dynamic>{
                'id': 'c1',
                'type': 'GROUP',
                'title': 'Nhóm Mobile 07',
                'member_count': 5,
                'message_count': 21,
                'last_message_at': '2026-11-21T09:45:00',
              },
            ],
            'page': 0,
            'size': 10,
            'total_elements': 1,
            'total_pages': 1,
          },
        }));
      }),
    );

    final PageData<AdminRoom> page = await service.getRooms(page: 0, size: 10);

    expect(captured.path, '/api/admin/rooms');
    expect(captured.queryParameters['page'], '0');
    expect(page.content.single.memberCount, 5);
    expect(page.content.single.messageCount, 21);
    expect(page.content.single.lastMessageAt, DateTime(2026, 11, 21, 9, 45));
    expect(page.totalPages, 1);
  });

  test('getAuditLogs gửi page/size và đọc nhật ký', () async {
    late Uri captured;
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        captured = request.url;
        return jsonResponse(jsonEncode(<String, dynamic>{
          'data': <String, dynamic>{
            'items': <dynamic>[
              <String, dynamic>{
                'id': 'a1',
                'admin_id': 'u1',
                'admin_username': 'minhanh',
                'action': 'BAN_USER',
                'target_type': 'USER',
                'target_id': 'u2',
                'detail': 'Khóa tài khoản quocbao',
                'created_at': '2026-11-21T10:15:00',
              },
            ],
            'page': 1,
            'size': 15,
            'total_elements': 16,
            'total_pages': 2,
          },
        }));
      }),
    );

    final PageData<AdminAuditLog> page =
        await service.getAuditLogs(page: 1, size: 15);

    expect(captured.path, '/api/admin/audit');
    expect(captured.queryParameters['page'], '1');
    expect(captured.queryParameters['size'], '15');
    expect(page.content.single.adminName, 'minhanh');
    expect(page.content.single.action, 'BAN_USER');
    expect(page.totalElements, 16);
  });

  test('toggleBot gửi body và trả trạng thái backend', () async {
    late http.Request captured;
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        captured = request;
        return jsonResponse(jsonEncode(<String, dynamic>{
          'success': true,
          'message': 'Đã bật chatbot Charles',
          'data': <String, dynamic>{'enabled': true},
        }));
      }),
    );

    final bool enabled = await service.toggleBot(true);

    expect(captured.method, 'POST');
    expect(captured.url.path, '/api/admin/bot/toggle');
    expect(_asMapBody(captured.body)['enabled'], isTrue);
    expect(enabled, isTrue);
  });

  test('getPosts gửi bộ lọc kiểm duyệt và đọc AdminPostDTO', () async {
    late Uri captured;
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        captured = request.url;
        return jsonResponse(jsonEncode(<String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'items': <dynamic>[
              <String, dynamic>{
                'id': 'p1',
                'content_excerpt': 'Nội dung bị gỡ',
                'author_id': 'u1',
                'author_username': 'minhanh',
                'created_at': '2026-11-21T09:30:00',
                'reaction_count': 4,
                'comment_count': 2,
                'is_deleted': true,
              },
            ],
            'page': 1,
            'size': 10,
            'total_elements': 11,
            'total_pages': 2,
          },
        }));
      }),
    );

    final PageData<AdminPost> page = await service.getPosts(
      keyword: 'vi phạm',
      deleted: 'true',
      page: 1,
      size: 10,
    );

    expect(captured.path, '/api/admin/posts');
    expect(captured.queryParameters['keyword'], 'vi phạm');
    expect(captured.queryParameters['deleted'], 'true');
    expect(captured.queryParameters['page'], '1');
    expect(page.content.single.isDeleted, isTrue);
    expect(page.content.single.authorName, 'minhanh');
    expect(page.totalElements, 11);
  });

  test('handleReport gửi status/action đúng contract', () async {
    late http.Request captured;
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        captured = request;
        return jsonResponse(jsonEncode(<String, dynamic>{
          'success': true,
          'data': <String, dynamic>{
            'id': 'r1',
            'target_type': 'POST',
            'target_id': 'p1',
            'status': 'RESOLVED',
            'reason': 'Spam',
            'target_owner': 'minhanh',
            'reporter_username': 'quocbao',
          },
        }));
      }),
    );

    final AdminReport report = await service.handleReport(
      'r1',
      status: 'RESOLVED',
      action: 'DELETE_TARGET',
    );

    final Map<String, dynamic> body = _asMapBody(captured.body);
    expect(captured.method, 'PUT');
    expect(captured.url.path, '/api/admin/reports/r1');
    expect(body['status'], 'RESOLVED');
    expect(body['action'], 'DELETE_TARGET');
    expect(report.status, AdminReportStatus.resolved);
    expect(report.canRemoveTarget, isTrue);
  });

  test('sendAnnouncement trả số người dùng đã nhận', () async {
    late http.Request captured;
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        captured = request;
        return jsonResponse(
          jsonEncode(<String, dynamic>{
            'success': true,
            'data': <String, dynamic>{'created': 12},
          }),
          status: 201,
        );
      }),
    );

    final int created = await service.sendAnnouncement('Bảo trì hệ thống');

    expect(captured.method, 'POST');
    expect(captured.url.path, '/api/admin/announcements');
    expect(_asMapBody(captured.body)['message'], 'Bảo trì hệ thống');
    expect(created, 12);
  });

  test('lỗi HTTP được chuyển thành ApiException', () async {
    final AdminService service = buildService(
      MockClient((http.Request request) async {
        return jsonResponse('{"message":"Bạn không có quyền"}', status: 403);
      }),
    );

    await expectLater(
      service.getStats(),
      throwsA(
        isA<ApiException>()
            .having((ApiException error) => error.statusCode, 'statusCode', 403)
            .having((ApiException error) => error.message, 'message',
                'Bạn không có quyền'),
      ),
    );
  });
}

/// Đọc body JSON của request giả để kiểm tra field gửi lên.
Map<String, dynamic> _asMapBody(String body) {
  final dynamic decoded = jsonDecode(body);
  if (decoded is! Map) {
    return <String, dynamic>{};
  }
  return decoded.map<String, dynamic>(
    (dynamic key, dynamic value) =>
        MapEntry<String, dynamic>(key.toString(), value),
  );
}
