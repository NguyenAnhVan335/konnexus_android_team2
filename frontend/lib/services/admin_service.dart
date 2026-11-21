import 'dart:typed_data';

import '../core/api/api_client.dart';
import '../models/admin_model.dart';
import '../models/page_data.dart';
import '../utils/json_utils.dart';

/// Gọi các endpoint quản trị `/api/admin/*` (yêu cầu JWT có role ADMIN).
///
/// Mọi danh sách đều phân trang ở server (`PageResponseDTO`), không lọc
/// phía client để dữ liệu lớn vẫn nhẹ và đúng tổng số.
class AdminService {
  AdminService(this._api);

  final ApiClient _api;

  static const String _base = '/api/admin';

  /// Số liệu dashboard thật; [days] = 7 hoặc 30 (backend kẹp tối đa 90).
  Future<AdminStats> getStats({int days = 7}) async {
    final dynamic response = await _api.get(
      '$_base/stats',
      query: <String, String>{'days': '$days'},
    );
    return AdminStats.fromJson(asMap(ApiClient.unwrap(response)));
  }

  /// Danh sách người dùng có lọc + phân trang ở server.
  ///
  /// [role] = `USER`/`ADMIN`, [status] = `online`/`banned`; chuỗi rỗng = tất cả.
  Future<PageData<AdminUser>> getUsers({
    int page = 0,
    int size = 20,
    String keyword = '',
    String role = '',
    String status = '',
    String sort = '',
  }) async {
    final dynamic response = await _api.get(
      '$_base/users',
      query: _buildQuery(<String, String>{
        'keyword': keyword,
        'role': role,
        'status': status,
        'sort': sort,
        'page': '$page',
        'size': '$size',
      }),
    );
    return PageData<AdminUser>.fromJson(
      ApiClient.unwrap(response),
      AdminUser.fromJson,
    );
  }

  /// Hồ sơ + thống kê + hoạt động gần nhất của một người dùng.
  Future<AdminUserDetail> getUserDetail(String userId) async {
    final dynamic response = await _api.get('$_base/users/$userId/detail');
    return AdminUserDetail.fromJson(asMap(ApiClient.unwrap(response)));
  }

  /// Gửi thông báo SYSTEM riêng cho một người dùng.
  Future<void> notifyUser(String userId, String message) async {
    await _api.post(
      '$_base/users/$userId/notify',
      body: <String, dynamic>{'message': message},
    );
  }

  /// Khóa (`banned = true`) hoặc mở khóa tài khoản.
  Future<AdminUser> setUserBanned(String userId, bool banned) async {
    final dynamic response = await _api.put(
      '$_base/users/$userId/ban',
      body: <String, dynamic>{'banned': banned},
    );
    return AdminUser.fromJson(asMap(ApiClient.unwrap(response)));
  }

  /// Đổi vai trò `USER`/`ADMIN`.
  Future<AdminUser> updateUserRole(String userId, String role) async {
    final dynamic response = await _api.put(
      '$_base/users/$userId/role',
      body: <String, dynamic>{'role': role},
    );
    return AdminUser.fromJson(asMap(ApiClient.unwrap(response)));
  }

  /// Xóa người dùng (backend ẩn danh hóa, không xóa cứng).
  Future<void> deleteUser(String userId) async {
    await _api.delete('$_base/users/$userId');
  }

  /// Danh sách phòng chat kèm số thành viên/tin nhắn, phân trang ở server.
  Future<PageData<AdminRoom>> getRooms({
    int page = 0,
    int size = 20,
    String keyword = '',
  }) async {
    final dynamic response = await _api.get(
      '$_base/rooms',
      query: _buildQuery(<String, String>{
        'keyword': keyword,
        'page': '$page',
        'size': '$size',
      }),
    );
    return PageData<AdminRoom>.fromJson(
      ApiClient.unwrap(response),
      AdminRoom.fromJson,
    );
  }

  /// Xóa phòng chat và toàn bộ tin nhắn liên quan.
  Future<void> deleteRoom(String roomId) async {
    await _api.delete('$_base/rooms/$roomId');
  }

  /// Nhật ký thao tác quản trị, mới nhất trước.
  Future<PageData<AdminAuditLog>> getAuditLogs({
    int page = 0,
    int size = 20,
  }) async {
    final dynamic response = await _api.get(
      '$_base/audit',
      query: <String, String>{'page': '$page', 'size': '$size'},
    );
    return PageData<AdminAuditLog>.fromJson(
      ApiClient.unwrap(response),
      AdminAuditLog.fromJson,
    );
  }

  /// Bật/tắt trợ lý Charles; trả trạng thái thực tế backend ghi nhận.
  Future<bool> toggleBot(bool enabled) async {
    final dynamic response = await _api.post(
      '$_base/bot/toggle',
      body: <String, dynamic>{'enabled': enabled},
    );
    final Map<String, dynamic> data = asMap(ApiClient.unwrap(response));
    return data.containsKey('enabled') ? asBool(data['enabled']) : enabled;
  }

