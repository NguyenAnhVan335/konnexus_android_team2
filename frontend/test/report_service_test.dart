import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:konnexus/core/api/api_client.dart';
import 'package:konnexus/core/api/api_exception.dart';
import 'package:konnexus/services/report_service.dart';

void main() {
  const Map<String, String> jsonHeaders = <String, String>{
    'content-type': 'application/json; charset=utf-8',
  };

  ReportService buildService(MockClient client) {
    final ApiClient api = ApiClient(
      headersProvider: () => const <String, String>{},
      httpClient: client,
      baseUrl: 'https://api.test',
    );
    return ReportService(api);
  }

  Map<String, dynamic> bodyOf(http.Request request) {
    final dynamic decoded = jsonDecode(request.body);
    if (decoded is! Map) {
      return <String, dynamic>{};
    }
    return decoded.map<String, dynamic>(
      (dynamic key, dynamic value) =>
          MapEntry<String, dynamic>(key.toString(), value),
    );
  }

  test('createReport gửi target_type/target_id/reason đúng contract', () async {
    late http.Request captured;
    final ReportService service = buildService(
      MockClient((http.Request request) async {
        captured = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'message': 'Đã gửi báo cáo vi phạm',
            'data': <String, dynamic>{'id': 'r1', 'status': 'PENDING'},
          }),
          201,
          headers: jsonHeaders,
        );
      }),
    );

    await service.createReport(
      targetType: ReportTargets.comment,
      targetId: 'c1',
      reason: 'Ngôn từ thù địch, xúc phạm',
    );

    final Map<String, dynamic> body = bodyOf(captured);
    expect(captured.method, 'POST');
    expect(captured.url.path, '/api/v1/reports');
    expect(body['target_type'], 'COMMENT');
    expect(body['target_id'], 'c1');
    expect(body['reason'], 'Ngôn từ thù địch, xúc phạm');
  });

  test('báo cáo trùng chờ xử lý trả ApiException 409', () async {
    final ReportService service = buildService(
      MockClient((http.Request request) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'Bạn đã báo cáo đối tượng này và báo cáo đang chờ xử lý',
          }),
          409,
          headers: jsonHeaders,
        );
      }),
    );

    await expectLater(
      service.createReport(
        targetType: ReportTargets.post,
        targetId: 'p1',
        reason: 'Spam',
      ),
      throwsA(
        isA<ApiException>()
            .having((ApiException error) => error.statusCode, 'statusCode', 409)
            .having(
              (ApiException error) => error.message,
              'message',
              'Bạn đã báo cáo đối tượng này và báo cáo đang chờ xử lý',
            ),
      ),
    );
  });
}
