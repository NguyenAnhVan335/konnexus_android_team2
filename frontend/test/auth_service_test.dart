import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:konnexus/core/api/api_client.dart';
import 'package:konnexus/core/api/api_exception.dart';
import 'package:konnexus/services/auth_service.dart';

void main() {
  const Map<String, String> jsonHeaders = <String, String>{
    'content-type': 'application/json; charset=utf-8',
  };

  // `http.Response` mặc định mã hoá Latin-1; đặt charset UTF-8 để giữ tiếng Việt.
  http.Response jsonResponse(String body, [int statusCode = 200]) {
    return http.Response(body, statusCode, headers: jsonHeaders);
  }

  AuthService buildService(MockClient client,
      {void Function()? onUnauthorized}) {
    final ApiClient api = ApiClient(
      headersProvider: () => const <String, String>{},
      httpClient: client,
      baseUrl: 'https://api.test',
      onUnauthorized: onUnauthorized,
    );
    return AuthService(api);
  }

  group('AuthService quên mật khẩu', () {
    test('gửi email đã trim tới /api/auth/forgot-password', () async {
      late http.Request captured;
      final AuthService service = buildService(
        MockClient((http.Request request) async {
          captured = request;
          return jsonResponse(jsonEncode(<String, dynamic>{
            'message': 'Nếu email tồn tại, hướng dẫn đã được gửi.',
          }));
        }),
      );

      await service.forgotPassword('  user@test.local  ');

      expect(captured.method, 'POST');
      expect(captured.url.path, '/api/auth/forgot-password');
      expect(jsonDecode(captured.body), <String, dynamic>{
        'email': 'user@test.local',
      });
    });

    test('resetPassword gửi token + new_password đúng hợp đồng', () async {
      late http.Request captured;
      final AuthService service = buildService(
        MockClient((http.Request request) async {
          captured = request;
          return jsonResponse(jsonEncode(<String, dynamic>{'message': 'ok'}));
        }),
      );

      await service.resetPassword(
          token: '  token-abc  ', newPassword: 'newpass123');

      expect(captured.method, 'POST');
      expect(captured.url.path, '/api/auth/reset-password');
      expect(jsonDecode(captured.body), <String, dynamic>{
        'token': 'token-abc',
        'new_password': 'newpass123',
      });
    });

    test('lỗi 400 trả ApiException và không kích hoạt đăng xuất', () async {
      int unauthorizedCalls = 0;
      final AuthService service = buildService(
        MockClient((http.Request request) async {
          return jsonResponse(
            jsonEncode(<String, dynamic>{
              'message': 'Mã đặt lại mật khẩu không hợp lệ hoặc đã hết hạn',
            }),
            400,
          );
        }),
        onUnauthorized: () => unauthorizedCalls++,
      );

      await expectLater(
        service.resetPassword(token: 'wrong', newPassword: 'newpass123'),
        throwsA(
          isA<ApiException>().having(
            (ApiException error) => error.userMessage,
            'userMessage',
            'Mã đặt lại mật khẩu không hợp lệ hoặc đã hết hạn',
          ),
        ),
      );
      expect(unauthorizedCalls, 0);
    });
  });
}