  /// Danh sách bài viết cho kiểm duyệt (gồm cả bài đã gỡ).
  ///
  /// [deleted] = `true` (đã gỡ), `false` (đang hiển thị) hoặc `all`.
  Future<PageData<AdminPost>> getPosts({
    int page = 0,
    int size = 20,
    String keyword = '',
    String deleted = 'all',
    String author = '',
    String from = '',
    String to = '',
  }) async {
    final dynamic response = await _api.get(
      '$_base/posts',
      query: _buildQuery(<String, String>{
        'keyword': keyword,
        'deleted': deleted,
        'author': author,
        'from': from,
        'to': to,
        'page': '$page',
        'size': '$size',
      }),
    );
    return PageData<AdminPost>.fromJson(
      ApiClient.unwrap(response),
      AdminPost.fromJson,
    );
  }

  /// Gỡ (xóa mềm) bài viết; backend gửi thông báo SYSTEM cho tác giả.
  Future<AdminPost> deletePost(String postId) async {
    final dynamic response = await _api.delete('$_base/posts/$postId');
    return AdminPost.fromJson(asMap(ApiClient.unwrap(response)));
  }

  /// Khôi phục bài viết đã gỡ.
  Future<AdminPost> restorePost(String postId) async {
    final dynamic response = await _api.post('$_base/posts/$postId/restore');
    return AdminPost.fromJson(asMap(ApiClient.unwrap(response)));
  }

  /// Hàng đợi báo cáo vi phạm; [status] rỗng = tất cả.
  Future<PageData<AdminReport>> getReports({
    int page = 0,
    int size = 20,
    String status = '',
    String targetType = '',
  }) async {
    final dynamic response = await _api.get(
      '$_base/reports',
      query: _buildQuery(<String, String>{
        'status': status,
        'target_type': targetType,
        'page': '$page',
        'size': '$size',
      }),
    );
    return PageData<AdminReport>.fromJson(
      ApiClient.unwrap(response),
      AdminReport.fromJson,
    );
  }

  /// Xử lý báo cáo: [status] = `RESOLVED`/`DISMISSED`,
  /// [action] = `DELETE_TARGET`/`BAN_USER`/`NONE`.
  Future<AdminReport> handleReport(
    String reportId, {
    required String status,
    String action = 'NONE',
  }) async {
    final dynamic response = await _api.put(
      '$_base/reports/$reportId',
      body: <String, dynamic>{'status': status, 'action': action},
    );
    return AdminReport.fromJson(asMap(ApiClient.unwrap(response)));
  }

  /// Gửi thông báo hệ thống cho toàn bộ người dùng đang active.
  /// Trả số người dùng đã nhận thông báo.
  Future<int> sendAnnouncement(String message) async {
    final dynamic response = await _api.post(
      '$_base/announcements',
      body: <String, dynamic>{'message': message},
    );
    return asInt(asMap(ApiClient.unwrap(response))['created']);
  }

  /// Lịch sử thông báo hệ thống đã gửi.
  Future<PageData<AdminAnnouncement>> getAnnouncements({
    int page = 0,
    int size = 20,
  }) async {
    final dynamic response = await _api.get(
      '$_base/announcements',
      query: <String, String>{'page': '$page', 'size': '$size'},
    );
    return PageData<AdminAnnouncement>.fromJson(
      ApiClient.unwrap(response),
      AdminAnnouncement.fromJson,
    );
  }

  /// Cấu hình Charles (prompt/model/giới hạn mỗi giờ).
  Future<BotConfig> getBotConfig() async {
    final dynamic response = await _api.get('$_base/bot/config');
    return BotConfig.fromJson(asMap(ApiClient.unwrap(response)));
  }

  /// Lưu cấu hình Charles; trả cấu hình backend thực sự ghi nhận.
  Future<BotConfig> saveBotConfig({
    required String systemPrompt,
    required String model,
    required int maxRepliesPerUserPerHour,
  }) async {
    final dynamic response = await _api.put(
      '$_base/bot/config',
      body: <String, dynamic>{
        'system_prompt': systemPrompt,
        'model': model,
        'max_replies_per_user_per_hour': maxRepliesPerUserPerHour,
      },
    );
    return BotConfig.fromJson(asMap(ApiClient.unwrap(response)));
  }

  /// Kiểm tra cấu hình Charles (backend không lộ API key).
  Future<BotHealth> checkBotHealth() async {
    final dynamic response = await _api.get('$_base/bot/health');
    return BotHealth.fromJson(asMap(ApiClient.unwrap(response)));
  }

  /// Sức khỏe hệ thống cho thẻ trên dashboard.
  Future<SystemHealth> getSystemHealth() async {
    final dynamic response = await _api.get('$_base/system/health');
    return SystemHealth.fromJson(asMap(ApiClient.unwrap(response)));
  }

  /// Tải CSV danh sách người dùng (bytes thô, giữ BOM).
  Future<Uint8List> downloadUsersCsv() {
    return _api.getBytes('$_base/export/users.csv');
  }

  /// Tải CSV số liệu 30 ngày (bytes thô, giữ BOM).
  Future<Uint8List> downloadStatsCsv() {
    return _api.getBytes('$_base/export/stats.csv');
  }

  /// Bỏ các tham số rỗng để URL gọn và backend dùng giá trị mặc định.
  Map<String, String> _buildQuery(Map<String, String> raw) {
    final Map<String, String> query = <String, String>{};
    raw.forEach((String key, String value) {
      if (value.trim().isNotEmpty) {
        query[key] = value.trim();
      }
    });
    return query;
  }
}
