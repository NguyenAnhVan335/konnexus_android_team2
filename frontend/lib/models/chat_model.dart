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
    this.lastMessageType = 'TEXT',
    this.muted = false,
    this.pinned = false,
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

  /// Loại tin cuối: `TEXT` (mặc định) hoặc `SYSTEM` (thông báo nhóm).
  final String lastMessageType;

  /// Người dùng đã tắt thông báo hội thoại (không snackbar/badge footer).
  final bool muted;

  /// Người dùng đã ghim hội thoại (xếp lên đầu danh sách).
  final bool pinned;

  bool get hasUnread => unreadCount > 0;

  /// Tin cuối là thông báo hệ thống (hiển thị in nghiêng ở danh sách).
  bool get lastMessageIsSystem => lastMessageType.toUpperCase() == 'SYSTEM';

  /// Đọc `ConversationSummaryDTO` của backend (`/api/conversations`).
  ///
  /// Với chat DIRECT, `title`/`avatar_url` do backend tính theo người xem và
  /// `other_user_id` là người còn lại; với nhóm thì `other_user_id` null.
  factory ChatThread.fromApi(Map<String, dynamic> json) {
    final String type = (asString(json['conversation_type']) ??
            asString(json['conversationType']) ??
            asString(json['type']) ??
            '')
        .toUpperCase();
    final String? otherUserId = asString(json['other_user_id']);
    final int memberCount = asInt(json['member_count']);
    // Một số bản ghi cũ thiếu/khác conversation_type: chat 1-1 luôn có
    // other_user_id, còn nhóm thì không -> suy ra để không mất màn thông tin nhóm.
    final bool isGroup = type.contains('GROUP') ||
        (type.isEmpty && (otherUserId == null || otherUserId.isEmpty));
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
      memberCount: memberCount,
      lastMessageType: asString(json['last_message_type']) ?? 'TEXT',
      muted: asBool(json['muted']),
      pinned: asBool(json['pinned']),
    );
  }

  ChatThread copyWith({
    String? participantName,
    String? avatarUrl,
    String? lastMessage,
    DateTime? lastMessageAt,
    int? unreadCount,
    bool? isOnline,
    bool? isGroup,
    String? lastSenderId,
    DateTime? lastSeen,
    int? memberCount,
    String? lastMessageType,
    bool? muted,
    bool? pinned,
  }) {
    return ChatThread(
      id: id,
      participantId: participantId,
      participantName: participantName ?? this.participantName,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      unreadCount: unreadCount ?? this.unreadCount,
      isOnline: isOnline ?? this.isOnline,
      isGroup: isGroup ?? this.isGroup,
      lastSenderId: lastSenderId ?? this.lastSenderId,
      lastSeen: lastSeen ?? this.lastSeen,
      memberCount: memberCount ?? this.memberCount,
      lastMessageType: lastMessageType ?? this.lastMessageType,
      muted: muted ?? this.muted,
      pinned: pinned ?? this.pinned,
    );
  }
}

/// Loại sự kiện realtime ngoài tin nhắn (WebSocket).
enum ChatRealtimeType { typing, read, updated }

/// Sự kiện "đang nhập" (`TYPING`), "đã xem" (`READ`) hoặc tin vừa được
/// sửa/thu hồi (`UPDATE`) do backend broadcast.
class ChatRealtimeEvent {
  const ChatRealtimeEvent({
    required this.type,
    required this.threadId,
    this.userId,
    this.messageId,
    this.message,
  });

  final ChatRealtimeType type;

  /// Hội thoại phát sinh sự kiện (dùng để lọc khi nhiều đoạn chat mở luân phiên).
  final String threadId;

  /// Người đang nhập / người vừa đọc tin.
  final String? userId;

  /// Tin cuối cùng được người kia đánh dấu đã đọc.
  final String? messageId;

  /// Tin nhắn đã được cập nhật (chỉ có với [ChatRealtimeType.updated]).
  final ChatMessage? message;
}

/// Một thành viên của chat nhóm (`MemberResponseDTO` của backend).
class GroupMember {
  const GroupMember({
    required this.userId,
    required this.username,
    required this.role,
    this.avatarUrl,
    this.isOnline = false,
  });

