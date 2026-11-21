import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:konnexus/core/di/app_scope.dart';
import 'package:konnexus/core/di/app_services.dart';
import 'package:konnexus/features/messages/create_group_page.dart';
import 'package:konnexus/theme/app_colors.dart';
import 'package:konnexus/theme/app_theme.dart';

http.Response _json(Object body) {
  return http.Response(
    jsonEncode(body),
    200,
    headers: <String, String>{
      'content-type': 'application/json; charset=utf-8'
    },
  );
}

/// Bộ service giả: chỉ trả dữ liệu cho `/api/users` và `/api/friends`.
Future<AppServices> _services() {
  final MockClient client = MockClient((http.Request request) async {
    final String path = request.url.path;
    if (path == '/api/users') {
      return _json(<Map<String, Object>>[
        <String, Object>{'id': 'me', 'username': 'Tôi', 'is_online': true},
        <String, Object>{'id': 'u1', 'username': 'Bạn A'},
        <String, Object>{'id': 'u2', 'username': 'Bạn B'},
        <String, Object>{'id': 'u3', 'username': 'Người lạ'},
      ]);
    }
    if (path == '/api/friends') {
      return _json(<Map<String, Object>>[
        <String, Object>{
          'id': 'f1',
          'sender': <String, Object>{'id': 'me'},
          'receiver': <String, Object>{'id': 'u1'},
          'status': 'ACCEPTED',
        },
        <String, Object>{
          'id': 'f2',
          'sender': <String, Object>{'id': 'u2'},
          'receiver': <String, Object>{'id': 'me'},
          'status': 'ACCEPTED',
        },
        <String, Object>{
          'id': 'f3',
          'sender': <String, Object>{'id': 'me'},
          'receiver': <String, Object>{'id': 'u3'},
          'status': 'PENDING',
        },
      ]);
    }
    return _json(<String, Object>{'message': 'ok'});
  });
  return AppServices.bootstrapForTest(client);
}

void main() {
  testWidgets('CreateGroupPage chỉ liệt kê bạn bè đã chấp nhận',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'konnexus.auth.token': 'test-token',
      'konnexus.auth.user_id': 'me',
    });
    final AppServices services = await _services();
    // Khung máy cao hơn mặc định 800x600 của flutter_test để tránh tràn layout.
    await tester.binding.setSurfaceSize(const Size(400, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(AppColors.primary),
        home: AppScope(services: services, child: const CreateGroupPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bạn A'), findsOneWidget);
    expect(find.text('Bạn B'), findsOneWidget);
    // Người lạ (không phải bạn) và chính mình không xuất hiện.
    expect(find.text('Người lạ'), findsNothing);
    expect(find.text('Tôi'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
