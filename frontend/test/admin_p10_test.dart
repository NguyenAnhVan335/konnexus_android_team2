import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:konnexus/core/api/api_client.dart';
import 'package:konnexus/core/api/api_exception.dart';
import 'package:konnexus/models/admin_model.dart';
import 'package:konnexus/services/admin_service.dart';

void main() {
  const Map<String, String> jsonHeaders = <String, String>{
    'content-type': 'application/json; charset=utf-8',
  };

  group('Model quản trị P10', () {
    test('AdminUserDetail đọc hồ sơ, thống kê và hoạt động gần nhất', () {
      final AdminUserDetail detail = AdminUserDetail.fromJson(
        <String, dynamic>{
          'profile': <String, dynamic>{
            'id': 'u1',
            'username': 'minhanh',
            'email': 'minhanh@example.com',
            'role': 'USER',
            'is_online': true,
            'is_active': true,
            'is_banned': false,
            'created_at': '2026-11-01T08:00:00',
          },
          'stats': <String, dynamic>{
            'posts': 12,
            'comments': 5,
            'messages': 30,
            'friends': 4,
            'reports_received': 2,
            'reports_sent': 1,
            'last_seen': '2026-11-21T09:30:00',
            'created_at': '2026-11-01T08:00:00',
          },
          'recent_activities': <dynamic>[
            <String, dynamic>{
              'action_type': 'POST',
              'target_preview': 'Xin chào Konnexus',
              'created_at': '2026-11-20T10:00:00',
            },
          ],
        },
      );

      expect(detail.profile.username, 'minhanh');
      expect(detail.stats.posts, 12);
      expect(detail.stats.reportsReceived, 2);
      expect(detail.stats.friends, 4);
      expect(detail.stats.createdAt, isNotNull);
      expect(detail.recentActivities.single.isPost, isTrue);
      expect(detail.recentActivities.single.preview, 'Xin chào Konnexus');
    });

    test('BotConfig đọc đủ trường và withDefaults khôi phục mặc định', () {
      final BotConfig config = BotConfig.fromJson(<String, dynamic>{
        'system_prompt': 'Bạn là Charles bản chỉnh sửa.',
        'model': 'openai/gpt-oss-20b',
        'max_replies_per_user_per_hour': 5,
        'enabled': true,
        'default_system_prompt': 'Bạn là Charles mặc định.',
        'default_model': 'openai/gpt-oss-120b',
        'default_max_replies_per_user_per_hour': 20,
        'model_restart_required': true,
      });

      expect(config.maxRepliesPerUserPerHour, 5);
      expect(config.modelRestartRequired, isTrue);
      final BotConfig restored = config.withDefaults();
      expect(restored.systemPrompt, 'Bạn là Charles mặc định.');
      expect(restored.model, 'openai/gpt-oss-120b');
      expect(restored.maxRepliesPerUserPerHour, 20);
    });

    test('SystemHealth đọc DB/WebSocket/bộ nhớ/uptime/bot', () {
      final SystemHealth health = SystemHealth.fromJson(<String, dynamic>{
        'api_level': 2,
        'db': <String, dynamic>{
          'up': true,
          'latency_ms': 7,
          'message': 'Kết nối cơ sở dữ liệu bình thường',
        },
        'websocket_connections': 3,
        'messages_last_hour': 45,
        'jvm_used_mb': 256,
        'jvm_max_mb': 512,
        'uptime_seconds': 7200,
        'bot': <String, dynamic>{
          'enabled': true,
          'model': 'openai/gpt-oss-120b',
          'api_key_configured': true,
          'status': 'OK',
          'message': 'Charles đã sẵn sàng trả lời.',
          'checked_at': '2026-11-21T10:00:00',
        },
        'checked_at': '2026-11-21T10:00:00',
      });

      expect(health.apiLevel, 2);
      expect(health.db.up, isTrue);
      expect(health.db.latencyMs, 7);
      expect(health.websocketConnections, 3);
      expect(health.messagesLastHour, 45);
      expect(health.memoryRatio, 0.5);
      expect(health.uptimeSeconds, 7200);
      expect(health.bot.isOk, isTrue);
    });

    test('AdminAnnouncement đọc lịch sử thông báo', () {
      final AdminAnnouncement item = AdminAnnouncement.fromJson(
        <String, dynamic>{
          'id': 'a1',
          'admin_id': 'admin1',
          'admin_username': 'quan_tri',
          'message': 'Bảo trì lúc 22:00',
          'recipients': 12,
          'created_at': '2026-11-21T09:00:00',
        },
      );

      expect(item.adminName, 'quan_tri');
      expect(item.recipients, 12);
      expect(item.message, 'Bảo trì lúc 22:00');
      expect(item.createdAt, isNotNull);
    });
  });

  group('ApiClient.getBytes', () {
    test('trả bytes thô, giữ BOM và gắn header xác thực', () async {
      late http.Request captured;
      final Uint8List payload = Uint8List.fromList(<int>[
        0xEF, 0xBB, 0xBF, // BOM UTF-8
        0x61, 0x2C, 0x62, // "a,b"
      ]);
      final ApiClient api = ApiClient(
        headersProvider: () =>
            const <String, String>{'Authorization': 'Bearer token'},
        httpClient: MockClient((http.Request request) async {
          captured = request;
          return http.Response.bytes(payload, 200);
        }),
        baseUrl: 'https://api.test',
      );

      final Uint8List bytes = await api.getBytes('/api/admin/export/users.csv');

      expect(captured.method, 'GET');
      expect(captured.url.path, '/api/admin/export/users.csv');
      expect(captured.headers['Authorization'], 'Bearer token');
      expect(captured.headers['Accept'], '*/*');
      expect(bytes, payload);
      expect(bytes[0], 0xEF);
      expect(bytes[1], 0xBB);
      expect(bytes[2], 0xBF);
    });

    test('lỗi HTTP trả JSON được chuyển thành ApiException', () async {
      final ApiClient api = ApiClient(
        headersProvider: () => const <String, String>{},
        httpClient: MockClient((http.Request request) async {
          return http.Response(
            jsonEncode(<String, dynamic>{'message': 'Bạn không có quyền'}),
            403,
            headers: jsonHeaders,
          );
        }),
        baseUrl: 'https://api.test',
      );

      await expectLater(
        api.getBytes('/api/admin/export/stats.csv'),
        throwsA(
          isA<ApiException>()
              .having((ApiException e) => e.statusCode, 'statusCode', 403)
              .having((ApiException e) => e.message, 'message',
                  'Bạn không có quyền'),
        ),
      );
    });

    test('AdminService.downloadUsersCsv gọi đúng endpoint', () async {
      late Uri captured;
      final ApiClient api = ApiClient(
        headersProvider: () => const <String, String>{},
        httpClient: MockClient((http.Request request) async {
          captured = request.url;
          return http.Response.bytes(
            Uint8List.fromList(<int>[0xEF, 0xBB, 0xBF, 0x31]),
            200,
          );
        }),
        baseUrl: 'https://api.test',
      );
      final AdminService service = AdminService(api);

      final Uint8List bytes = await service.downloadUsersCsv();

      expect(captured.path, '/api/admin/export/users.csv');
      expect(bytes.length, 4);
    });
  });
}
