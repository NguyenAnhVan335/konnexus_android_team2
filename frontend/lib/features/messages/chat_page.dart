import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/di/app_scope.dart';
import '../../models/chat_model.dart';
import '../../navigation/app_arguments.dart';
import '../../state/messages_controller.dart';
import '../../theme/app_colors.dart';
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
  final ScrollController _scrollController = ScrollController();
  MessagesController? _controller;
  StreamSubscription<ChatMessage>? _subscription;
  Timer? _readDebounce;
  List<ChatMessage> _messages = <ChatMessage>[];
  bool _initialized = false;
  bool _isSending = false;
  bool _isLoadingOlder = false;
  bool _hasMore = true;
  int _page = 0;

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
    _previousActiveThreadId = _controller!.activeThreadId;
    _controller!.setActiveThread(widget.args.thread.id);
    // Đánh dấu đã đọc sau frame đầu để không notifyListeners() trong lúc build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _controller?.markThreadRead(widget.args.thread.id);
      }
    });
    _loadMessages();
  }

  @override
  void dispose() {
    _readDebounce?.cancel();
    _subscription?.cancel();
    _controller?.setActiveThread(_previousActiveThreadId);
    _controller?.closeSocket();
    _textController.dispose();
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
          m.isMine && m.id.startsWith('pending-') && m.text == incoming.text);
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
    _scrollToBottom();
  }

  void _scheduleMarkRead() {
    _readDebounce?.cancel();
    _readDebounce = Timer(const Duration(milliseconds: 600), () {
      _controller?.markThreadRead(widget.args.thread.id);
    });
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
    // Danh sách đảo ngược: mép trên (tin cũ nhất) là maxScrollExtent.
    if (position.pixels >= position.maxScrollExtent - 80) {
      unawaited(_loadOlder());
    }
  }

  Future<void> _send() async {
    final String text = _textController.text.trim();
    final MessagesController? controller = _controller;
    if (text.isEmpty || _isSending || controller == null) {
      return;
    }
    setState(() => _isSending = true);
    try {
      final ChatMessage message = await controller.sendMessage(
        widget.args.thread.id,
        text,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _messages = <ChatMessage>[..._messages, message];
        _textController.clear();
      });
      _scrollToBottom();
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

  void _insertEmoji() {
    final String text = '${_textController.text}😊';
    _textController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }
      // Danh sách đảo ngược nên đáy (tin mới nhất) ứng với offset 0.
      if (_scrollController.offset <= 0) {
        return;
      }
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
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
          builder: (BuildContext context, Widget? _) => _ChatHeader(
            thread: controller.threadById(widget.args.thread.id) ??
                widget.args.thread,
          ),
        ),
      ),
      body: Column(
        children: <Widget>[
          Expanded(child: _buildMessageList(controller)),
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
                    tooltip: 'Emoji',
                    icon: const Icon(Icons.emoji_emotions_outlined),
                    onPressed: _insertEmoji,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Nhập tin nhắn...',
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'Gửi',
                    onPressed: _isSending ? null : _send,
                    icon: _isSending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send, size: 18),
                  ),
                ],
              ),
            ),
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
    final ChatThread thread = controller.threadById(widget.args.thread.id) ??
        widget.args.thread;
    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      itemCount: _messages.length + (_isLoadingOlder ? 1 : 0),
      itemBuilder: (BuildContext context, int index) {
        // Danh sách đảo ngược: index 0 là tin mới nhất (nằm dưới cùng).
        if (index >= _messages.length) {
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
        final int messageIndex = _messages.length - 1 - index;
        final ChatMessage message = _messages[messageIndex];
        final ChatMessage? previous =
            messageIndex > 0 ? _messages[messageIndex - 1] : null;
        // Chat nhóm: chỉ hiện tên/avatar ở tin đầu của mỗi cụm người gửi.
        final bool showSender = thread.isGroup &&
            !message.isMine &&
            (previous == null || previous.senderId != message.senderId);
        return MessageBubble(message: message, showSender: showSender);
      },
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
