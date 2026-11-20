import 'dart:async';

import 'app_change_notifier.dart';

import '../core/api/api_exception.dart';
import '../models/chat_model.dart';
import '../services/chat_service.dart';

/// Trạng thái module Tin nhắn (dữ liệu do [ApiChatService] cung cấp).
///
/// Đây là controller dùng chung (singleton trong `AppServices`) để danh sách hội
/// thoại, badge trên thanh điều hướng và màn hình chat luôn đồng bộ; nhờ vậy
/// cũng chỉ có một vòng polling duy nhất cho toàn ứng dụng.
class MessagesController extends AppChangeNotifier {
  MessagesController(this._chatService);

  final ChatService _chatService;

  /// Chu kỳ poll danh sách hội thoại (badge + thông báo tin mới).
  static const Duration _pollInterval = Duration(seconds: 6);

  List<ChatThread> _threads = <ChatThread>[];
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _error;
  Timer? _pollTimer;
  String? _activeThreadId;
  final StreamController<ChatThread> _newMessageController =
      StreamController<ChatThread>.broadcast();

  List<ChatThread> get threads => _threads;

  bool get isLoading => _isLoading;

  String? get error => _error;

  /// Tổng số tin nhắn chưa đọc của mọi hội thoại (badge ở thanh điều hướng).
  int get totalUnread => _threads.fold<int>(
        0,
        (int sum, ChatThread thread) => sum + thread.unreadCount,
      );

  /// Hội thoại đang mở trong `ChatPage`; `null` khi không ở trong đoạn chat nào.
  String? get activeThreadId => _activeThreadId;

  /// Luồng "tin mới đến": phát ra hội thoại có tin nhắn mới so với lần poll trước
  /// (dùng để hiện snackbar trong `MainShell`).
  Stream<ChatThread> get newMessageStream => _newMessageController.stream;

  ChatThread? threadById(String threadId) {
    final int index = _indexOf(threadId);
    return index == -1 ? null : _threads[index];
  }

  /// Đặt hội thoại đang mở (`null` khi rời màn hình chat).
  void setActiveThread(String? threadId) {
    _activeThreadId = threadId;
  }

  /// Tải lần đầu nếu chưa có dữ liệu.
  Future<void> ensureLoaded() async {
    if (_hasLoaded || _isLoading) {
      return;
    }
    await loadThreads();
  }

