import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/admin_model.dart';
import '../../navigation/app_arguments.dart';
import '../../navigation/app_routes.dart';
import '../../state/admin_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/formatters.dart';
import '../../widgets/feedback.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface_card.dart';
import 'admin_page_scaffold.dart';

/// Kiểm duyệt bài viết: tìm kiếm, lọc đang hiển thị/đã gỡ, gỡ & khôi phục.
class AdminPostsPage extends StatefulWidget {
  const AdminPostsPage({super.key, required this.controller});

  final AdminController controller;

  @override
  State<AdminPostsPage> createState() => _AdminPostsPageState();
}

class _AdminPostsPageState extends State<AdminPostsPage> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _authorController = TextEditingController();
  Timer? _debounce;
  String _deleted = 'all';
  DateTime? _from;
  DateTime? _to;

  @override
  void initState() {
    super.initState();
    widget.controller.loadPosts(deleted: _deleted);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _authorController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      widget.controller.loadPosts(keyword: value.trim(), page: 0);
    });
  }

  void _onAuthorChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      widget.controller.loadPosts(author: value.trim(), page: 0);
    });
  }

  void _onFilterChanged(String? value) {
    final String next = value ?? 'all';
    if (next == _deleted) {
      return;
    }
    setState(() => _deleted = next);
    widget.controller.loadPosts(deleted: next, page: 0);
  }

  /// Chuỗi `yyyy-MM-dd` gửi backend (null = bỏ lọc ngày).
  String _dateParam(DateTime? value) {
    if (value == null) {
      return '';
    }
    final String month = value.month.toString().padLeft(2, '0');
    final String day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final DateTime now = DateTime.now();
    final DateTime initial = (isFrom ? _from : _to) ?? now;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(2020),
      lastDate: now,
      helpText: isFrom ? 'Chọn ngày bắt đầu' : 'Chọn ngày kết thúc',
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      if (isFrom) {
        _from = picked;
      } else {
        _to = picked;
      }
    });
    widget.controller.loadPosts(
      from: _dateParam(_from),
      to: _dateParam(_to),
      page: 0,
    );
  }

  void _clearDates() {
    setState(() {
      _from = null;
      _to = null;
    });
    widget.controller.loadPosts(from: '', to: '', page: 0);
  }

  Future<void> _openDetail(AdminPost post) async {
    // Bài đã gỡ không còn trong API chi tiết của người dùng
    // (GET /api/v1/posts/{id} lọc isDeleted = false) nên tránh mở trang lỗi.
    if (post.isDeleted) {
      showAppSnackBar(
        context,
        'Bài viết đã bị gỡ nên không mở được chi tiết. '
        'Dùng "Khôi phục" nếu cần xem lại nội dung.',
      );
      return;
    }
    await Navigator.of(context).pushNamed(
      AppRoutes.postDetail,
      arguments: PostDetailArgs(postId: post.id),
    );
  }

  Future<void> _removePost(AdminPost post) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Gỡ bài viết',
      message: 'Bài viết của "${post.authorName}" sẽ bị gỡ khỏi hệ thống '
          'và tác giả sẽ nhận thông báo. Tiếp tục?',
      confirmLabel: 'Gỡ bài',
      isDestructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final String? error = await widget.controller.deletePost(post);
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? 'Đã gỡ bài viết. Bài bị gỡ vẫn hiển thị ở bộ lọc "Đã gỡ".',
      isError: error != null,
    );
  }

  Future<void> _restorePost(AdminPost post) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Khôi phục bài viết',
      message:
          'Bài viết của "${post.authorName}" sẽ hiển thị lại với mọi người.',
      confirmLabel: 'Khôi phục',
    );
    if (!confirmed || !mounted) {
      return;
    }
    final String? error = await widget.controller.restorePost(post);
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? 'Đã khôi phục bài viết',
      isError: error != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AdminController controller = widget.controller;
        return AdminPageScaffold(
          title: 'Kiểm duyệt bài viết',
          actions: <Widget>[
            IconButton(
              tooltip: 'Làm mới',
              icon: const Icon(Icons.refresh),
              onPressed:
                  controller.postsLoading ? null : () => controller.loadPosts(),
            ),
          ],
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    SizedBox(
                      width: 300,
                      child: TextField(
                        controller: _searchController,
                        onChanged: _onSearchChanged,
                        decoration: InputDecoration(
                          hintText: 'Tìm theo nội dung hoặc tác giả...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Xoá tìm kiếm',
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () {
                                    _debounce?.cancel();
                                    _searchController.clear();
                                    controller.loadPosts(keyword: '', page: 0);
                                    setState(() {});
                                  },
                                ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: _authorController,
                        onChanged: _onAuthorChanged,
                        decoration: const InputDecoration(
                          hintText: 'Lọc theo tác giả...',
                          prefixIcon: Icon(Icons.person_search_outlined),
                          isDense: true,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _pickDate(isFrom: true),
                      icon: const Icon(Icons.event, size: 18),
                      label:
                          Text(_from == null ? 'Từ ngày' : formatDate(_from)),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _pickDate(isFrom: false),
                      icon: const Icon(Icons.event_available, size: 18),
                      label: Text(_to == null ? 'Đến ngày' : formatDate(_to)),
                    ),
                    if (_from != null || _to != null)
                      IconButton(
                        tooltip: 'Bỏ lọc ngày',
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: _clearDates,
                      ),
                    DropdownButton<String>(
                      value: _deleted,
                      onChanged: _onFilterChanged,
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem<String>(
                          value: 'all',
                          child: Text('Tất cả bài viết'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'false',
                          child: Text('Đang hiển thị'),
                        ),
                        DropdownMenuItem<String>(
                          value: 'true',
                          child: Text('Đã gỡ'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(child: _buildBody(controller)),
              _PostsPager(controller: controller),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody(AdminController controller) {
    if (controller.postsLoading && controller.posts.isEmpty) {
      return const LoadingView(message: 'Đang tải bài viết...');
    }
    if (controller.postsError != null && controller.posts.isEmpty) {
      return ErrorView(
        message: controller.postsError!,
        onRetry: () => controller.loadPosts(),
      );
    }
    if (controller.posts.isEmpty) {
      return const EmptyView(
        message: 'Không có bài viết nào phù hợp bộ lọc.',
        icon: Icons.article_outlined,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      itemCount: controller.posts.length,
      itemBuilder: (BuildContext context, int index) {
        final AdminPost post = controller.posts[index];
        return _AdminPostTile(
          post: post,
          busy: controller.postMutationBusy,
          onOpen: () => _openDetail(post),
          onRemove: () => _removePost(post),
          onRestore: () => _restorePost(post),
        );
      },
    );
  }
}

/// Một dòng bài viết trong bảng kiểm duyệt.
class _AdminPostTile extends StatelessWidget {
  const _AdminPostTile({
    required this.post,
    required this.busy,
    required this.onOpen,
    required this.onRemove,
    required this.onRestore,
  });

  final AdminPost post;
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onRemove;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final Color stateColor =
        post.isDeleted ? AppColors.danger : AppColors.success;
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      onTap: onOpen,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: stateColor.withAlpha(28),
              borderRadius: AppSpacing.fieldRadius,
            ),
            child: Icon(
              post.isDeleted ? Icons.delete_forever : Icons.article_outlined,
              size: 18,
              color: stateColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  post.displayContent,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, height: 1.4),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      post.authorName,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: secondary,
                      ),
                    ),
                    Text(
                      formatRelativeTime(post.createdAt),
                      style: TextStyle(fontSize: 11.5, color: secondary),
                    ),
                    Text(
                      '${post.reactionCount} cảm xúc · '
                      '${post.commentCount} bình luận',
                      style: TextStyle(fontSize: 11.5, color: secondary),
                    ),
                    _StateBadge(
                      label: post.isDeleted ? 'Đã gỡ' : 'Đang hiển thị',
                      color: stateColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (post.isDeleted)
            TextButton.icon(
              onPressed: busy ? null : onRestore,
              icon: const Icon(Icons.restore, size: 17),
              label: const Text('Khôi phục'),
            )
          else
            TextButton.icon(
              onPressed: busy ? null : onRemove,
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              icon: const Icon(Icons.delete_outline, size: 17),
              label: const Text('Gỡ bài'),
            ),
        ],
      ),
    );
  }
}

/// Huy hiệu trạng thái nhỏ của bài viết.
class _StateBadge extends StatelessWidget {
  const _StateBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: AppSpacing.pillRadius,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// Thanh chuyển trang của bảng bài viết.
class _PostsPager extends StatelessWidget {
  const _PostsPager({required this.controller});

  final AdminController controller;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final int totalPages =
        controller.postsTotalPages <= 0 ? 1 : controller.postsTotalPages;
    final bool canPrev = controller.postsPage > 0;
    final bool canNext = controller.postsPage + 1 < totalPages;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          Text(
            'Trang ${controller.postsPage + 1}/$totalPages · '
            '${controller.postsTotal} bài viết',
            style: TextStyle(
              fontSize: 12.5,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton(
            tooltip: 'Trang trước',
            icon: const Icon(Icons.chevron_left),
            onPressed: canPrev
                ? () => controller.loadPosts(page: controller.postsPage - 1)
                : null,
          ),
          IconButton(
            tooltip: 'Trang sau',
            icon: const Icon(Icons.chevron_right),
            onPressed: canNext
                ? () => controller.loadPosts(page: controller.postsPage + 1)
                : null,
          ),
        ],
      ),
    );
  }
}
