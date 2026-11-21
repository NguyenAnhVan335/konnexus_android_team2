import '../core/api/api_client.dart';

/// Mã loại đối tượng backend chấp nhận trong `POST /api/v1/reports`.
class ReportTargets {
  const ReportTargets._();

  static const String post = 'POST';
  static const String comment = 'COMMENT';
  static const String user = 'USER';
}

/// Người dùng gửi báo cáo vi phạm bài viết/bình luận/tài khoản.
///
/// Backend chặn tự báo cáo chính mình (400) và báo cáo trùng còn chờ xử lý
/// (409) — màn hình gọi cần bắt [ApiException] để hiển thị thông báo thân thiện.
class ReportService {
  ReportService(this._api);

  final ApiClient _api;

  /// Gửi báo cáo mới; [reason] tối đa 500 ký tự (backend kiểm tra lại).
  Future<void> createReport({
    required String targetType,
    required String targetId,
    required String reason,
  }) async {
    await _api.post(
      '/api/v1/reports',
      body: <String, dynamic>{
        'target_type': targetType,
        'target_id': targetId,
        'reason': reason,
      },
    );
  }
}
