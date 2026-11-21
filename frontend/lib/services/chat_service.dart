import 'dart:async';
import 'dart:convert';

import '../config/api_config.dart';
import '../core/api/api_client.dart';
import '../models/chat_model.dart';
import '../state/session_controller.dart';
import '../utils/json_utils.dart';
import 'chat_socket.dart';

/// Hợp đồng của module Tin nhắn.
abstract class ChatService {
  Future<List<ChatThread>> fetchThreads();

  /// Tải một trang tin nhắn; `page = 0` là trang mới nhất (backend trả 50 tin
  /// mỗi trang, mới nhất trước — service tự đảo lại theo thứ tự thời gian).
  Future<List<ChatMessage>> fetchMessages(String threadId, {int page = 0});

  Future<ChatMessage> sendMessage({
    required String threadId,
    required String text,
    String? attachmentUrl,
    String? replyToId,
  });

  /// Sửa nội dung tin nhắn (backend giới hạn 15 phút, chỉ người gửi).
  Future<ChatMessage> editMessage({
    required String threadId,
    required String messageId,
    required String content,
  });

  /// Thu hồi tin nhắn (người gửi, hoặc quản trị viên nhóm với tin người khác).
  Future<ChatMessage> recallMessage({
    required String threadId,
    required String messageId,
  });

  /// Bật/tắt tắt thông báo hoặc ghim hội thoại cho riêng người dùng hiện tại.
  Future<void> updateThreadSettings(
    String threadId, {
    bool? muted,
    bool? pinned,
  });

  /// Đánh dấu đã đọc toàn bộ hội thoại (POST `/api/conversations/{id}/read`).
  Future<void> markRead(String threadId);

  /// Tạo (hoặc lấy) cuộc trò chuyện 1-1 với một người dùng khác.
  Future<ChatThread> ensureDirect(
      {required String userId, required String name, String? avatarUrl});

  /// Tạo nhóm chat mới (nhiều thành viên) và trả về thread vừa tạo.
  Future<ChatThread> createGroup({
    required String title,
    required List<String> memberIds,
    String? avatarUrl,
  });

  /// Lắng nghe tin nhắn realtime của một cuộc trò chuyện qua WebSocket.
  Stream<ChatMessage> watchMessages(String threadId);

  /// Lắng nghe sự kiện "đang nhập"/"đã xem" của hội thoại đang mở.
  Stream<ChatRealtimeEvent> watchEvents(String threadId);

  /// Gửi trạng thái đang nhập (màn hình tự throttle 2 giây/lần).
  void sendTyping(String threadId);

  /// Gửi xác nhận đã xem tới tin cuối cùng của hội thoại.
  void sendRead(String threadId, {String? messageId});

  /// Đóng kết nối WebSocket realtime (gọi khi rời màn hình chat).
  void closeSocket();

  /// Danh sách thành viên kèm vai trò trong nhóm.
  Future<List<GroupMember>> fetchMembers(String threadId);

  /// Đổi tên/ảnh của nhóm (chỉ ADMIN nhóm; backend đã phân quyền).
  Future<void> updateGroup(
    String threadId, {
    String? title,
    String? avatarUrl,
  });

  /// Thêm thành viên vào nhóm, trả về số người thực sự được thêm.
  Future<int> addMembers(String threadId, List<String> memberIds);

  /// Xóa thành viên khỏi nhóm (tự rời khi truyền chính mình).
  Future<void> removeMember(String threadId, String userId);

  /// Đổi vai trò thành viên (`ADMIN` / `MODERATOR` / `MEMBER`).
  Future<void> changeRole(String threadId, String userId, String role);
}

/// Implementation thật gọi REST của backend (`/api/conversations`, `/api/messages`).
class ApiChatService implements ChatService {
  ApiChatService(this._api, this._session);

  final ApiClient _api;
  final SessionController _session;

  ChatSocket? _socket;
  StreamController<ChatMessage>? _incoming;

  /// Sự kiện đang nhập/đã xem dùng chung cho cả phiên (broadcast, không đóng
  /// theo từng kết nối để `ChatPage` có thể đăng ký trước/sau khi nối socket).
  final StreamController<ChatRealtimeEvent> _events =
      StreamController<ChatRealtimeEvent>.broadcast();
  String? _activeThreadId;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;

  /// Số tin nhắn mỗi trang, khớp mặc định `size=50` của `MessageController`.
  static const int _pageSize = 50;

