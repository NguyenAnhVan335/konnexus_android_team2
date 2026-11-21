import 'package:flutter/material.dart';

import '../../core/api/api_exception.dart';
import '../../core/di/app_scope.dart';
import '../../models/chat_model.dart';
import '../../navigation/app_arguments.dart';
import '../../navigation/app_routes.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_button.dart';
import '../../widgets/avatar_view.dart';
import '../../widgets/feedback.dart';
import '../../widgets/konexus_app_bar.dart';

/// Thông tin gọn của chat 1-1: avatar, tên, trạng thái online, lối tắt sang
/// trang cá nhân và cài đặt tắt thông báo/ghim hội thoại.
class ChatInfoPage extends StatelessWidget {
  const ChatInfoPage({super.key, required this.args});

  final ChatArgs args;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final controller = AppScope.of(context).messages;
    return Scaffold(
      appBar: const AppPageHeader(title: 'Thông tin đoạn chat'),
      body: ListenableBuilder(
        listenable: controller,
        builder: (BuildContext context, Widget? _) {
          final ChatThread thread =
              controller.threadById(args.thread.id) ?? args.thread;
          final String status = formatOnlineStatus(
            isOnline: thread.isOnline,
            lastSeen: thread.lastSeen,
          );
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color:
                      isDark ? AppColors.darkSurface : AppColors.surfaceMuted,
                  borderRadius: AppSpacing.cardRadius,
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: Column(
                  children: <Widget>[
                    AvatarView(
                      name: thread.participantName,
                      imageUrl: thread.avatarUrl,
                      size: 96,
                      showOnlineDot: true,
                      isOnline: thread.isOnline,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      thread.participantName,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      status,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: thread.isOnline
                            ? AppColors.success
                            : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                shape: const RoundedRectangleBorder(
                  borderRadius: AppSpacing.cardRadius,
                ),
                tileColor:
                    isDark ? AppColors.darkSurface : AppColors.surfaceMuted,
                leading: const Icon(Icons.person_outline),
                title: const Text('Xem trang cá nhân'),
                trailing: const Icon(Icons.chevron_right),
                onTap: thread.participantId.isEmpty
                    ? null
                    : () => Navigator.of(context).pushNamed(
                          AppRoutes.profile,
                          arguments: ProfileArgs(userId: thread.participantId),
                        ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                shape: const RoundedRectangleBorder(
                  borderRadius: AppSpacing.cardRadius,
                ),
                tileColor:
                    isDark ? AppColors.darkSurface : AppColors.surfaceMuted,
                secondary: const Icon(Icons.notifications_off_outlined),
                title: const Text('Tắt thông báo'),
                subtitle: const Text(
                    'Không hiện thông báo và không cộng vào badge tin nhắn'),
                value: thread.muted,
                onChanged: (bool value) async {
                  try {
                    await controller.updateThreadSettings(thread.id,
                        muted: value);
                  } on ApiException catch (error) {
                    if (context.mounted) {
                      showAppSnackBar(context, error.userMessage,
                          isError: true);
                    }
                  }
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                shape: const RoundedRectangleBorder(
                  borderRadius: AppSpacing.cardRadius,
                ),
                tileColor:
                    isDark ? AppColors.darkSurface : AppColors.surfaceMuted,
                secondary: const Icon(Icons.push_pin_outlined),
                title: const Text('Ghim hội thoại'),
                subtitle: const Text('Đưa hội thoại lên đầu danh sách'),
                value: thread.pinned,
                onChanged: (bool value) async {
                  try {
                    await controller.updateThreadSettings(thread.id,
                        pinned: value);
                  } on ApiException catch (error) {
                    if (context.mounted) {
                      showAppSnackBar(context, error.userMessage,
                          isError: true);
                    }
                  }
                },
              ),
              const SizedBox(height: 20),
              AppButton(
                label: 'Nhắn tin',
                icon: Icons.chat_bubble_outline,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          );
        },
      ),
    );
  }
}