  /// Tải danh sách hội thoại.
  ///
  /// [silent] dùng cho polling ngầm: không bật cờ loading, không xoá lỗi cũ và
  /// bỏ qua lỗi mạng để không làm phiền người dùng.
  Future<void> loadThreads({bool silent = false}) async {
    if (_isLoading) {
      return;
    }
    if (silent) {
      try {
        _applyThreads(await _chatService.fetchThreads());
      } on ApiException {
        // Poll ngầm: im lặng, lần poll sau sẽ thử lại.
      }
      return;
    }
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _applyThreads(await _chatService.fetchThreads());
    } on ApiException catch (error) {
      _error = error.userMessage;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Bắt đầu poll mỗi 6 giây (gọi khi vào `MainShell`).
  void startPolling() {
    stopPolling();
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      unawaited(loadThreads(silent: true));
    });
  }

  /// Dừng poll (rời shell hoặc ứng dụng vào nền).
  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  /// Tải một trang tin nhắn của hội thoại (`page = 0` là mới nhất).
  Future<List<ChatMessage>> loadMessages(String threadId, {int page = 0}) {
    return _chatService.fetchMessages(threadId, page: page);
  }

  /// Gửi tin nhắn và cập nhật cục bộ tin cuối trong danh sách hội thoại (không
  /// tải lại toàn bộ danh sách như trước).
  Future<ChatMessage> sendMessage(String threadId, String text) async {
    final ChatMessage message =
        await _chatService.sendMessage(threadId: threadId, text: text);
    final int index = _indexOf(threadId);
    if (index != -1) {
      final String content = message.text.trim();
      _threads = List<ChatThread>.from(_threads)
        ..[index] = _threads[index].copyWith(
          lastMessage: content.isEmpty ? '[Hình ảnh]' : content,
          lastMessageAt: message.sentAt,
          lastSenderId: message.senderId,
          unreadCount: 0,
        );
      notifyListeners();
    }
    return message;
  }

  /// Đánh dấu đã đọc một hội thoại: cập nhật cục bộ ngay (lạc quan) rồi mới gọi
  /// API, để badge biến mất tức thì kể cả khi mạng chậm.
  ///
  /// Luôn gọi API (kể cả khi cục bộ đang là 0) vì tin mới có thể vừa tới qua
  /// WebSocket mà lần poll gần nhất chưa cập nhật `unreadCount`.
  Future<void> markThreadRead(String threadId) async {
    final int index = _indexOf(threadId);
    if (index != -1 && _threads[index].unreadCount > 0) {
      _threads = List<ChatThread>.from(_threads)
        ..[index] = _threads[index].copyWith(unreadCount: 0);
      notifyListeners();
    }
    try {
      await _chatService.markRead(threadId);
    } on ApiException {
      // Giữ trạng thái lạc quan; lần poll sau sẽ đồng bộ lại với backend.
    }
  }

  Future<ChatThread> ensureDirect({
    required String userId,
    required String name,
    String? avatarUrl,
  }) async {
    final ChatThread thread = await _chatService.ensureDirect(
        userId: userId, name: name, avatarUrl: avatarUrl);
    _insertThreadIfMissing(thread);
    return thread;
  }

  /// Tạo nhóm chat mới (nhiều thành viên) và trả về thread vừa tạo.
  Future<ChatThread> createGroup({
    required String title,
    required List<String> memberIds,
    String? avatarUrl,
  }) async {
    final ChatThread thread = await _chatService.createGroup(
        title: title, memberIds: memberIds, avatarUrl: avatarUrl);
    _insertThreadIfMissing(thread);
    return thread;
  }

  /// Lắng nghe tin nhắn realtime của một cuộc trò chuyện.
  Stream<ChatMessage> watchMessages(String threadId) {
    return _chatService.watchMessages(threadId);
  }

  /// Đóng kết nối realtime khi rời màn hình chat.
  void closeSocket() {
    _chatService.closeSocket();
  }

  /// Xoá trạng thái khi đăng xuất để phiên sau không thấy dữ liệu cũ.
  void clear() {
    stopPolling();
    _activeThreadId = null;
    _threads = <ChatThread>[];
    _hasLoaded = false;
    _error = null;
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    stopPolling();
    _newMessageController.close();
    super.dispose();
  }

  int _indexOf(String threadId) =>
      _threads.indexWhere((ChatThread thread) => thread.id == threadId);

  /// Thay danh sách hội thoại; phát sự kiện "tin mới đến" nếu hội thoại có tin
  /// mới hơn và số chưa đọc tăng so với lần tải trước.
  void _applyThreads(List<ChatThread> threads) {
    for (final ChatThread thread in threads) {
      final int previousIndex = _indexOf(thread.id);
      if (previousIndex == -1) {
        continue;
      }
      final ChatThread previous = _threads[previousIndex];
      final bool isNewer = thread.lastMessageAt.isAfter(previous.lastMessageAt);
      final bool hasMoreUnread = thread.unreadCount > previous.unreadCount;
      if (isNewer && hasMoreUnread && !_newMessageController.isClosed) {
        _newMessageController.add(thread);
      }
    }
    _threads = threads;
    _hasLoaded = true;
    notifyListeners();
  }

  void _insertThreadIfMissing(ChatThread thread) {
    if (thread.id.isEmpty || _indexOf(thread.id) != -1) {
      return;
    }
    _threads = <ChatThread>[thread, ..._threads];
    _hasLoaded = true;
    notifyListeners();
  }
}
