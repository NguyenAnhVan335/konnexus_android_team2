import '../core/api/api_client.dart';
import '../models/user_model.dart';
import '../utils/json_utils.dart';

/// Gọi các endpoint người dùng đã có trong backend:
/// - `GET /api/users` (yêu cầu Bearer token) trả về mảng entity `User`.
/// - `PUT /api/users/{id}` cập nhật hồ sơ của chính mình.
///
/// Backend chưa có `GET /api/users/me` nên hồ sơ hiện tại được lấy từ danh sách
/// người dùng theo id trong token.
class UserService {
  UserService(this._api);

  final ApiClient _api;

  Future<List<UserModel>> fetchUsers() async {
    final dynamic response = await _api.get('/api/users');
    return asList(response)
        .whereType<Map>()
        .map((dynamic item) => UserModel.fromJson(asMap(item)))
        .where((UserModel user) => user.id.isNotEmpty)
        .toList(growable: false);
  }

  Future<UserModel?> findById(String userId) async {
    final List<UserModel> users = await fetchUsers();
    for (final UserModel user in users) {
      if (user.id == userId) {
        return user;
      }
    }
    return null;
  }

  /// Cập nhật hồ sơ cơ bản. Mật khẩu được đổi qua [changePassword] để tránh
  /// vô tình ghi đè khi người dùng chỉ sửa tên/email/avatar.
  /// Backend đã có cột `note`/`birthday`/`address`/`gender` nên các trường này
  /// được lưu thật (gửi `null` để xoá giá trị).
  Future<void> updateProfile({
    required String userId,
    required String username,
    required String email,
    String? avatarUrl,
    String? note,
    DateTime? birthday,
    String? address,
    String? gender,
  }) async {
    await _api.put(
      '/api/users/$userId',
      body: <String, dynamic>{
        'username': username.trim(),
        'email': email.trim(),
        'avatar_url': avatarUrl,
        'note': note?.trim(),
        // Backend dùng LocalDate nên chỉ gửi phần ngày (yyyy-MM-dd).
        'birthday': _isoDateOnly(birthday),
        'address': address?.trim(),
        'gender': gender,
      },
    );
  }

  /// Định dạng `yyyy-MM-dd` cho cột `birthday` (LocalDate của backend).
  String? _isoDateOnly(DateTime? value) {
    if (value == null) {
      return null;
    }
    final String month = value.month.toString().padLeft(2, '0');
    final String day = value.day.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-$month-$day';
  }

  /// Đổi mật khẩu: backend yêu cầu đúng mật khẩu hiện tại.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _api.put(
      '/api/users/password',
      body: <String, dynamic>{
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
  }

  /// Cập nhật trạng thái online/offline của người dùng hiện tại.
  Future<void> updateStatus(bool online) async {
    await _api.put('/api/users/status?online=$online');
  }
}
