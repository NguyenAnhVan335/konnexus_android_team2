import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/di/app_scope.dart';
import '../../models/chat_model.dart';
import '../../navigation/app_arguments.dart';
import '../../navigation/app_routes.dart';
import '../../state/messages_controller.dart';
import '../../theme/app_colors.dart';
import '../../widgets/feedback.dart';
import '../../widgets/konexus_app_bar.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/state_views.dart';
import 'widgets/chat_thread_tile.dart';

/// Danh sách cuộc trò chuyện (gọi REST qua `ApiChatService`).
class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  final TextEditingController _searchController = TextEditingController();
  MessagesController? _controller;
  bool _initialized = false;
  String _keyword = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    // Dùng chung controller với MainShell/ChatPage (badge + thông báo tin mới).
    _controller = AppScope.of(context).messages;
    _controller!.ensureLoaded();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _createGroup() async {
    final Object? result =
        await Navigator.of(context).pushNamed(AppRoutes.createGroup);
    if (!mounted || result is! ChatThread) {
      return;
    }
    final ChatThread thread = result;
    await _controller?.loadThreads();
    if (!mounted) {
      return;
    }
    Navigator.of(context).pushNamed(
      AppRoutes.chat,
      arguments: ChatArgs(thread: thread),
    );
  }

  Future<void> _showThreadSettings(ChatThread thread) async {
    bool muted = thread.muted;
    bool pinned = thread.pinned;
    await showModalBottomSheet<void>(
      context: context,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            Future<void> update({bool? newMuted, bool? newPinned}) async {
              try {
                await _controller?.updateThreadSettings(
                  thread.id,
                  muted: newMuted,
                  pinned: newPinned,
                );
              } on ApiException catch (error) {
                if (sheetContext.mounted) {
                  showAppSnackBar(sheetContext, error.userMessage,
                      isError: true);
                }
              }
            }

            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        thread.participantName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.notifications_off_outlined),
                    title: const Text('Tắt thông báo'),
                    subtitle: const Text(
                        'Không hiện thông báo và không cộng vào badge tin nhắn'),
                    value: muted,
                    onChanged: (bool value) {
                      setSheetState(() => muted = value);
                      update(newMuted: value);
                    },
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.push_pin_outlined),
                    title: const Text('Ghim hội thoại'),
                    subtitle: const Text('Đưa hội thoại lên đầu danh sách'),
                    value: pinned,
                    onChanged: (bool value) {
                      setSheetState(() => pinned = value);
                      update(newPinned: value);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final MessagesController? controller = _controller;
    if (controller == null) {
      return const Scaffold(body: LoadingView());
    }
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: KonexusAppBar(
        title: 'Tin nhắn',
        onAvatarTap: () => Navigator.of(context).pushNamed(AppRoutes.profile),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Tạo nhóm chat',
        onPressed: _createGroup,
        child: const Icon(Icons.group_add_outlined),
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (BuildContext context, Widget? _) {
          final List<ChatThread> threads = controller.threads
              .where(
                (ChatThread thread) =>
                    _keyword.isEmpty ||
                    thread.participantName
                        .toLowerCase()
                        .contains(_keyword.toLowerCase()),
              )
              .toList(growable: false);
          return RefreshIndicator(
            color: Theme.of(context).colorScheme.primary,
            onRefresh: controller.loadThreads,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
              children: <Widget>[
                TextField(
                  controller: _searchController,
                  onChanged: (String value) =>
                      setState(() => _keyword = value.trim()),
                  decoration: InputDecoration(
                    hintText: 'Tìm cuộc trò chuyện',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _keyword.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _keyword = '');
                            },
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                if (controller.isLoading && threads.isEmpty)
                  const SkeletonList(
                    kind: SkeletonKind.thread,
                    count: 5,
                    padding: EdgeInsets.zero,
                  )
                else if (threads.isEmpty)
                  EmptyView(
                    message: _keyword.isEmpty
                        ? 'Chưa có cuộc trò chuyện nào.'
                        : 'Không tìm thấy cuộc trò chuyện phù hợp.',
                    icon: Icons.chat_bubble_outline,
                  )
                else
                  for (final ChatThread thread in threads)
                    ChatThreadTile(
                      thread: thread,
                      onTap: () => Navigator.of(context).pushNamed(
                        AppRoutes.chat,
                        arguments: ChatArgs(thread: thread),
                      ),
                      onLongPress: () => _showThreadSettings(thread),
                    ),
                const SizedBox(height: 8),
                Text(
                  'Gợi ý: mở Bạn bè → "Nhắn tin" để bắt đầu cuộc trò chuyện mới.',
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
