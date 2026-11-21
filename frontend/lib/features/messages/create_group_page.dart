import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/di/app_scope.dart';
import '../../models/chat_model.dart';
import '../../models/friendship_model.dart';
import '../../models/user_model.dart';
import '../../navigation/app_routes.dart';
import '../../state/messages_controller.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/avatar_view.dart';
import '../../widgets/feedback.dart';
import '../../widgets/konexus_app_bar.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/state_views.dart';

/// Màn hình tạo nhóm chat: đặt tên nhóm rồi chọn nhiều thành viên.
///
/// Danh sách chọn chỉ gồm bạn bè đã chấp nhận (`GET /api/friends`) vì backend
/// không cho thêm người lạ vào nhóm. Người tạo tự động được thêm làm quản trị
/// viên (ADMIN) ở backend nên danh sách sẽ loại bỏ chính mình.
class CreateGroupPage extends StatefulWidget {
  const CreateGroupPage({super.key});

  @override
  State<CreateGroupPage> createState() => _CreateGroupPageState();
}

class _CreateGroupPageState extends State<CreateGroupPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedIds = <String>{};
  MessagesController? _messages;
  bool _initialized = false;
  bool _isCreating = false;
  String _keyword = '';
  String _name = '';
  Future<List<UserModel>>? _future;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    _messages = AppScope.of(context).messages;
    _future = _loadFriends();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Danh sách bạn bè đã chấp nhận; tên/ảnh lấy từ `UsersDirectory`.
  Future<List<UserModel>> _loadFriends() async {
    final services = AppScope.of(context);
    await services.usersDirectory.ensureLoaded();
    final List<FriendshipModel> friends =
        await services.friendshipService.fetchFriends();
    final String myId = services.session.userId ?? '';
    final List<UserModel> result = <UserModel>[];
    final Set<String> seen = <String>{};
    for (final FriendshipModel friend in friends) {
      if (!friend.isAccepted) {
        continue;
      }
      // "Người kia" phụ thuộc chiều của lời mời đã được chấp nhận.
      final String otherId = friend.otherUserId(myId);
      if (otherId.isEmpty || otherId == myId || !seen.add(otherId)) {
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

  List<UserModel> _candidates(List<UserModel> friends) {
    final String keyword = _keyword.toLowerCase();
    if (keyword.isEmpty) {
      return friends;
    }
    return friends
        .where((UserModel user) =>
            user.displayName.toLowerCase().contains(keyword))
        .toList(growable: false);
  }

  /// Mở màn Bạn bè để kết bạn, sau đó tải lại danh sách có thể chọn.
  Future<void> _openFriends() async {
    await Navigator.of(context).pushNamed(AppRoutes.friends);
    if (!mounted) {
      return;
    }
    setState(() {
      _selectedIds.clear();
      _future = _loadFriends();
    });
  }

  Future<void> _create() async {
    final MessagesController? controller = _messages;
    if (controller == null || _isCreating) {
      return;
    }
    final String title = _name.trim();
    if (title.isEmpty || _selectedIds.isEmpty) {
      return;
    }
    setState(() => _isCreating = true);
    try {
      final ChatThread thread = await controller.createGroup(
        title: title,
        memberIds: _selectedIds.toList(growable: false),
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(thread);
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      // Hiện đúng thông điệp backend, ví dụ "Chỉ có thể thêm bạn bè vào nhóm."
      showAppSnackBar(context, error.userMessage, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isCreating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canCreate =
        _name.trim().isNotEmpty && _selectedIds.isNotEmpty && !_isCreating;

    return Scaffold(
      appBar: const AppPageHeader(title: 'Tạo nhóm chat'),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: AppTextField(
              controller: _nameController,
              label: 'Tên nhóm',
              hint: 'Ví dụ: Nhóm học tập',
              textInputAction: TextInputAction.next,
              maxLength: 80,
              onChanged: (String value) => setState(() => _name = value),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchController,
              onChanged: (String value) =>
                  setState(() => _keyword = value.trim()),
              decoration: const InputDecoration(
                hintText: 'Tìm bạn bè',
                prefixIcon: Icon(Icons.search, size: 20),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Row(
              children: <Widget>[
                const Text('Đã chọn ',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                Text('${_selectedIds.length} thành viên'),
                const Spacer(),
                if (_selectedIds.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => _selectedIds.clear()),
                    child: const Text('Bỏ chọn tất cả'),
                  ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<UserModel>>(
              future: _future,
              builder: (BuildContext context,
                  AsyncSnapshot<List<UserModel>> snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SkeletonList(
                    kind: SkeletonKind.friend,
                    count: 5,
                  );
                }
                if (snapshot.hasError) {
                  final Object error = snapshot.error!;
                  return Center(
                    child: ErrorView(
                      message: error is ApiException
                          ? error.userMessage
                          : 'Không tải được danh sách bạn bè.',
                      onRetry: () => setState(() {
                        _future = _loadFriends();
                      }),
                    ),
                  );
                }
                final List<UserModel> friends =
                    snapshot.data ?? const <UserModel>[];
                if (friends.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      child: EmptyView(
                        message: 'Bạn chưa có bạn bè nào để thêm vào nhóm.\n'
                            'Hãy kết bạn trước khi tạo nhóm chat.',
                        icon: Icons.group_outlined,
                        actionLabel: 'Tìm bạn bè',
                        onAction: _openFriends,
                      ),
                    ),
                  );
                }
                final List<UserModel> candidates = _candidates(friends);
                if (candidates.isEmpty) {
                  return const Center(
                    child: Text('Không tìm thấy người bạn nào phù hợp.'),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  itemCount: candidates.length,
                  itemBuilder: (BuildContext context, int index) {
                    final UserModel user = candidates[index];
                    final bool selected = _selectedIds.contains(user.id);
                    return CheckboxListTile(
                      value: selected,
                      onChanged: (bool? value) => setState(() {
                        if (value == true) {
                          _selectedIds.add(user.id);
                        } else {
                          _selectedIds.remove(user.id);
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: AppButton(
                label: 'Tạo nhóm',
                icon: Icons.group_add_outlined,
                isLoading: _isCreating,
                onPressed: canCreate ? _create : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
