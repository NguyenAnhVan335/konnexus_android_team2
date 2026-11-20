import '../utils/json_utils.dart';

/// Model cho module Tin nhắn.
///
/// Dữ liệu được cấp bởi `ApiChatService` (REST + WebSocket). Model được giữ tách
/// khỏi UI.
class ChatThread {
  const ChatThread({
    required this.id,
    required this.participantId,
    required this.participantName,
    required this.lastMessage,
    required this.lastMessageAt,
    this.avatarUrl,
    this.unreadCount = 0,
    this.isOnline = false,
    this.isGroup = false,
    this.lastSenderId,
    this.lastSeen,
    this.memberCount = 0,
  });

  final String id;

  /// Với chat 1-1 là id của người còn lại (`other_user_id`); nhóm để trống.
  final String participantId;
  final String participantName;
  final String lastMessage;
  final DateTime lastMessageAt;
  final String? avatarUrl;
  final int unreadCount;
  final bool isOnline;

  /// `true` khi hội thoại là nhóm (nhiều thành viên).
  final bool isGroup;

  /// Người gửi tin cuối cùng (dùng để hiện tiền tố "Bạn: ").
  final String? lastSenderId;

  /// Lần hoạt động gần nhất của người còn lại (chỉ chat 1-1).
  final DateTime? lastSeen;

  /// Số thành viên của hội thoại (backend trả `member_count`).
  final int memberCount;

  bool get hasUnread => unreadCount > 0;

  /// Đọc `ConversationSummaryDTO` của backend (`/api/conversations`).
  ///
  /// Với chat DIRECT, `title`/`avatar_url` do backend tính theo người xem và
  /// `other_user_id` là người còn lại; với nhóm thì `other_user_id` null.
  factory ChatThread.fromApi(Map<String, dynamic> json) {
    final String type =
        (asString(json['conversation_type']) ?? '').toUpperCase();
    final bool isGroup = type == 'GROUP';
    final String? otherUserId = asString(json['other_user_id']);
    final DateTime? createdAt = parseApiDate(json['created_at']);
    final String title = asString(json['title']) ?? '';
    return ChatThread(
      id: asString(json['id']) ?? '',
      participantId: isGroup ? '' : (otherUserId ?? ''),
      participantName: title.isNotEmpty
          ? title
          : (isGroup ? 'Nhóm trò chuyện' : 'Cuộc trò chuyện'),
      lastMessage: asString(json['last_message']) ?? '',
      lastMessageAt:
          parseApiDate(json['last_message_at']) ?? createdAt ?? DateTime.now(),
      avatarUrl: asString(json['avatar_url']),
      unreadCount: asInt(json['unread_count']),
      isOnline: asBool(json['other_user_online']),
      isGroup: isGroup,
      lastSenderId: asString(json['last_message_sender_id']),
      lastSeen: parseApiDate(json['other_user_last_seen']),
      memberCount: asInt(json['member_count']),
    );
  }

  ChatThread copyWith({
    String? lastMessage,
    DateTime? lastMessageAt,
    int? unreadCount,
    bool? isOnline,
    bool? isGroup,
    String? lastSenderId,
    DateTime? lastSeen,
    int? memberCount,
  }) {
    return ChatThread(
      id: id,
      participantId: participantId,
      participantName: participantName,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      avatarUrl: avatarUrl,
      unreadCount: unreadCount ?? this.unreadCount,
      isOnline: isOnline ?? this.isOnline,
      isGroup: isGroup ?? this.isGroup,
      lastSenderId: lastSenderId ?? this.lastSenderId,
      lastSeen: lastSeen ?? this.lastSeen,
      memberCount: memberCount ?? this.memberCount,
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.threadId,
    required this.text,
    required this.sentAt,
    required this.isMine,
    this.senderId,
    this.senderName,
    this.senderAvatarUrl,
    this.attachmentUrl,
  });

  final String id;
  final String threadId;
  final String text;
  final DateTime sentAt;
  final bool isMine;

  /// Id người gửi (`user_id` của backend).
  final String? senderId;

  /// Tên người gửi (`username`) để hiện trong chat nhóm.
  final String? senderName;

  /// Ảnh đại diện người gửi (`avatar_url`).
  final String? senderAvatarUrl;

  /// Tệp đính kèm của tin nhắn (`attachment_url`), thường là ảnh.
  final String? attachmentUrl;

  /// Đọc `MessageViewDTO` của backend (REST và WebSocket dùng chung).
  ///
  /// [threadId] là hội thoại đang mở (DTO có `conversation_id` nhưng phòng khi
  /// thiếu), [myUserId] để xác định tin của chính mình, [fallbackId] dùng khi
  /// WebSocket chưa kịp trả id.
  factory ChatMessage.fromApi(
    Map<String, dynamic> json, {
    required String threadId,
    String? myUserId,
    String? fallbackId,
  }) {
    final String? senderId = asString(json['user_id']);
    return ChatMessage(
      id: asString(json['id']) ?? fallbackId ?? '',
      threadId: asString(json['conversation_id']) ?? threadId,
      text: asString(json['content']) ?? '',
      sentAt: parseApiDate(json['created_at']) ?? DateTime.now(),
      isMine: myUserId != null && senderId != null && senderId == myUserId,
      senderId: senderId,
      senderName: asString(json['username']),
      senderAvatarUrl: asString(json['avatar_url']),
      attachmentUrl: asString(json['attachment_url']),
    );
  }
}
