import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/api/api_exception.dart';
import '../../core/di/app_scope.dart';
import '../../models/chat_model.dart';
import '../../models/friendship_model.dart';
import '../../models/user_model.dart';
import '../../navigation/app_arguments.dart';
import '../../state/messages_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/validators.dart';
import '../../widgets/app_button.dart';
import '../../widgets/avatar_view.dart';
import '../../widgets/feedback.dart';
import '../../widgets/konexus_app_bar.dart';
import '../../widgets/state_views.dart';

/// Màn thông tin chat nhóm: thành viên + vai trò, đổi tên/ảnh nhóm, thêm thành
/// viên từ danh sách bạn bè, đổi quyền/kick (ADMIN nhóm) và rời nhóm.
///
/// Toàn bộ thao tác dùng endpoint đã có ở backend (P2) và được phân quyền ở đó;
/// màn hình chỉ ẩn/hiện hành động theo vai trò của người dùng hiện tại.
class GroupInfoPage extends StatefulWidget {
  const GroupInfoPage({super.key, required this.args});

  final ChatArgs args;

  @override
  State<GroupInfoPage> createState() => _GroupInfoPageState();
}

class _GroupInfoPageState extends State<GroupInfoPage> {
  MessagesController? _messages;
  bool _initialized = false;
  bool _isLoading = true;
  bool _isBusy = false;
  String? _error;
  List<GroupMember> _members = <GroupMember>[];