  final String userId;
  final String username;

  /// `ADMIN`, `MODERATOR` hoặc `MEMBER` (backend trả field `group_role`).
  final String role;
  final String? avatarUrl;

  /// Trạng thái online của thành viên (backend trả `is_online`).
  final bool isOnline;

  bool get isAdmin => role.toUpperCase() == 'ADMIN';

  /// Nhãn tiếng Việt của vai trò trong nhóm.
  String get roleLabel {
    switch (role.toUpperCase()) {
      case 'ADMIN':
        return 'Quản trị viên';
      case 'MODERATOR':
        return 'Điều hành viên';
      default:
        return 'Thành viên';
    }
  }

  factory GroupMember.fromApi(Map<String, dynamic> json) {
    return GroupMember(
      userId: asString(json['user_id']) ?? asString(json['userId']) ?? '',
      username: asString(json['username']) ?? '',
      role: asString(json['group_role']) ?? 'MEMBER',
      avatarUrl: asString(json['avatar_url']),
      isOnline: asBool(json['is_online'] ?? json['isOnline']),
    );
  }
}

/// Trạng thái gửi của tin nhắn ở phía người dùng.
enum ChatMessageStatus { sending, sent, failed }

/// Bản trích dẫn của tin nhắn được trả lời (backend: `reply_to`).
class ReplyPreview {
  const ReplyPreview({
    required this.id,
    this.username,
    this.snippet = '',
  });

  final String id;
  final String? username;
  final String snippet;

  /// Tên hiển thị: fallback "Thành viên" khi thiếu username.
  String get displayName {
    final String value = (username ?? '').trim();
    return value.isEmpty ? 'Thành viên' : value;
  }

  factory ReplyPreview.fromJson(Map<String, dynamic> json) {
    return ReplyPreview(
      id: asString(json['id']) ?? '',
      username: asString(json['username']),
      snippet: asString(json['snippet']) ?? '',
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
    this.messageType = 'TEXT',
    this.status = ChatMessageStatus.sent,
    this.editedAt,
    this.isRecalled = false,
    this.replyTo,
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

  /// `TEXT` (mặc định) hoặc `SYSTEM` (thông báo nhóm, không có bong bóng).
  final String messageType;

  /// Trạng thái gửi: đang gửi / đã gửi / gửi lỗi.
  final ChatMessageStatus status;

  /// Thời điểm chỉnh sửa gần nhất; `null` nếu chưa sửa.
  final DateTime? editedAt;

  /// Tin đã bị thu hồi (nội dung/ảnh đã xoá ở backend).
  final bool isRecalled;

  /// Tin được trả lời (nếu có).
  final ReplyPreview? replyTo;

  bool get isSystem => messageType.toUpperCase() == 'SYSTEM';

  /// Tin đã được chỉnh sửa ít nhất một lần.
  bool get isEdited => editedAt != null;

  bool get isSending => status == ChatMessageStatus.sending;

  bool get isFailed => status == ChatMessageStatus.failed;

  ChatMessage copyWith({
    String? id,
    String? text,
    DateTime? sentAt,
    String? attachmentUrl,
    String? messageType,
    ChatMessageStatus? status,
    DateTime? editedAt,
    bool? isRecalled,
    ReplyPreview? replyTo,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      threadId: threadId,
      text: text ?? this.text,
      sentAt: sentAt ?? this.sentAt,
      isMine: isMine,
      senderId: senderId,
      senderName: senderName,
      senderAvatarUrl: senderAvatarUrl,
      attachmentUrl: attachmentUrl ?? this.attachmentUrl,
      messageType: messageType ?? this.messageType,
      status: status ?? this.status,
      editedAt: editedAt ?? this.editedAt,
      isRecalled: isRecalled ?? this.isRecalled,
      replyTo: replyTo ?? this.replyTo,
    );
  }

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
    final dynamic replyJson = json['reply_to'];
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
      messageType: asString(json['message_type']) ?? 'TEXT',
      editedAt: parseApiDate(json['edited_at']),
      isRecalled: asBool(json['is_recalled']),
      replyTo:
          replyJson is Map ? ReplyPreview.fromJson(asMap(replyJson)) : null,
    );
  }
}
