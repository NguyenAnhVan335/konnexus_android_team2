import '../core/api/api_client.dart';
import '../utils/json_utils.dart';

/// Gọi API chặn/bỏ chặn người dùng (`/api/blocks`).
class BlockService {
  BlockService(this._api);

  final ApiClient _api;

  Future<List<BlockedUser>> fetchBlocked() async {
    final dynamic response = await _api.get('/api/blocks');
    return asList(response)
        .whereType<Map>()
        .map((dynamic item) => BlockedUser.fromJson(asMap(item)))
        .where((BlockedUser user) => user.id.isNotEmpty)
        .toList(growable: false);
  }

  Future<void> block(String userId) async {
    await _api.post('/api/blocks/$userId', body: <String, dynamic>{});
  }

  Future<void> unblock(String userId) async {
    await _api.delete('/api/blocks/$userId');
  }
}

/// Một người dùng trong danh sách đã chặn (BlockedUserDTO của backend).
class BlockedUser {
  const BlockedUser({
    required this.id,
    required this.username,
    this.avatarUrl,
    this.createdAt,
  });

  final String id;
  final String username;
  final String? avatarUrl;
  final DateTime? createdAt;

  String get displayName {
    final String value = username.trim();
    return value.isEmpty ? 'Người dùng' : value;
  }

  factory BlockedUser.fromJson(Map<String, dynamic> json) {
    return BlockedUser(
      id: asString(json['id']) ?? '',
      username: asString(json['username']) ?? '',
      avatarUrl: asString(json['avatar_url']),
      createdAt: parseApiDate(json['created_at']),
    );
  }
}