  String get _threadId => widget.args.thread.id;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    _messages = AppScope.of(context).messages;
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    final MessagesController? controller = _messages;
    if (controller == null) {
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final List<GroupMember> members = await controller.loadMembers(_threadId);
      if (!mounted) {
        return;
      }
      setState(() {
        _members = members;
        _isLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.userMessage;
        _isLoading = false;
      });
    }
  }

  String get _myUserId => AppScope.of(context).session.userId ?? '';

  GroupMember? get _myMember {
    for (final GroupMember member in _members) {
      if (member.userId == _myUserId) {
        return member;
      }
    }
    return null;
  }

  bool get _iAmAdmin => _myMember?.isAdmin ?? false;

  /// Chạy một thao tác nhóm, hiện snackbar và tải lại thành viên sau khi xong.
  Future<void> _run(
    Future<void> Function() action,
    String successMessage,
  ) async {
    if (_isBusy) {
      return;
    }
    setState(() => _isBusy = true);
    try {
      await action();
      if (!mounted) {
        return;
      }
      showAppSnackBar(context, successMessage);
      await _loadMembers();
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _renameGroup(ChatThread thread) async {
    final String? name = await showTextInputDialog(
      context,
      title: 'Đổi tên nhóm',
      hint: 'Nhập tên nhóm mới',
      initialValue: thread.participantName,
      validator: (String? value) =>
          Validators.required(value, label: 'Tên nhóm'),
    );
    if (name == null || name.trim().isEmpty || !mounted) {
      return;
    }
    final MessagesController? controller = _messages;
    if (controller == null) {
      return;
    }
    await _run(
      () => controller.updateGroup(_threadId, title: name.trim()),
      'Đã đổi tên nhóm',
    );
  }

  Future<void> _changeGroupAvatar() async {
    final XFile? image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (image == null || !mounted) {
      return;
    }
    final MessagesController? controller = _messages;
    if (controller == null || _isBusy) {
      return;
    }
    setState(() => _isBusy = true);
    try {
      final String url =
          await AppScope.of(context).fileUploadService.uploadFile(image.path);
      if (!mounted) {
        return;
      }
      await controller.updateGroup(_threadId, avatarUrl: url);
      if (!mounted) {
        return;
      }
      showAppSnackBar(context, 'Đã đổi ảnh nhóm');
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _addMembers() async {
    final List<String>? selectedIds = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => _AddMembersSheet(
        existingIds:
            _members.map((GroupMember member) => member.userId).toSet(),
      ),
    );
    if (selectedIds == null || selectedIds.isEmpty || !mounted) {
      return;
    }
    final MessagesController? controller = _messages;
    if (controller == null) {
      return;
    }
    setState(() => _isBusy = true);
    try {
      final int added = await controller.addMembers(_threadId, selectedIds);
      if (!mounted) {
        return;
      }
      showAppSnackBar(
        context,
        added > 0
            ? 'Đã thêm $added thành viên vào nhóm'
            : 'Những người đã chọn đều đã ở trong nhóm',
      );
      await _loadMembers();
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _onMemberAction(GroupMember member, String action) async {
    final MessagesController? controller = _messages;
    if (controller == null) {
      return;
    }
    switch (action) {
      case 'promote':
        await _run(
          () => controller.changeRole(_threadId, member.userId, 'ADMIN'),
          'Đã đặt ${member.username} làm quản trị viên',
        );
        return;
      case 'demote':
        await _run(
          () => controller.changeRole(_threadId, member.userId, 'MEMBER'),
          'Đã chuyển ${member.username} thành thành viên',
        );
        return;
      case 'kick':
        final bool confirmed = await showConfirmDialog(
          context,
          title: 'Xóa thành viên',
          message: 'Xóa ${member.username} khỏi nhóm?',
          confirmLabel: 'Xóa',
          isDestructive: true,
        );
        if (!confirmed || !mounted) {
          return;
        }
        await _run(
          () => controller.removeMember(_threadId, member.userId),
          'Đã xóa ${member.username} khỏi nhóm',
        );
        return;
    }
  }

  Future<void> _leaveGroup() async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Rời nhóm',
      message: 'Bạn sẽ không còn nhận tin nhắn từ nhóm này. Tiếp tục?',
      confirmLabel: 'Rời nhóm',
      isDestructive: true,
    );
    final MessagesController? controller = _messages;
    final String myId = _myUserId;
    if (!confirmed || !mounted || controller == null || myId.isEmpty) {
      return;
    }
    setState(() => _isBusy = true);
    try {
      await controller.leaveGroup(_threadId, myId);
      if (!mounted) {
        return;
      }
      showAppSnackBar(context, 'Đã rời nhóm');
      // Trả `true` để ChatPage biết cần đóng luôn màn hình trò chuyện.
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final MessagesController? controller = _messages;
    if (controller == null) {
      return const Scaffold(body: LoadingView());
    }
    return Scaffold(
      appBar: const AppPageHeader(title: 'Thông tin nhóm'),
      body: ListenableBuilder(
        listenable: controller,
        builder: (BuildContext context, Widget? _) {
          final ChatThread thread =
              controller.threadById(_threadId) ?? widget.args.thread;
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: <Widget>[
              _buildHeader(thread),
              if (_isBusy) const LinearProgressIndicator(minHeight: 2),
              if (_iAmAdmin)
                ListTile(
                  leading: const Icon(Icons.group_add_outlined),
                  title: const Text('Thêm thành viên'),
                  subtitle: const Text('Chọn từ danh sách bạn bè'),
                  enabled: !_isBusy,
                  onTap: _addMembers,
                ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Text(
                  'Thành viên (${_members.length})',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_isLoading)
                const LoadingView(message: 'Đang tải thành viên...')
              else if (_error != null)
                ErrorView(message: _error!, onRetry: _loadMembers)
              else if (_members.isEmpty)
                const EmptyView(
                  message: 'Chưa tải được thành viên của nhóm.',
                  icon: Icons.group_outlined,
                )
              else
                ..._members.map(_buildMemberTile),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AppButton(
                  label: 'Rời nhóm',
                  icon: Icons.logout,
                  variant: AppButtonVariant.danger,
                  isLoading: _isBusy,
                  onPressed: _isBusy ? null : _leaveGroup,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(ChatThread thread) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surfaceMuted,
        borderRadius: AppSpacing.cardRadius,
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        children: <Widget>[
          GestureDetector(
            onTap: _iAmAdmin && !_isBusy ? _changeGroupAvatar : null,
            behavior: HitTestBehavior.opaque,
            child: Stack(
              children: <Widget>[
                AvatarView(
                  name: thread.participantName,
                  imageUrl: thread.avatarUrl,
                  size: 84,
                  fallbackIcon: Icons.groups_outlined,
                ),
                if (_iAmAdmin)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color:
                              isDark ? AppColors.darkSurface : AppColors.white,
                          width: 2,
                        ),
                      ),
                      child: const Icon(Icons.photo_camera_outlined,
                          size: 14, color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Flexible(
                child: InkWell(
                  onTap:
                      _iAmAdmin && !_isBusy ? () => _renameGroup(thread) : null,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      thread.participantName,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              if (_iAmAdmin)
                IconButton(
                  tooltip: 'Đổi tên nhóm',
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: _isBusy ? null : () => _renameGroup(thread),
                ),
            ],
          ),
          Text(
            '${_members.length} thành viên',
            style: TextStyle(
              fontSize: 12,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemberTile(GroupMember member) {
    final bool isMe = member.userId == _myUserId;
    final bool canManage = _iAmAdmin && !isMe;
    return ListTile(
      leading: AvatarView(
        name: member.username,
        imageUrl: member.avatarUrl,
        size: 40,
        showOnlineDot: true,
        isOnline: member.isOnline,
      ),
      title: Text(
        isMe ? '${member.username} (Bạn)' : member.username,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Align(
          alignment: Alignment.centerLeft,
          child: _RoleBadge(
            label: member.roleLabel,
            isAdmin: member.isAdmin,
          ),
        ),
      ),
      trailing: canManage
          ? PopupMenuButton<String>(
              enabled: !_isBusy,
              tooltip: 'Quản lý thành viên',
              onSelected: (String value) => _onMemberAction(member, value),
              itemBuilder: (BuildContext menuContext) =>
                  <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  value: member.isAdmin ? 'demote' : 'promote',
                  child: Text(member.isAdmin
                      ? 'Gỡ quyền quản trị'
                      : 'Đặt làm quản trị viên'),
                ),
                const PopupMenuItem<String>(
                  value: 'kick',
                  child: Text('Xóa khỏi nhóm',
                      style: TextStyle(color: AppColors.danger)),
                ),
              ],
            )
          : null,
    );
  }
}

/// Huy hiệu vai trò trong nhóm: quản trị viên dùng màu primary.
class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.label, required this.isAdmin});

  final String label;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color background = isAdmin
        ? (isDark
            ? AppColors.primaryLight.withAlpha(48)
            : AppColors.primarySoft)
        : (isDark ? AppColors.darkSurface : AppColors.surfaceMuted);
    final Color foreground = isAdmin
        ? (isDark ? AppColors.primaryLight : AppColors.primary)
        : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).dividerColor, width: 0.6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: isAdmin ? FontWeight.w700 : FontWeight.w500,
          color: foreground,
        ),
      ),
    );
  }
}

/// Bottom sheet chọn bạn bè chưa ở trong nhóm để thêm vào nhóm.
class _AddMembersSheet extends StatefulWidget {
  const _AddMembersSheet({required this.existingIds});

  /// Những người đã là thành viên (không hiển thị lại).
  final Set<String> existingIds;

  @override
  State<_AddMembersSheet> createState() => _AddMembersSheetState();
}

class _AddMembersSheetState extends State<_AddMembersSheet> {
  final Set<String> _selected = <String>{};
  bool _initialized = false;
  Future<List<UserModel>>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    _future = _loadCandidates();
  }

  /// Danh sách bạn bè chưa ở trong nhóm (tên lấy từ `UsersDirectory`).
  Future<List<UserModel>> _loadCandidates() async {
    final services = AppScope.of(context);
    await services.usersDirectory.ensureLoaded();
    final List<FriendshipModel> friends =
        await services.friendshipService.fetchFriends();
    final String myId = services.session.userId ?? '';
    final List<UserModel> result = <UserModel>[];
    final Set<String> seen = <String>{};
    for (final FriendshipModel friend in friends) {
      final String otherId = friend.otherUserId(myId);
      if (otherId.isEmpty ||
          otherId == myId ||
          widget.existingIds.contains(otherId) ||
          !seen.add(otherId)) {
        continue;
      }
      final UserModel? user = services.usersDirectory.find(otherId);
      if (user != null) {
        result.add(user);
      }
    }
    result.sort(
        (UserModel a, UserModel b) => a.displayName.compareTo(b.displayName));
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.65,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Thêm thành viên',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: FutureBuilder<List<UserModel>>(
                future: _future,
                builder: (BuildContext context,
                    AsyncSnapshot<List<UserModel>> snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const LoadingView(
                        message: 'Đang tải danh sách bạn bè...');
                  }
                  if (snapshot.hasError) {
                    final Object error = snapshot.error!;
                    return ErrorView(
                      message: error is ApiException
                          ? error.userMessage
                          : 'Không tải được danh sách bạn bè.',
                      onRetry: () => setState(() {
                        _future = _loadCandidates();
                      }),
                    );
                  }
                  final List<UserModel> candidates =
                      snapshot.data ?? const <UserModel>[];
                  if (candidates.isEmpty) {
                    return const EmptyView(
                      message: 'Không có bạn bè nào phù hợp để thêm vào nhóm.\n'
                          'Hãy kết bạn trước hoặc kiểm tra lại thành viên.',
                      icon: Icons.person_add_alt_outlined,
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: candidates.length,
                    itemBuilder: (BuildContext context, int index) {
                      final UserModel user = candidates[index];
                      return CheckboxListTile(
                        value: _selected.contains(user.id),
                        onChanged: (bool? value) => setState(() {
                          if (value == true) {
                            _selected.add(user.id);
                          } else {
                            _selected.remove(user.id);
                          }
                        }),
                        secondary: AvatarView(
                          name: user.displayName,
                          imageUrl: user.avatarUrl,
                          size: 38,
                          isOnline: user.isOnline,
                          showOnlineDot: true,
                        ),
                        title: Text(user.displayName),
                        controlAffinity: ListTileControlAffinity.trailing,
                      );
                    },
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: AppButton(
                  label: _selected.isEmpty
                      ? 'Thêm thành viên'
                      : 'Thêm ${_selected.length} thành viên',
                  icon: Icons.group_add_outlined,
                  onPressed: _selected.isEmpty
                      ? null
                      : () => Navigator.of(context)
                          .pop(_selected.toList(growable: false)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
