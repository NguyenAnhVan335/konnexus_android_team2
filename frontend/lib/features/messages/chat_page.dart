import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/api_exception.dart';
import '../../core/di/app_scope.dart';
import '../../core/di/app_services.dart';
import '../../models/chat_model.dart';
import '../../navigation/app_arguments.dart';
import '../../navigation/app_routes.dart';
import '../../state/messages_controller.dart';
import '../../theme/app_colors.dart';
import '../../utils/chat_timeline.dart';
import '../../utils/formatters.dart';
import '../../widgets/avatar_view.dart';
import '../../widgets/feedback.dart';
import '../../widgets/state_views.dart';
import 'widgets/message_bubble.dart';

/// Màn hình trò chuyện (REST + WebSocket qua `ApiChatService`).
///
/// Controller được lấy từ `AppScope` (dùng chung với MainShell/MessagesPage) nên
/// trạng thái online, số chưa đọc và tin cuối luôn đồng bộ theo polling.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.args});

  final ChatArgs args;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  /// Số tin mỗi trang, khớp `ApiChatService._pageSize`.
  static const int _pageSize = 50;

  final TextEditingController _textController = TextEditingController();
  final FocusNode _inputFocus = FocusNode();
  final ScrollController _scrollController = ScrollController();
  MessagesController? _controller;
  StreamSubscription<ChatMessage>? _subscription;
  StreamSubscription<ChatRealtimeEvent>? _eventsSubscription;
  Timer? _readDebounce;
  Timer? _typingTimer;
  String? _typingUserName;
  final Map<String, String> _memberNames = <String, String>{};
  final Set<String> _seenMessageIds = <String>{};
  DateTime? _lastTypingSentAt;
  List<ChatMessage> _messages = <ChatMessage>[];
  bool _initialized = false;
  bool _isSending = false;
  bool _isUploading = false;
  bool _isLoadingOlder = false;
  bool _hasMore = true;
  int _page = 0;

  /// Số tin mới nhận khi người dùng đang cuộn lên xa (nút mũi tên xuống).
  int _newMessagesCount = 0;

  /// Tin đang được trả lời (khung trích dẫn phía trên ô nhập).
  ChatMessage? _replyTo;

  /// Tin đang được chỉnh sửa trong ô nhập; null khi gửi tin mới.
  ChatMessage? _editing;

  /// Vai trò của người dùng trong nhóm (ADMIN được thu hồi tin người khác).
  String? _myRole;

  /// Key theo id tin nhắn để cuộn tới tin gốc khi bấm vào trích dẫn.
  final Map<String, GlobalKey> _messageKeys = <String, GlobalKey>{};

  /// Hội thoại đang mở trước khi vào trang này (mở chat từ chat khác qua snackbar).
  String? _previousActiveThreadId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    _controller = AppScope.of(context).messages;
    _scrollController.addListener(_onScroll);
    _subscription = _controller!
        .watchMessages(widget.args.thread.id)
        .listen(_onIncoming, onError: (Object _) {});
    _eventsSubscription = _controller!
        .watchEvents(widget.args.thread.id)
        .listen(_onRealtimeEvent, onError: (Object _) {});
    _previousActiveThreadId = _controller!.activeThreadId;
    _controller!.setActiveThread(widget.args.thread.id);
    unawaited(_loadMemberNames());
    // Đánh dấu đã đọc sau frame đầu để không notifyListeners() trong lúc build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _sendReadNow();
      }
    });
    _loadMessages();
  }

  @override
  void dispose() {
    _readDebounce?.cancel();
    _typingTimer?.cancel();
    _subscription?.cancel();
    _eventsSubscription?.cancel();
    _controller?.setActiveThread(_previousActiveThreadId);
    _controller?.closeSocket();
    _textController.dispose();
    _inputFocus.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onIncoming(ChatMessage incoming) {
    if (!mounted || incoming.threadId != widget.args.thread.id) {
      return;
    }
    setState(() {
      final int existingIndex =
          _messages.indexWhere((ChatMessage m) => m.id == incoming.id);
      if (existingIndex >= 0) {
        return;
      }
      // Gửi qua WebSocket trả về bản ghi `pending-...`; thay bằng tin nhắn thật.
      final int pendingIndex = _messages.indexWhere((ChatMessage m) =>
          m.isMine &&
          m.id.startsWith('pending-') &&
          m.text == incoming.text &&
          m.attachmentUrl == incoming.attachmentUrl &&
          m.replyTo?.id == incoming.replyTo?.id);
      if (pendingIndex >= 0) {
        _messages[pendingIndex] = incoming;
      } else {
        _messages = <ChatMessage>[..._messages, incoming];
      }
    });
    if (!incoming.isMine) {
      // Đang mở đoạn chat: dời mốc đã đọc (gộp nhiều tin liên tiếp thành 1 lần).
      _scheduleMarkRead();
    }
    if (_isNearBottom) {
      _scrollToBottom(force: true);
    } else if (!incoming.isMine) {
      setState(() => _newMessagesCount += 1);
    }
  }

  /// Người dùng đang ở gần cuối danh sách (offset 0 là tin mới nhất).
  bool get _isNearBottom =>
      !_scrollController.hasClients || _scrollController.offset <= 90;

  /// Xử lý sự kiện TYPING/READ do WebSocket broadcast.
  void _onRealtimeEvent(ChatRealtimeEvent event) {
    if (!mounted || event.threadId != widget.args.thread.id) {
      return;
    }
    final String myId = AppScope.of(context).session.userId ?? '';
    if (event.type == ChatRealtimeType.updated) {
      final ChatMessage? updated = event.message;
      if (updated == null) {
        return;
      }
      setState(() {
        final int index =
            _messages.indexWhere((ChatMessage item) => item.id == updated.id);
        if (index >= 0) {
          _messages = <ChatMessage>[..._messages]..[index] = updated;
        }
      });
      return;
    }
    if (event.type == ChatRealtimeType.typing) {
      final String? userId = event.userId;
      if (userId == null || userId == myId) {
        return;
      }
      _typingTimer?.cancel();
      setState(() => _typingUserName = _senderName(userId));
      _typingTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() => _typingUserName = null);
        }
      });
      return;
    }
    if (event.type == ChatRealtimeType.read) {
      if (event.userId == null || event.userId == myId) {
        return;
      }
      final ChatThread thread =
          _controller?.threadById(widget.args.thread.id) ?? widget.args.thread;
      // "Đã xem" chỉ hiển thị ở chat 1-1 theo yêu cầu.
      if (thread.isGroup) {
        return;
      }
      final String? messageId = event.messageId;
      if (messageId != null && messageId.isNotEmpty) {
        setState(() => _seenMessageIds.add(messageId));
      }
    }
  }

  /// Tên hiển thị của người đang nhập: thành viên nhóm hoặc người kia (1-1).
  String _senderName(String userId) {
    final String? memberName = _memberNames[userId];
    if (memberName != null && memberName.isNotEmpty) {
      return memberName;
    }
    for (final ChatMessage message in _messages.reversed) {
      if (message.senderId == userId) {
        final String name = (message.senderName ?? '').trim();
        if (name.isNotEmpty) {
          return name;
        }
      }
    }
    final ChatThread thread =
        _controller?.threadById(widget.args.thread.id) ?? widget.args.thread;
    return thread.isGroup ? 'Thành viên' : thread.participantName;
  }

  /// Tải tên thành viên để hiện "<tên> đang nhập..." trong chat nhóm.
  Future<void> _loadMemberNames() async {
    final MessagesController? controller = _controller;
    if (controller == null) {
      return;
    }
    final ChatThread thread =
        controller.threadById(widget.args.thread.id) ?? widget.args.thread;
    if (!thread.isGroup) {
      return;
    }
    try {
      final List<GroupMember> members =
          await controller.loadMembers(widget.args.thread.id);
      if (!mounted) {
        return;
      }
      _memberNames
        ..clear()
        ..addEntries(members.map((GroupMember member) =>
            MapEntry<String, String>(member.userId, member.username)));
      final String myId = AppScope.of(context).session.userId ?? '';
      for (final GroupMember member in members) {
        if (member.userId == myId) {
          _myRole = member.role;
          break;
        }
      }
    } on ApiException {
      // Không lấy được tên thành viên: fallback "Thành viên".
    }
  }

  /// Gửi trạng thái đang nhập, tối đa một lần mỗi 2 giây.
  void _onTextChanged(String value) {
    if (value.trim().isEmpty) {
      return;
    }
    final DateTime now = DateTime.now();
    final DateTime? last = _lastTypingSentAt;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      return;
    }
    _lastTypingSentAt = now;
    _controller?.sendTyping(widget.args.thread.id);
  }

  void _scheduleMarkRead() {
    _readDebounce?.cancel();
    _readDebounce = Timer(const Duration(milliseconds: 600), _sendReadNow);
  }

  /// Đánh dấu đã đọc qua REST (badge) và gửi READ qua WebSocket để người gửi
  /// thấy "Đã xem" ngay ở tin cuối của họ.
  void _sendReadNow() {
    final MessagesController? controller = _controller;
    if (controller == null) {
      return;
    }
    final String? lastMessageId = _messages.isEmpty ? null : _messages.last.id;
    controller.markThreadRead(widget.args.thread.id);
    controller.sendRead(widget.args.thread.id, messageId: lastMessageId);
  }

  Future<void> _loadMessages() async {
    final MessagesController? controller = _controller;
    if (controller == null) {
      return;
    }
    try {
      final List<ChatMessage> messages =
          await controller.loadMessages(widget.args.thread.id, page: 0);
      if (!mounted) {
        return;
      }
      setState(() {
        _messages = messages;
        _page = 0;
        _hasMore = messages.length >= _pageSize;
      });
      _scrollToBottom();
      _scheduleMarkRead();
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    }
  }

  /// Cuộn lên đầu danh sách -> tải trang tin cũ hơn.
  Future<void> _loadOlder() async {
    final MessagesController? controller = _controller;
    if (controller == null || _isLoadingOlder || !_hasMore) {
      return;
    }
    setState(() => _isLoadingOlder = true);
    try {
      final List<ChatMessage> older = await controller.loadMessages(
        widget.args.thread.id,
        page: _page + 1,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _page += 1;
        _hasMore = older.length >= _pageSize;
        final Set<String> existingIds =
            _messages.map((ChatMessage message) => message.id).toSet();
        _messages = <ChatMessage>[
          ...older.where(
              (ChatMessage message) => !existingIds.contains(message.id)),
          ..._messages,
        ];
      });
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingOlder = false);
      }
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final ScrollPosition position = _scrollController.position;
    if (position.pixels <= 90 && _newMessagesCount > 0) {
      setState(() => _newMessagesCount = 0);
    }
    // Danh sách đảo ngược: mép trên (tin cũ nhất) là maxScrollExtent.
    if (position.pixels >= position.maxScrollExtent - 80) {
      unawaited(_loadOlder());
    }
  }

  Future<void> _send({String? attachmentUrl}) async {
    final String text = _textController.text.trim();
    final MessagesController? controller = _controller;
    if ((text.isEmpty && attachmentUrl == null) ||
        _isSending ||
        controller == null) {
      return;
    }
    if (_editing != null) {
      await _saveEdit();
      return;
    }
    final ChatMessage? replyingTo = _replyTo;
    final String? replyToId = replyingTo?.id;
    final AppServices services = AppScope.of(context);
    final String pendingId = 'pending-${DateTime.now().microsecondsSinceEpoch}';
    final ChatMessage pending = ChatMessage(
      id: pendingId,
      threadId: widget.args.thread.id,
      text: text,
      sentAt: DateTime.now(),
      isMine: true,
      senderId: services.session.userId,
      senderName: services.session.user?.displayName,
      senderAvatarUrl: services.session.avatarUrl.isEmpty
          ? null
          : services.session.avatarUrl,
      attachmentUrl: attachmentUrl,
      status: ChatMessageStatus.sending,
      replyTo: replyingTo == null
          ? null
          : ReplyPreview(
              id: replyingTo.id,
              username: replyingTo.senderName,
              snippet: replyingTo.isRecalled
                  ? 'Tin nhắn đã thu hồi'
                  : (replyingTo.text.trim().isEmpty
                      ? '[Hình ảnh]'
                      : replyingTo.text.trim()),
            ),
    );
    setState(() {
      _messages = <ChatMessage>[..._messages, pending];
      _textController.clear();
      _replyTo = null;
      _isSending = true;
    });
    _scrollToBottom(force: true);
    await _deliverMessage(
      pendingId: pendingId,
      text: text,
      attachmentUrl: attachmentUrl,
      replyToId: replyToId,
    );
  }

  /// Gửi nội dung đã có (lần đầu hoặc gửi lại tin lỗi) và cập nhật trạng thái.
  Future<void> _deliverMessage({
    required String pendingId,
    required String text,
    String? attachmentUrl,
    String? replyToId,
  }) async {
    final MessagesController? controller = _controller;
    if (controller == null) {
      return;
    }
    try {
      final ChatMessage message = await controller.sendMessage(
        widget.args.thread.id,
        text,
        attachmentUrl: attachmentUrl,
        replyToId: replyToId,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        final int pendingIndex =
            _messages.indexWhere((ChatMessage item) => item.id == pendingId);
        final int realIndex =
            _messages.indexWhere((ChatMessage item) => item.id == message.id);
        if (realIndex != -1) {
          // Bản thật đã về qua WebSocket: chỉ cần bỏ tin pending tạm.
          if (pendingIndex != -1 && pendingIndex != realIndex) {
            _messages = <ChatMessage>[..._messages]..removeAt(pendingIndex);
          }
          return;
        }
        // Tin gửi qua WS trả về id `pending-...`: giữ trạng thái đang gửi cho
        // tới khi backend broadcast bản ghi thật.
        final ChatMessage replacement = message.id.startsWith('pending-')
            ? message.copyWith(status: ChatMessageStatus.sending)
            : message;
        if (pendingIndex != -1) {
          _messages = <ChatMessage>[..._messages]..[pendingIndex] = replacement;
        } else if (!message.id.startsWith('pending-')) {
          _messages = <ChatMessage>[..._messages, replacement];
        }
      });
      // Cuộn xuống cuối cho cả tin tạm và bản thật.
      _scrollToBottom(force: true);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        final int index =
            _messages.indexWhere((ChatMessage item) => item.id == pendingId);
        if (index != -1) {
          _messages = <ChatMessage>[..._messages]..[index] =
              _messages[index].copyWith(status: ChatMessageStatus.failed);
        }
      });
      showAppSnackBar(context, error.userMessage, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  /// Chạm vào tin gửi lỗi để gửi lại với đúng nội dung đã giữ.
  Future<void> _retryMessage(ChatMessage failed) async {
    if (_isSending) {
      return;
    }
    setState(() {
      final int index =
          _messages.indexWhere((ChatMessage item) => item.id == failed.id);
      if (index != -1) {
        _messages = <ChatMessage>[..._messages]..[index] =
            _messages[index].copyWith(status: ChatMessageStatus.sending);
      }
      _isSending = true;
    });
    await _deliverMessage(
      pendingId: failed.id,
      text: failed.text,
      attachmentUrl: failed.attachmentUrl,
      replyToId: failed.replyTo?.id,
    );
  }

  /// Bấm giữ tin nhắn: sao chép nội dung vào clipboard.
  Future<void> _copyMessage(ChatMessage message) async {
    final String text = message.text.trim();
    if (text.isEmpty) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      showAppSnackBar(context, 'Đã sao chép tin nhắn');
    }
  }

  /// Menu bấm giữ tin nhắn: Trả lời / Sao chép / Sửa / Thu hồi (theo quyền).
  Future<void> _showMessageActions(ChatMessage message) async {
    if (message.isSystem || message.isRecalled) {
      // Tin hệ thống/tin đã thu hồi: chỉ cho sao chép nếu còn nội dung.
      if (message.text.trim().isNotEmpty) {
        await _copyMessage(message);
      }
      return;
    }
    final String myId = AppScope.of(context).session.userId ?? '';
    final bool persisted = !message.id.startsWith('pending-');
    final bool canEdit = persisted &&
        message.isMine &&
        (message.attachmentUrl ?? '').trim().isEmpty &&
        message.sentAt
            .isAfter(DateTime.now().subtract(const Duration(minutes: 15)));
    final bool canRecall = persisted &&
        (message.isMine || (message.senderId != myId && _myRole == 'ADMIN'));

    final String? action = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Wrap(
            children: <Widget>[
              if (persisted)
                ListTile(
                  leading: const Icon(Icons.reply_outlined),
                  title: const Text('Trả lời'),
                  onTap: () => Navigator.of(sheetContext).pop('reply'),
                ),
              if (message.text.trim().isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.copy_outlined),
                  title: const Text('Sao chép'),
                  onTap: () => Navigator.of(sheetContext).pop('copy'),
                ),
              if (canEdit)
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Sửa'),
                  onTap: () => Navigator.of(sheetContext).pop('edit'),
                ),
              if (canRecall)
                ListTile(
                  leading:
                      const Icon(Icons.delete_outline, color: AppColors.danger),
                  title: const Text('Thu hồi',
                      style: TextStyle(color: AppColors.danger)),
                  onTap: () => Navigator.of(sheetContext).pop('recall'),
                ),
            ],
          ),
        );
      },
    );
    if (!mounted || action == null) {
      return;
    }
    switch (action) {
      case 'reply':
        setState(() => _replyTo = message);
        _inputFocus.requestFocus();
        break;
      case 'copy':
        await _copyMessage(message);
        break;
      case 'edit':
        _startEdit(message);
        break;
      case 'recall':
        await _recallMessage(message);
        break;
    }
  }

  /// Đưa tin nhắn vào ô nhập để chỉnh sửa.
  void _startEdit(ChatMessage message) {
    setState(() {
      _editing = message;
      _replyTo = null;
      _textController.text = message.text;
      _textController.selection = TextSelection.collapsed(
        offset: _textController.text.length,
      );
    });
    _inputFocus.requestFocus();
  }

  void _cancelEdit() {
    setState(() {
      _editing = null;
      _textController.clear();
    });
  }

  /// Thu hồi tin nhắn sau khi xác nhận và cập nhật bong bóng tại chỗ.
  Future<void> _recallMessage(ChatMessage message) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Thu hồi tin nhắn',
      message: 'Mọi người sẽ thấy "Tin nhắn đã thu hồi" thay cho nội dung này.',
      confirmLabel: 'Thu hồi',
      isDestructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    try {
      final ChatMessage recalled = await _controller!.recallMessage(
        widget.args.thread.id,
        message.id,
      );
      _replaceMessage(recalled);
      if (mounted) {
        showAppSnackBar(context, 'Đã thu hồi tin nhắn');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    }
  }

  /// Lưu nội dung đang sửa; gọi từ nút Gửi khi `_editing != null`.
  Future<void> _saveEdit() async {
    final ChatMessage? editing = _editing;
    final String text = _textController.text.trim();
    if (editing == null || text.isEmpty || _isSending) {
      return;
    }
    setState(() => _isSending = true);
    try {
      final ChatMessage updated = await _controller!.editMessage(
        widget.args.thread.id,
        editing.id,
        text,
      );
      _replaceMessage(updated);
      if (mounted) {
        setState(() {
          _editing = null;
          _textController.clear();
        });
        showAppSnackBar(context, 'Đã cập nhật tin nhắn');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  /// Thay một tin trong danh sách hiện tại (sửa/thu hồi).
  void _replaceMessage(ChatMessage message) {
    if (!mounted) {
      return;
    }
    setState(() {
      final int index =
          _messages.indexWhere((ChatMessage item) => item.id == message.id);
      if (index >= 0) {
        _messages = <ChatMessage>[..._messages]..[index] = message;
      }
    });
  }

  /// Key ổn định cho từng bong bóng để cuộn tới tin được trả lời.
  GlobalKey _keyForMessage(String messageId) {
    return _messageKeys.putIfAbsent(messageId, () => GlobalKey());
  }

  /// Cuộn tới tin gốc của một trích dẫn nếu tin đó đã được tải.
  void _scrollToMessage(String messageId) {
    final int index =
        _messages.indexWhere((ChatMessage message) => message.id == messageId);
    if (index == -1) {
      showAppSnackBar(
        context,
        'Tin nhắn gốc không còn trong đoạn chat đã tải.',
      );
      return;
    }
    final BuildContext? target = _messageKeys[messageId]?.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 260),
        alignment: 0.4,
      );
      return;
    }
    // Tin đã tải nhưng chưa được dựng (ngoài vùng nhìn): ước lượng vị trí theo
    // số tin phía sau rồi cuộn; lần bấm tiếp theo sẽ chính xác khi đã dựng.
    if (!_scrollController.hasClients) {
      return;
    }
    final int behind = _messages.length - 1 - index;
    final double targetOffset = (behind * 62.0)
        .clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        )
        .toDouble();
    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  /// Chọn ảnh từ thư viện, tải lên Cloudinary rồi gửi tin nhắn kèm ảnh.
  Future<void> _pickAndSendImage() async {
    if (_isUploading || _isSending) {
      return;
    }
    final XFile? image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (image == null || !mounted) {
      return;
    }
    setState(() => _isUploading = true);
    try {
      final String url =
          await AppScope.of(context).fileUploadService.uploadFile(image.path);
      if (!mounted) {
        return;
      }
      // Giữ nội dung đang gõ (nếu có) làm chú thích cho ảnh.
      await _send(attachmentUrl: url);
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  void _insertEmoji() {
    final String text = '${_textController.text}😊';
    _textController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _scrollToBottom({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      // Danh sách đảo ngược nên đáy (tin mới nhất) ứng với offset 0.
      final double offset = _scrollController.offset;
      if (offset <= 0) {
        if (_newMessagesCount > 0) {
          setState(() => _newMessagesCount = 0);
        }
        return;
      }
      // Người dùng đang cuộn lên xa: không giật màn hình, hiện nút mũi tên.
      if (!force && offset > 90) {
        return;
      }
      if (_newMessagesCount > 0) {
        setState(() => _newMessagesCount = 0);
      }
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  /// Mở thông tin hội thoại: nhóm -> màn quản lý nhóm, 1-1 -> thông tin gọn.
  Future<void> _openInfo(ChatThread thread) async {
    if (thread.isGroup) {
      await _openGroupInfo(thread);
      return;
    }
    if (!mounted) {
      return;
    }
    await Navigator.of(context).pushNamed(
      AppRoutes.chatInfo,
      arguments: ChatArgs(thread: thread),
    );
  }

  /// Mở màn thông tin nhóm; nếu người dùng vừa rời nhóm thì đóng luôn chat.
  Future<void> _openGroupInfo(ChatThread thread) async {
    final bool? left = await Navigator.of(context).pushNamed<bool>(
      AppRoutes.groupInfo,
      arguments: ChatArgs(thread: thread),
    );
    if (left == true && mounted) {
      Navigator.of(context).pop();
      return;
    }
    if (mounted) {
      // Tên/ảnh nhóm có thể đã đổi -> làm mới tên thành viên cho trạng thái
      // "đang nhập".
      unawaited(_loadMemberNames());
    }
  }

  @override
  Widget build(BuildContext context) {
    final MessagesController controller =
        _controller ?? AppScope.of(context).messages;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        // Header cập nhật theo poll: trạng thái online/số thành viên thay đổi.
        title: ListenableBuilder(
          listenable: controller,
          builder: (BuildContext context, Widget? _) {
            final ChatThread thread =
                controller.threadById(widget.args.thread.id) ??
                    widget.args.thread;
            return InkWell(
              onTap: () => _openInfo(thread),
              child: _ChatHeader(thread: thread),
            );
          },
        ),
        actions: <Widget>[
          ListenableBuilder(
            listenable: controller,
            builder: (BuildContext context, Widget? _) {
              final ChatThread thread =
                  controller.threadById(widget.args.thread.id) ??
                      widget.args.thread;
              return IconButton(
                tooltip:
                    thread.isGroup ? 'Thông tin nhóm' : 'Thông tin đoạn chat',
                icon: Icon(
                    thread.isGroup ? Icons.info_outline : Icons.person_outline),
                onPressed: () => _openInfo(thread),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: Stack(
              children: <Widget>[
                Positioned.fill(child: _buildMessageList(controller)),
                if (_newMessagesCount > 0)
                  Positioned(
                    right: 16,
                    bottom: 12,
                    child: FloatingActionButton.small(
                      heroTag: 'chatScrollToBottom',
                      tooltip: 'Tin nhắn mới',
                      onPressed: () => _scrollToBottom(force: true),
                      child: Badge.count(
                        count: _newMessagesCount,
                        child: const Icon(Icons.keyboard_arrow_down),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 18,
            child: _typingUserName == null
                ? null
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        '${_typingUserName!} đang nhập...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
          ),
          if (_replyTo != null || _editing != null) _buildComposeBanner(isDark),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.white,
                border: Border(
                    top: BorderSide(color: Theme.of(context).dividerColor)),
              ),
              child: Row(
                children: <Widget>[
                  IconButton(
                    tooltip: 'Gửi ảnh',
                    icon: _isUploading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.image_outlined),
                    onPressed:
                        (_isSending || _isUploading) ? null : _pickAndSendImage,
                  ),
                  IconButton(
                    tooltip: 'Emoji',
                    icon: const Icon(Icons.emoji_emotions_outlined),
                    onPressed: _insertEmoji,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      focusNode: _inputFocus,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onChanged: _onTextChanged,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: _editing == null
                            ? 'Nhập tin nhắn...'
                            : 'Chỉnh sửa tin nhắn...',
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: _editing == null ? 'Gửi' : 'Lưu chỉnh sửa',
                    onPressed: (_isSending || _isUploading) ? null : _send,
                    icon: _isSending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(_editing == null ? Icons.send : Icons.check,
                            size: 18),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Khung trích dẫn tin đang trả lời hoặc đang sửa, nằm ngay trên ô nhập.
  Widget _buildComposeBanner(bool isDark) {
    final bool editing = _editing != null;
    final ChatMessage? target = _editing ?? _replyTo;
    if (target == null) {
      return const SizedBox.shrink();
    }
    final Color primary = Theme.of(context).colorScheme.primary;
    final String label = editing
        ? 'Đang sửa tin nhắn'
        : 'Đang trả lời ${(target.senderName ?? '').trim().isEmpty ? 'tin nhắn' : target.senderName}';
    final String snippet = editing
        ? target.text.trim()
        : (target.isRecalled
            ? 'Tin nhắn đã thu hồi'
            : (target.text.trim().isEmpty ? '[Hình ảnh]' : target.text.trim()));
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surfaceMuted,
        border: Border(
          top: BorderSide(color: Theme.of(context).dividerColor, width: 0.6),
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            editing ? Icons.edit_outlined : Icons.reply_outlined,
            size: 16,
            color: primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
                Text(
                  snippet,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Huỷ',
            icon: const Icon(Icons.close, size: 18),
            onPressed: () {
              if (editing) {
                _cancelEdit();
              } else {
                setState(() => _replyTo = null);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMessageList(MessagesController controller) {
    if (_messages.isEmpty) {
      return const EmptyView(
        message: 'Chưa có tin nhắn nào. Hãy gửi lời chào!',
        icon: Icons.forum_outlined,
      );
    }
    final ChatThread thread =
        controller.threadById(widget.args.thread.id) ?? widget.args.thread;
    final int lastOwnIndex =
        _messages.lastIndexWhere((ChatMessage message) => message.isMine);
    final String? lastOwnId =
        lastOwnIndex == -1 ? null : _messages[lastOwnIndex].id;

    // Dựng danh sách phẳng theo thời gian: thanh ngày + bong bóng. ListView
    // đảo ngược nên duyệt ngược danh sách này để hiển thị đúng thứ tự.
    final List<ChatTimelineItem> timeline =
        buildChatTimeline(_messages, isGroup: thread.isGroup);
    final List<Widget> display = <Widget>[];
    for (final ChatTimelineItem item in timeline) {
      if (item.dayLabel != null) {
        display.add(_DayDivider(label: item.dayLabel!));
      }
      final ChatMessage message = item.message;
      final bool showSeen = !thread.isGroup &&
          message.isMine &&
          message.id == lastOwnId &&
          _seenMessageIds.contains(message.id);
      display.add(KeyedSubtree(
        key: _keyForMessage(message.id),
        child: MessageBubble(
          message: message,
          showSender: item.showSender,
          showSeen: showSeen,
          showTime: item.showTime,
          isFirstInGroup: item.isFirstInGroup,
          isLastInGroup: item.isLastInGroup,
          isGroupChat: thread.isGroup,
          onLongPress: () => _showMessageActions(message),
          onRetry: message.isFailed ? () => _retryMessage(message) : null,
          onQuoteTap: message.replyTo == null
              ? null
              : () => _scrollToMessage(message.replyTo!.id),
        ),
      ));
    }

    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      itemCount: display.length + (_isLoadingOlder ? 1 : 0),
      itemBuilder: (BuildContext context, int index) {
        // Danh sách đảo ngược: index 0 là phần tử cuối (tin mới nhất).
        if (index >= display.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        return display[display.length - 1 - index];
      },
    );
  }
}

/// Thanh phân cách ngày trong cuộc trò chuyện ("Hôm nay", "Hôm qua", ...).
class _DayDivider extends StatelessWidget {
  const _DayDivider({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.surfaceMuted,
            borderRadius: BorderRadius.circular(10),
            border:
                Border.all(color: Theme.of(context).dividerColor, width: 0.6),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiêu đề màn hình chat: tên + trạng thái online (1-1) hoặc số thành viên (nhóm).
class _ChatHeader extends StatelessWidget {
  const _ChatHeader({required this.thread});

  final ChatThread thread;

  @override
  Widget build(BuildContext context) {
    final String subtitle = thread.isGroup
        ? (thread.memberCount > 0
            ? '${thread.memberCount} thành viên'
            : 'Nhóm trò chuyện')
        : formatOnlineStatus(
            isOnline: thread.isOnline,
            lastSeen: thread.lastSeen,
          );
    return Row(
      children: <Widget>[
        AvatarView(
          name: thread.participantName,
          imageUrl: thread.avatarUrl,
          size: 32,
          showOnlineDot: !thread.isGroup,
          isOnline: thread.isOnline,
          fallbackIcon: thread.isGroup ? Icons.groups_outlined : null,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                thread.participantName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
