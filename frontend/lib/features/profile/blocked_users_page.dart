import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/di/app_scope.dart';
import '../../navigation/app_arguments.dart';
import '../../navigation/app_routes.dart';
import '../../services/block_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/avatar_view.dart';
import '../../widgets/feedback.dart';
import '../../widgets/konexus_app_bar.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface_card.dart';

/// Danh sách người dùng đã chặn, có nút bỏ chặn.
class BlockedUsersPage extends StatefulWidget {
  const BlockedUsersPage({super.key});

  @override
  State<BlockedUsersPage> createState() => _BlockedUsersPageState();
}

class _BlockedUsersPageState extends State<BlockedUsersPage> {
  BlockService? _service;
  List<BlockedUser> _users = <BlockedUser>[];
  bool _isLoading = true;
  String? _error;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    _service = AppScope.of(context).blockService;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final List<BlockedUser> users = await _service!.fetchBlocked();
      if (mounted) {
        setState(() => _users = users);
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.userMessage);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _unblock(BlockedUser user) async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Bỏ chặn',
      message: 'Bạn có chắc muốn bỏ chặn ${user.displayName}?',
      confirmLabel: 'Bỏ chặn',
    );
    if (!confirmed || !mounted) {
      return;
    }
    try {
      await _service!.unblock(user.id);
      if (mounted) {
        setState(() => _users =
            _users.where((BlockedUser item) => item.id != user.id).toList());
        showAppSnackBar(context, 'Đã bỏ chặn ${user.displayName}');
      }
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, error.userMessage, isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppPageHeader(title: 'Người dùng đã chặn'),
      body: RefreshIndicator(
        color: Theme.of(context).colorScheme.primary,
        onRefresh: _load,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const LoadingView();
    }
    if (_error != null) {
      return ListView(
        children: <Widget>[
          const SizedBox(height: 40),
          ErrorView(message: _error!, onRetry: _load),
        ],
      );
    }
    if (_users.isEmpty) {
      return ListView(
        children: const <Widget>[
          SizedBox(height: 60),
          EmptyView(
            message: 'Bạn chưa chặn người dùng nào.',
            icon: Icons.block_outlined,
          ),
        ],
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      itemCount: _users.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (BuildContext context, int index) {
        final BlockedUser user = _users[index];
        return SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: <Widget>[
              AvatarView(
                  name: user.displayName, imageUrl: user.avatarUrl, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: () => _unblock(user),
                child: const Text('Bỏ chặn',
                    style: TextStyle(color: AppColors.danger)),
              ),
              IconButton(
                tooltip: 'Xem trang cá nhân',
                icon: const Icon(Icons.chevron_right),
                onPressed: () => Navigator.of(context).pushNamed(
                  AppRoutes.profile,
                  arguments: ProfileArgs(userId: user.id),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
