import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/di/app_scope.dart';
import '../../models/chat_model.dart';
import '../../models/friendship_model.dart';
import '../../models/post_model.dart';
import '../../models/user_model.dart';
import '../../navigation/app_arguments.dart';
import '../../navigation/app_routes.dart';
import '../../services/block_service.dart';
import '../../state/messages_controller.dart';
import '../../state/profile_controller.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_button.dart';
import '../../widgets/feedback.dart';
import '../../widgets/konexus_app_bar.dart';
import '../../widgets/post_card.dart';
import '../../widgets/reaction_picker.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface_card.dart';
import '../../utils/share_utils.dart';
import 'widgets/profile_action_panel.dart';
import 'widgets/profile_summary.dart';

/// Trang cá nhân: dùng cho chính mình (tab Cá nhân) hoặc người dùng khác
/// (điều hướng kèm [ProfileArgs]).
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.userId});

  /// `null` nghĩa là trang cá nhân của người đang đăng nhập.
  final String? userId;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  ProfileController? _controller;
  MessagesController? _messages;
  bool _initialized = false;
  int _tabIndex = 0;
  bool _isBlocked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final services = AppScope.of(context);
    final String userId = widget.userId ?? services.session.userId ?? '';
    _controller = ProfileController(
      userId: userId,
      userService: services.userService,
      friendshipService: services.friendshipService,
      postService: services.postService,
      interactionService: services.interactionService,
      directory: services.usersDirectory,
      session: services.session,
    );
    _messages = services.messages;
    _controller!.load();
    if (userId.isNotEmpty && userId != services.session.userId) {
      unawaited(_loadBlockState(userId));
    }
  }

  /// Kiểm tra người dùng đang xem có nằm trong danh sách chặn của mình không.
  Future<void> _loadBlockState(String userId) async {
    try {
      final List<BlockedUser> blocked =
          await AppScope.of(context).blockService.fetchBlocked();
      if (mounted) {
        setState(() =>
            _isBlocked = blocked.any((BlockedUser user) => user.id == userId));
      }
    } on ApiException {
      // Không chặn được việc xem trang cá nhân nếu API danh sách chặn lỗi.
    }
  }

  /// Chặn hoặc bỏ chặn người dùng; chặn cũng hủy kết bạn ở backend.
  Future<void> _toggleBlock(UserModel user) async {
    if (!_isBlocked) {
      final bool confirmed = await showConfirmDialog(
        context,
        title: 'Chặn người dùng',
        message:
            'Chặn ${user.displayName}? Hai người sẽ không nhắn tin, không thấy bài viết của nhau và quan hệ bạn bè sẽ bị hủy.',
        confirmLabel: 'Chặn',
        isDestructive: true,
      );
      if (!confirmed || !mounted) {
        return;
      }
    }
    final bool next = !_isBlocked;
    try {
      if (next) {
        await AppScope.of(context).blockService.block(user.id);
      } else {
        await AppScope.of(context).blockService.unblock(user.id);
      }
      if (mounted) {
        setState(() => _isBlocked = next);
        showAppSnackBar(
          context,
          next ? 'Đã chặn người dùng' : 'Đã bỏ chặn người dùng',
        );
        await _controller?.load();
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _runAction(
      Future<void> Function() action, String success) async {
    try {
      await action();
      if (mounted) {
        showAppSnackBar(context, success);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    }
  }

  Future<void> _pickReaction(
      ProfileController controller, PostModel post) async {
    final String? type = await showReactionPicker(
      context,
      currentType: post.myReaction,
    );
    if (type == null || !mounted) {
      return;
    }
    try {
      await controller.toggleLike(post, type);
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    }
  }

  Future<void> _openDetail(PostModel post) async {
    await Navigator.of(context).pushNamed(
      AppRoutes.postDetail,
      arguments: PostDetailArgs(postId: post.id, initialPost: post),
    );
    if (mounted) {
      await _controller?.refreshPosts();
    }
  }

  Future<void> _openComposer([PostModel? post]) async {
    final Object? result = await Navigator.of(context).pushNamed(
      AppRoutes.postComposer,
      arguments: PostComposerArgs(post: post),
    );
    if (!mounted || result is! PostModel) {
      return;
    }
    await _controller?.refreshPosts();
    if (!mounted) {
      return;
    }
    showAppSnackBar(
        context, post == null ? 'Đã đăng bài viết' : 'Đã cập nhật bài viết');
  }

  Future<void> _deletePost(ProfileController controller, PostModel post) async {
    final bool isOwner = post.author.id == AppScope.of(context).session.userId;
    final bool confirmed = await showConfirmDialog(
      context,
      title: isOwner ? 'Xoá bài viết' : 'Gỡ bài viết',
      message: isOwner
          ? 'Bài viết sẽ bị xoá mềm trên máy chủ. Bạn chắc chắn?'
          : 'Bài viết của "${post.author.displayName}" sẽ bị gỡ khỏi hệ thống '
              'và tác giả sẽ nhận thông báo. Bạn chắc chắn?',
      confirmLabel: isOwner ? 'Xoá' : 'Gỡ bài',
      isDestructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    try {
      await controller.deletePost(post.id);
      if (mounted) {
        showAppSnackBar(
            context, isOwner ? 'Đã xoá bài viết' : 'Đã gỡ bài viết');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    }
  }

  Future<void> _shareProfile(UserModel user) async {
    try {
      await shareUser(user);
    } catch (_) {
      // Bỏ qua khi không có app nhận share.
    }
  }

  Future<void> _sharePost(PostModel post) async {
    try {
      await sharePost(post);
    } catch (_) {
      // Bỏ qua khi không có app nhận share.
    }
  }

  Future<void> _openChat(UserModel user) async {
    final MessagesController? messages = _messages;
    if (messages == null) {
      return;
    }
    try {
      final ChatThread thread = await messages.ensureDirect(
        userId: user.id,
        name: user.displayName,
        avatarUrl: user.avatarUrl,
      );
      if (!mounted) {
        return;
      }
      await Navigator.of(context)
          .pushNamed(AppRoutes.chat, arguments: ChatArgs(thread: thread));
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    }
  }

  Widget _relationshipButton(ProfileController controller) {
    if (controller.isBusy) {
      return const AppButton(label: 'Đang xử lý...', isLoading: true);
    }
    final RelationshipStatus status =
        controller.relationship?.status ?? RelationshipStatus.none;
    switch (status) {
      case RelationshipStatus.none:
        return AppButton(
          label: 'Thêm bạn bè',
          icon: Icons.person_add_alt_1_outlined,
          onPressed: () => _runAction(
            controller.sendFriendRequest,
            'Đã gửi lời mời kết bạn',
          ),
        );
      case RelationshipStatus.requestSent:
        return AppButton(
          label: 'Huỷ lời mời',
          icon: Icons.close,
          variant: AppButtonVariant.outlined,
          onPressed: () => _runAction(
            controller.cancelFriendRequest,
            'Đã huỷ lời mời kết bạn',
          ),
        );
      case RelationshipStatus.requestReceived:
        return AppButton(
          label: 'Chấp nhận lời mời',
          icon: Icons.check,
          onPressed: () => _runAction(
            controller.acceptFriendRequest,
            'Đã chấp nhận lời mời kết bạn',
          ),
        );
      case RelationshipStatus.friends:
        return AppButton(
          label: 'Bỏ kết bạn',
          icon: Icons.person_remove_outlined,
          variant: AppButtonVariant.outlined,
          onPressed: () => _runAction(controller.unfriend, 'Đã bỏ kết bạn'),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ProfileController? controller = _controller;
    if (controller == null) {
      return const Scaffold(body: LoadingView());
    }
    final bool isOwn = controller.isOwnProfile;
    // Quản trị viên được gỡ bài của người khác (backend ghi audit + báo tác giả).
    final bool canModerate = isOwn || AppScope.of(context).session.isAdmin;
    final PreferredSizeWidget appBar = isOwn
        ? const KonexusAppBar(showAvatar: false)
        : const AppPageHeader(title: 'Trang cá nhân');
    return Scaffold(
      appBar: appBar,
      body: ListenableBuilder(
        listenable:
            Listenable.merge(<Listenable>[controller, controller.posts]),
        builder: (BuildContext context, Widget? _) {
          if (controller.isLoading && controller.user == null) {
            return const SkeletonList(
              kind: SkeletonKind.post,
              count: 2,
              padding: EdgeInsets.fromLTRB(16, 16, 16, 20),
            );
          }
          if (controller.error != null && controller.user == null) {
            return RefreshIndicator(
              color: Theme.of(context).colorScheme.primary,
              onRefresh: controller.load,
              child: ListView(
                children: <Widget>[
                  const SizedBox(height: 40),
                  ErrorView(
                      message: controller.error!, onRetry: controller.load),
                ],
              ),
            );
          }
          final UserModel? user = controller.user;
          if (user == null) {
            return const EmptyView(message: 'Không tìm thấy người dùng này.');
          }
          return RefreshIndicator(
            color: Theme.of(context).colorScheme.primary,
            onRefresh: controller.load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: <Widget>[
                ProfileSummary(
                  user: user,
                  isOwn: isOwn,
                  postCount: controller.posts.totalElements,
                  friendCount: controller.friendCount,
                  address: user.address ??
                      (isOwn ? AppScope.of(context).session.address : null),
                  relationship: controller.relationship,
                ),
                const SizedBox(height: 12),
                ProfileActionPanel(
                  isOwn: isOwn,
                  relationshipButton: _relationshipButton(controller),
                  onEdit: () =>
                      Navigator.of(context).pushNamed(AppRoutes.editProfile),
                  onSettings: () =>
                      Navigator.of(context).pushNamed(AppRoutes.settings),
                  onCreatePost: () => _openComposer(),
                  onShare: () => _shareProfile(user),
                  onMessage: () => _openChat(user),
                ),
                if (!isOwn) ...<Widget>[
                  const SizedBox(height: 8),
                  AppButton(
                    label:
                        _isBlocked ? 'Bỏ chặn người dùng' : 'Chặn người dùng',
                    icon: _isBlocked ? Icons.lock_open : Icons.block,
                    variant: AppButtonVariant.outlined,
                    onPressed: () => _toggleBlock(user),
                  ),
                ],
                if (controller.relationshipWarning != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    controller.relationshipWarning!,
                    style:
                        const TextStyle(fontSize: 11, color: AppColors.warning),
                  ),
                ],
                const SizedBox(height: 14),
                _ProfileTabs(
                  index: _tabIndex,
                  onChanged: (int value) => setState(() => _tabIndex = value),
                ),
                const SizedBox(height: 14),
                if (_tabIndex == 0) ...<Widget>[
                  SectionHeading(
                      title: 'Bài viết (${controller.posts.totalElements})'),
                  if (controller.posts.isLoading && controller.posts.isEmpty)
                    const SkeletonList(
                      kind: SkeletonKind.post,
                      count: 2,
                      padding: EdgeInsets.zero,
                    )
                  else if (controller.posts.error != null &&
                      controller.posts.isEmpty)
                    ErrorView(
                      message: controller.posts.error!,
                      onRetry: controller.refreshPosts,
                    )
                  else if (controller.posts.isEmpty)
                    EmptyView(
                      message: isOwn
                          ? 'Bạn chưa có bài viết nào.'
                          : '${user.displayName} chưa có bài viết nào.',
                      icon: Icons.article_outlined,
                      actionLabel: isOwn ? 'Tạo bài viết' : null,
                      onAction: isOwn ? () => _openComposer() : null,
                    )
                  else
                    for (final PostModel post in controller.posts.items)
                      PostCard(
                        post: post,
                        onTap: () => _openDetail(post),
                        onLike: () => _pickReaction(controller, post),
                        onComment: () => _openDetail(post),
                        onShare: () => _sharePost(post),
                        onEdit: isOwn ? () => _openComposer(post) : null,
                        onDelete: canModerate
                            ? () => _deletePost(controller, post)
                            : null,
                      ),
                  if (controller.posts.isLoading &&
                      controller.posts.items.isNotEmpty)
                    const LoadingView(message: 'Đang tải thêm...'),
                ] else
                  _AboutTab(
                    user: user,
                    isOwn: isOwn,
                    address: user.address ??
                        (isOwn ? AppScope.of(context).session.address : null),
                    relationship: controller.relationship,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Tab "Bài viết" / "Giới thiệu" dạng segmented pill.
class _ProfileTabs extends StatelessWidget {
  const _ProfileTabs({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const List<String> _labels = <String>['Bài viết', 'Giới thiệu'];

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primary = Theme.of(context).colorScheme.primary;
    final Color fill = isDark ? AppColors.darkSurface : AppColors.surfaceMuted;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: <Widget>[
          for (int item = 0; item < _labels.length; item++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(item),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: index == item
                        ? (isDark ? primary.withAlpha(70) : AppColors.white)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: index == item && !isDark
                        ? const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x140E526D),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : const <BoxShadow>[],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _labels[item],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          index == item ? FontWeight.w700 : FontWeight.w500,
                      color: index == item ? primary : muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tab giới thiệu: bảng thông tin cá nhân dạng hàng có icon.
class _AboutTab extends StatelessWidget {
  const _AboutTab({
    required this.user,
    required this.isOwn,
    this.address,
    this.relationship,
  });

  final UserModel user;
  final bool isOwn;
  final String? address;
  final RelationshipModel? relationship;

  @override
  Widget build(BuildContext context) {
    final String note = (user.note ?? '').trim();
    final String email = (user.email ?? '').trim();
    final String gender = (user.gender ?? '').trim();
    final String? place = address?.trim();
    final List<Widget> rows = <Widget>[
      _InfoRow(
        icon: Icons.alternate_email,
        label: 'Tên đăng nhập',
        value: user.username.trim().isEmpty ? '—' : user.username.trim(),
      ),
      if (isOwn && email.isNotEmpty)
        _InfoRow(icon: Icons.mail_outline, label: 'Email', value: email),
      _InfoRow(
        icon: Icons.notes_outlined,
        label: 'Giới thiệu',
        value: note.isEmpty ? 'Chưa cập nhật' : note,
      ),
      if (gender.isNotEmpty)
        _InfoRow(icon: Icons.wc_outlined, label: 'Giới tính', value: gender),
      if (user.birthday != null)
        _InfoRow(
          icon: Icons.cake_outlined,
          label: 'Ngày sinh',
          value: formatDate(user.birthday!),
        ),
      if (place != null && place.isNotEmpty)
        _InfoRow(icon: Icons.place_outlined, label: 'Địa chỉ', value: place),
      if (relationship != null)
        _InfoRow(
          icon: Icons.people_outline,
          label: 'Quan hệ',
          value: relationship!.status.label,
        ),
      if (user.createdAt != null)
        _InfoRow(
          icon: Icons.event_available_outlined,
          label: 'Tham gia',
          value: formatDate(user.createdAt!),
        ),
    ];
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeading(title: 'Giới thiệu'),
          for (int index = 0; index < rows.length; index++) ...<Widget>[
            rows[index],
            if (index != rows.length - 1)
              Divider(height: 14, color: Theme.of(context).dividerColor),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primary = Theme.of(context).colorScheme.primary;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: primary.withAlpha(isDark ? 60 : 20),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 16, color: primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: const TextStyle(fontSize: 13.5, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