  @override
  Future<List<ChatThread>> fetchThreads() async {
    final dynamic response = await _api.get('/api/conversations');
    final List<dynamic> list = asList(ApiClient.unwrap(response));
    return list
        .whereType<Map>()
        .map((dynamic item) => _threadFromJson(asMap(item)))
        .toList(growable: false);
  }

  /// Dựng [ChatThread] từ `ConversationSummaryDTO` (dùng chung cho danh sách,
  /// `ensureDirect` và `createGroup`). Logic đọc field nằm ở
  /// [ChatThread.fromApi] để test được độc lập.
  ChatThread _threadFromJson(Map<String, dynamic> conv) =>
      ChatThread.fromApi(conv);

  /// Dựng [ChatMessage] từ `MessageViewDTO` (REST và WebSocket dùng chung).
  ChatMessage _messageFromJson(Map<String, dynamic> m, String threadId) {
    return ChatMessage.fromApi(
      m,
      threadId: threadId,
      myUserId: _session.userId,
    );
  }

  @override
  Future<List<ChatMessage>> fetchMessages(String threadId,
      {int page = 0}) async {
    final dynamic response = await _api.get(
      '/api/messages/$threadId',
      query: <String, String>{'page': '$page', 'size': '$_pageSize'},
    );
    final List<dynamic> list = asList(ApiClient.unwrap(response));
    final List<ChatMessage> messages = list
        .whereType<Map>()
        .map((dynamic item) => _messageFromJson(asMap(item), threadId))
        .toList(growable: false);
    messages
        .sort((ChatMessage a, ChatMessage b) => a.sentAt.compareTo(b.sentAt));
    return messages;
  }

  @override
  Future<void> markRead(String threadId) async {
    await _api.post('/api/conversations/$threadId/read');
  }

