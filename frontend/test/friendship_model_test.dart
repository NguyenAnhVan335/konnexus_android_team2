import 'package:flutter_test/flutter_test.dart';
import 'package:konnexus/models/friendship_model.dart';

/// Kiểm thử đọc danh sách bạn bè trả về từ `GET /api/friends`
/// (`FriendshipResponseDTO`: sender/receiver + status ACCEPTED).
void main() {
  group('FriendshipModel.fromJson (GET /api/friends)', () {
    test('xác định "người kia" theo người xem ở cả 2 chiều', () {
      final List<FriendshipModel> friends = <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'f-1',
          'sender': <String, dynamic>{
            'id': 'me',
            'username': 'toi',
            'email': 'toi@test.local',
            'avatar_url': null,
          },
          'receiver': <String, dynamic>{
            'id': 'friend-1',
            'username': 'lan',
            'email': 'lan@test.local',
            'avatar_url': 'https://example.com/lan.png',
          },
          'status': 'ACCEPTED',
        },
        <String, dynamic>{
          'id': 'f-2',
          // Chiều ngược lại: mình là người nhận lời mời.
          'sender': <String, dynamic>{
            'id': 'friend-2',
            'username': 'minh',
            'email': 'minh@test.local',
            'avatar_url': null,
          },
          'receiver': <String, dynamic>{
            'id': 'me',
            'username': 'toi',
            'email': 'toi@test.local',
            'avatar_url': null,
          },
          'status': 'ACCEPTED',
        },
      ]
          .map((Map<String, dynamic> item) => FriendshipModel.fromJson(item))
          .toList();

      expect(friends, hasLength(2));
      expect(friends.every((FriendshipModel item) => item.isAccepted), isTrue);
      expect(friends[0].otherUserId('me'), 'friend-1');
      expect(friends[1].otherUserId('me'), 'friend-2');
      // Người kia nhìn lại cũng ra đúng id của mình.
      expect(friends[0].otherUserId('friend-1'), 'me');
    });

    test('lời mời chưa chấp nhận không được coi là bạn bè', () {
      final FriendshipModel pending = FriendshipModel.fromJson(
        <String, dynamic>{
          'id': 'f-3',
          'senderId': 'me',
          'receiverId': 'friend-3',
          'status': 'PENDING',
        },
      );

      expect(pending.isPending, isTrue);
      expect(pending.isAccepted, isFalse);
      expect(pending.otherUserId('me'), 'friend-3');
    });
  });
}
