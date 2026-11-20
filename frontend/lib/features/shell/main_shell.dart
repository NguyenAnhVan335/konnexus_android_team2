import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/di/app_scope.dart';
import '../../models/chat_model.dart';
import '../../navigation/app_arguments.dart';
import '../../navigation/app_routes.dart';
import '../../state/messages_controller.dart';
import '../../state/notifications_controller.dart';
import '../../state/session_controller.dart';
import '../../state/users_directory.dart';
import '../../utils/formatters.dart';
import '../../widgets/feedback.dart';
import '../../widgets/konexus_bottom_nav.dart';
import '../explore/explore_page.dart';
import '../friends/friends_page.dart';
import '../home/home_page.dart';
import '../messages/messages_page.dart';
import '../profile/profile_page.dart';

/// Khung chính với thanh điều hướng dưới cùng 5 mục theo wireframe.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _currentIndex = 0;
  SessionController? _session;
  UsersDirectory? _directory;
  NotificationsController? _notifications;
  MessagesController? _messages;
  StreamSubscription<ChatThread>? _messageEvents;
  Timer? _heartbeat;
  bool _initialized = false;

  static const List<Widget> _pages = <Widget>[
    HomePage(),
    ExplorePage(),
    MessagesPage(),
    FriendsPage(),
    ProfilePage(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _heartbeat = Timer.periodic(const Duration(seconds: 30), (_) {
      _session?.setOnline(true);
      _directory?.ensureLoaded(force: true);
      _notifications?.refreshQuietly();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final services = AppScope.of(context);
    _session = services.session;
    _directory = services.usersDirectory;
    _notifications = services.notifications;
    _notifications?.ensureLoaded();
    _messages = services.messages;
    // Badge + thông báo tin mới dùng chung controller với MessagesPage/ChatPage.
    _messages?.startPolling();
    _messageEvents = _messages?.newMessageStream.listen(_onNewMessage);
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    _messageEvents?.cancel();
    _messages?.stopPolling();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _session?.setOnline(false);
      _messages?.stopPolling();
    } else if (state == AppLifecycleState.resumed) {
      _session?.setOnline(true);
      // Quay lại app: cập nhật ngay rồi tiếp tục poll.
      unawaited(_messages?.loadThreads(silent: true));
      _messages?.startPolling();
    }
  }

  /// Tin mới đến từ polling: chỉ báo khi người dùng không ở trong đoạn chat đó.
  void _onNewMessage(ChatThread thread) {
    final MessagesController? messages = _messages;
    if (!mounted || messages == null) {
      return;
    }
    if (messages.activeThreadId == thread.id) {
      return;
    }
    final String? myId = _session?.userId;
    if (myId != null && thread.lastSenderId == myId) {
      return;
    }
    final String preview = formatMessagePreview(thread.lastMessage);
    if (preview.isEmpty) {
      return;
    }
    showAppSnackBar(
      context,
      '${thread.participantName}: $preview',
      floating: true,
      actionLabel: 'Xem',
      onAction: () => Navigator.of(context).pushNamed(
        AppRoutes.chat,
        arguments: ChatArgs(thread: thread),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MessagesController? messages = _messages;
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: messages == null
          ? _buildNav(null)
          : ListenableBuilder(
              listenable: messages,
              builder: (BuildContext context, Widget? _) =>
                  _buildNav(messages),
            ),
    );
  }

  Widget _buildNav(MessagesController? messages) {
    return KonexusBottomNav(
      currentIndex: _currentIndex,
      onSelected: (int index) => setState(() => _currentIndex = index),
      badges: <int, int>{2: messages?.totalUnread ?? 0},
    );
  }
}