  @override
  Future<List<GroupMember>> fetchMembers(String threadId) async {
    final dynamic response =
        await _api.get('/api/conversations/$threadId/members');
    return asList(ApiClient.unwrap(response))
        .whereType<Map>()
        .map((dynamic item) => GroupMember.fromApi(asMap(item)))
        .where((GroupMember member) => member.userId.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<void> updateGroup(
    String threadId, {
    String? title,
    String? avatarUrl,
  }) async {
    await _api.put(
      '/api/conversations/$threadId',
      body: <String, dynamic>{
        if (title != null) 'title': title,
        if (avatarUrl != null) 'avatar_url': avatarUrl,
      },
    );
  }

  @override
  Future<int> addMembers(String threadId, List<String> memberIds) async {
    final dynamic response = await _api.post(
      '/api/conversations/$threadId/members',
      body: <String, dynamic>{'memberIds': memberIds},
    );
    final Map<String, dynamic> map = asMap(ApiClient.unwrap(response));
    return asInt(map['added']);
  }

  @override
  Future<void> removeMember(String threadId, String userId) async {
    await _api.delete('/api/conversations/$threadId/members/$userId');
  }

  @override
  Future<void> changeRole(String threadId, String userId, String role) async {
    await _api.put(
      '/api/conversations/$threadId/members/$userId/role',
      body: <String, dynamic>{'role': role.toUpperCase()},
    );
  }

  @override
  Future<ChatMessage> sendMessage({
    required String threadId,
    required String text,
    String? attachmentUrl,
    String? replyToId,
  }) async {
    final String content = text.trim();
    final String? attachment =
        (attachmentUrl ?? '').trim().isEmpty ? null : attachmentUrl!.trim();
    final ChatSocket? socket = _socket;
    if (socket != null && _activeThreadId == threadId) {
      try {
        // Gửi qua WebSocket để backend broadcast realtime cho mọi người trong
        // phòng (kể cả chính mình). Tin nhắn thật sẽ quay lại qua kênh watchMessages.
        socket.add(jsonEncode(<String, dynamic>{
          'type': 'CHAT',
          'content': content.isEmpty ? null : content,
          'attachment_url': attachment,
          'reply_to_id': replyToId,
        }));
        return ChatMessage(
          id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
          threadId: threadId,
          text: content,
          sentAt: DateTime.now(),
          isMine: true,
          senderId: _session.userId,
          senderName: _session.user?.displayName,
          senderAvatarUrl:
              _session.avatarUrl.isEmpty ? null : _session.avatarUrl,
          attachmentUrl: attachment,
        );
      } catch (_) {
        // Socket vừa đóng: rơi xuống fallback REST bên dưới.
      }
    }

    // Fallback REST khi chưa có kết nối realtime.
    final dynamic response = await _api.post(
      '/api/messages',
      body: <String, dynamic>{
        'conversation_id': threadId,
        'content': content.isEmpty ? null : content,
        'attachment_url': attachment,
        'reply_to_id': replyToId,
      },
    );
    final Map<String, dynamic> m = asMap(ApiClient.unwrap(response));
    return ChatMessage.fromApi(m,
        threadId: threadId, myUserId: _session.userId);
  }

  @override
  Future<ChatMessage> editMessage({
    required String threadId,
    required String messageId,
    required String content,
  }) async {
    final dynamic response = await _api.put(
      '/api/messages/$messageId',
      body: <String, dynamic>{'content': content.trim()},
    );
    return ChatMessage.fromApi(
      asMap(ApiClient.unwrap(response)),
      threadId: threadId,
      myUserId: _session.userId,
    );
  }

  @override
  Future<ChatMessage> recallMessage({
    required String threadId,
    required String messageId,
  }) async {
    final dynamic response = await _api.delete('/api/messages/$messageId');
    return ChatMessage.fromApi(
      asMap(ApiClient.unwrap(response)),
      threadId: threadId,
      myUserId: _session.userId,
    );
  }

  @override
  Future<void> updateThreadSettings(
    String threadId, {
    bool? muted,
    bool? pinned,
  }) async {
    await _api.put(
      '/api/conversations/$threadId/settings',
      body: <String, dynamic>{
        if (muted != null) 'muted': muted,
        if (pinned != null) 'pinned': pinned,
      },
    );
  }

  @override
  Stream<ChatMessage> watchMessages(String threadId) {
    closeSocket();
    _activeThreadId = threadId;
    _reconnectAttempts = 0;
    _incoming = StreamController<ChatMessage>.broadcast();
    unawaited(_connect(threadId));
    return _incoming!.stream;
  }

  @override
  void closeSocket() {
    _activeThreadId = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final ChatSocket? socket = _socket;
    _socket = null;
    socket?.close();
    _incoming?.close();
    _incoming = null;
  }

  @override
  Stream<ChatRealtimeEvent> watchEvents(String threadId) {
    return _events.stream
        .where((ChatRealtimeEvent event) => event.threadId == threadId);
  }

  @override
  void sendTyping(String threadId) {
    _sendRealtime(threadId, <String, dynamic>{'type': 'TYPING'});
  }

  @override
  void sendRead(String threadId, {String? messageId}) {
    _sendRealtime(threadId, <String, dynamic>{
      'type': 'READ',
      if (messageId != null && messageId.isNotEmpty) 'message_id': messageId,
    });
  }

  /// Chỉ gửi khi đang mở đúng hội thoại và socket còn sống.
  void _sendRealtime(String threadId, Map<String, dynamic> payload) {
    final ChatSocket? socket = _socket;
    if (socket == null || _activeThreadId != threadId) {
      return;
    }
    try {
      socket.add(jsonEncode(payload));
    } catch (_) {
      // Socket đang đóng: trạng thái gõ/đã đọc sẽ được gửi lại ở lần sau.
    }
  }

  Future<void> _connect(String threadId) async {
    final String token = _session.token ?? '';
    // Chưa có token thì không thể xác thực WebSocket; chờ lần gọi lại.
    if (token.isEmpty) {
      _scheduleReconnect(threadId);
      return;
    }
    final Uri uri = Uri.parse('${ApiConfig.wsBaseUrl}/chat/$threadId')
        .replace(queryParameters: <String, String>{'token': token});
    try {
      final ChatSocket socket = await ChatSocket.connect(uri.toString());
      // Tránh ghi đè kết nối khi người dùng đã chuyển sang thread khác.
      if (_activeThreadId != threadId) {
        socket.close();
        return;
      }
      _socket = socket;
      _reconnectAttempts = 0;
      socket.listen(
        (dynamic data) => _handleIncoming(threadId, data),
        onDone: () => _handleSocketClosed(threadId, socket),
        onError: (Object error) {
          _emitError(error);
          _handleSocketClosed(threadId, socket);
        },
        cancelOnError: false,
      );
    } catch (_) {
      // Kết nối realtime thất bại (mất mạng, handshake, hoặc nền tảng không
      // hỗ trợ WebSocket như web): thử lại với backoff; trong lúc chờ, người
      // dùng vẫn gửi/nhận được qua REST fallback.
      _scheduleReconnect(threadId);
    }
  }

  /// Xử lý khi socket bị đóng ngoài ý muốn (mất mạng, server ngắt): lên lịch
  /// kết nối lại nếu người dùng vẫn còn ở thread này.
  void _handleSocketClosed(String threadId, ChatSocket socket) {
    if (_activeThreadId != threadId || !identical(_socket, socket)) {
      return;
    }
    _socket = null;
    _scheduleReconnect(threadId);
  }

  /// Kết nối lại với backoff tăng dần (2s -> 4s -> 8s -> 16s -> 30s).
  void _scheduleReconnect(String threadId) {
    if (_activeThreadId != threadId || _reconnectTimer != null) {
      return;
    }
    _reconnectAttempts += 1;
    const List<int> backoffSeconds = <int>[2, 4, 8, 16, 30];
    final int index =
        (_reconnectAttempts - 1).clamp(0, backoffSeconds.length - 1);
    _reconnectTimer = Timer(Duration(seconds: backoffSeconds[index]), () {
      _reconnectTimer = null;
      if (_activeThreadId == threadId) {
        unawaited(_connect(threadId));
      }
    });
  }

  void _emit(ChatMessage message) {
    final StreamController<ChatMessage>? controller = _incoming;
    if (controller == null || controller.isClosed) {
      return;
    }
    controller.add(message);
  }

  void _emitError(Object error) {
    final StreamController<ChatMessage>? controller = _incoming;
    if (controller == null || controller.isClosed) {
      return;
    }
    controller.addError(error);
  }

  void _emitEvent(ChatRealtimeEvent event) {
    if (_events.isClosed) {
      return;
    }
    _events.add(event);
  }

  void _handleIncoming(String threadId, dynamic data) {
    if (data is! String) {
      return;
    }
    final Map<String, dynamic> json;
    try {
      json = jsonDecode(data) as Map<String, dynamic>;
    } on FormatException {
      return;
    } on TypeError {
      return;
    }
    final String type = (asString(json['type']) ?? '').toUpperCase();
    if (type == 'TYPING') {
      _emitEvent(ChatRealtimeEvent(
        type: ChatRealtimeType.typing,
        threadId: threadId,
        userId: asString(json['senderId']) ?? asString(json['sender_id']),
      ));
      return;
    }
    if (type == 'READ') {
      _emitEvent(ChatRealtimeEvent(
        type: ChatRealtimeType.read,
        threadId: threadId,
        userId: asString(json['userId']) ?? asString(json['user_id']),
        messageId: asString(json['message_id']),
      ));
      return;
    }
    if (type == 'UPDATE') {
      _emitEvent(ChatRealtimeEvent(
        type: ChatRealtimeType.updated,
        threadId: threadId,
        message: ChatMessage.fromApi(
          json,
          threadId: threadId,
          myUserId: _session.userId,
        ),
      ));
      return;
    }
    if (type != 'CHAT' || _incoming == null) {
      return;
    }
    _emit(ChatMessage.fromApi(
      json,
      threadId: threadId,
      myUserId: _session.userId,
      fallbackId: 'ws-${DateTime.now().microsecondsSinceEpoch}',
    ));
  }

  @override
  Future<ChatThread> ensureDirect(
      {required String userId, required String name, String? avatarUrl}) async {
    final dynamic response =
        await _api.post('/api/conversations/direct/$userId');
    final ChatThread thread =
        _threadFromJson(asMap(ApiClient.unwrap(response)));
    // Backend có thể trả thiếu title với dữ liệu cũ: dùng tên người dùng FE đã
    // biết để danh sách không hiện "Cuộc trò chuyện".
    if (thread.participantName.isEmpty ||
        thread.participantName == 'Cuộc trò chuyện') {
      return ChatThread(
        id: thread.id,
        participantId: userId,
        participantName: name,
        lastMessage: thread.lastMessage,
        lastMessageAt: thread.lastMessageAt,
        avatarUrl: thread.avatarUrl ?? avatarUrl,
        unreadCount: thread.unreadCount,
        isOnline: thread.isOnline,
        isGroup: thread.isGroup,
        lastSenderId: thread.lastSenderId,
        lastSeen: thread.lastSeen,
        memberCount: thread.memberCount,
      );
    }
    return thread;
  }

  @override
  Future<ChatThread> createGroup({
    required String title,
    required List<String> memberIds,
    String? avatarUrl,
  }) async {
    final dynamic response = await _api.post(
      '/api/conversations',
      body: <String, dynamic>{
        'title': title,
        'memberIds': memberIds,
        'avatar_url': avatarUrl,
      },
    );
    return _threadFromJson(asMap(ApiClient.unwrap(response)));
  }
}
