import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/di/app_scope.dart';
import '../../models/post_model.dart';
import '../../navigation/app_arguments.dart';
import '../../navigation/app_routes.dart';
import '../../state/paged_posts_controller.dart';
import '../../utils/share_utils.dart';
import '../../widgets/feedback.dart';
import '../../widgets/konexus_app_bar.dart';
import '../../widgets/post_card.dart';
import '../../widgets/reaction_picker.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/state_views.dart';

/// Danh sách bài viết người dùng đã lưu (bookmark).
class SavedPostsPage extends StatefulWidget {
  const SavedPostsPage({super.key});

  @override
  State<SavedPostsPage> createState() => _SavedPostsPageState();
}

class _SavedPostsPageState extends State<SavedPostsPage> {
  final ScrollController _scrollController = ScrollController();
  BookmarkedPostsController? _controller;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final services = AppScope.of(context);
    _controller = BookmarkedPostsController(
      postService: services.postService,
      interactionService: services.interactionService,
      session: services.session,
    );
    _scrollController.addListener(_onScroll);
    _controller!.refresh();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _controller?.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final ScrollPosition position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 120) {
      _controller?.loadMore();
    }
  }

  Future<void> _pickReaction(PostModel post) async {
    final String? type = await showReactionPicker(
      context,
      currentType: post.myReaction,
    );
    if (type == null || !mounted) {
      return;
    }
    try {
      await _controller?.toggleLike(post, type);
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
      await _controller?.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final BookmarkedPostsController? controller = _controller;
    if (controller == null) {
      return const Scaffold(body: LoadingView());
    }
    return Scaffold(
      appBar: const AppPageHeader(title: 'Bài viết đã lưu'),
      body: ListenableBuilder(
        listenable: controller,
        builder: (BuildContext context, Widget? _) {
          if (controller.isLoading && controller.isEmpty) {
            return const SkeletonList(
              kind: SkeletonKind.post,
              count: 2,
              padding: EdgeInsets.fromLTRB(16, 16, 16, 20),
            );
          }
          if (controller.error != null && controller.isEmpty) {
            return ErrorView(
              message: controller.error!,
              onRetry: controller.refresh,
            );
          }
          if (controller.isEmpty) {
            return const EmptyView(
              message:
                  'Chưa có bài viết nào được lưu. Bấm biểu tượng dấu trang trên bài viết để lưu.',
              icon: Icons.bookmark_border,
            );
          }
          return RefreshIndicator(
            color: Theme.of(context).colorScheme.primary,
            onRefresh: controller.refresh,
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: controller.items.length + (controller.hasMore ? 1 : 0),
              itemBuilder: (BuildContext context, int index) {
                if (index >= controller.items.length) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                }
                final PostModel post = controller.items[index];
                return PostCard(
                  post: post,
                  onTap: () => _openDetail(post),
                  onLike: () => _pickReaction(post),
                  onComment: () => _openDetail(post),
                  onShare: () => sharePost(post),
                  onAuthorTap: post.author.id.isEmpty
                      ? null
                      : () => Navigator.of(context).pushNamed(
                            AppRoutes.profile,
                            arguments: ProfileArgs(userId: post.author.id),
                          ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
