import 'package:flutter/material.dart';

import '../../models/admin_model.dart';
import '../../state/admin_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/formatters.dart';
import '../../widgets/feedback.dart';
import '../../widgets/surface_card.dart';
import 'admin_page_scaffold.dart';

/// Soạn và gửi thông báo hệ thống tới toàn bộ người dùng đang active.
class AnnouncementPage extends StatefulWidget {
  const AnnouncementPage({super.key, required this.controller});

  final AdminController controller;

  @override
  State<AnnouncementPage> createState() => _AnnouncementPageState();
}

class _AnnouncementPageState extends State<AnnouncementPage> {
  static const int maxLength = 500;

  final TextEditingController _messageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Hiển thị lịch sử thông báo đã gửi ngay khi mở màn.
    widget.controller.loadAnnouncements();
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String message = _messageController.text.trim();
    if (message.isEmpty) {
      showAppSnackBar(context, 'Hãy nhập nội dung thông báo.', isError: true);
      return;
    }
    if (message.length > maxLength) {
      showAppSnackBar(context, 'Nội dung tối đa $maxLength ký tự.',
          isError: true);
      return;
    }
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Gửi thông báo hệ thống',
      message:
          'Thông báo sau sẽ được gửi tới toàn bộ người dùng đang hoạt động:\n\n'
          '"$message"',
      confirmLabel: 'Gửi ngay',
    );
    if (!confirmed || !mounted) {
      return;
    }
    final AnnouncementResult result =
        await widget.controller.sendAnnouncement(message);
    if (!mounted) {
      return;
    }
    if (result.isSuccess) {
      _messageController.clear();
      setState(() {});
      showAppSnackBar(
        context,
        'Đã gửi thông báo tới ${result.created ?? 0} người dùng.',
      );
    } else {
      showAppSnackBar(context, result.error!, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final bool busy = widget.controller.announcementBusy;
        final bool hasText = _messageController.text.trim().isNotEmpty;
        return AdminPageScaffold(
          title: 'Thông báo hệ thống',
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            children: <Widget>[
              SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withAlpha(24),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.campaign_outlined,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Gửi thông báo tới mọi người',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Người dùng đang hoạt động sẽ nhận được thông báo SYSTEM '
                      'trong mục Thông báo. Nội dung tối đa $maxLength ký tự.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? AppColors.darkTextSecondary
                            : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _messageController,
                      enabled: !busy,
                      minLines: 4,
                      maxLines: 8,
                      maxLength: maxLength,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Nội dung thông báo',
                        hintText:
                            'Ví dụ: Konnexus sẽ bảo trì lúc 22:00 hôm nay.',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: <Widget>[
                        FilledButton.icon(
                          onPressed: busy || !hasText ? null : _send,
                          icon: busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send, size: 18),
                          label: Text(busy ? 'Đang gửi...' : 'Gửi thông báo'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _AnnouncementHistory(controller: widget.controller),
            ],
          ),
        );
      },
    );
  }
}

/// Lịch sử thông báo hệ thống đã gửi (mới nhất trước).
class _AnnouncementHistory extends StatelessWidget {
  const _AnnouncementHistory({required this.controller});

  final AdminController controller;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textMuted;
    final List<AdminAnnouncement> items = controller.announcements;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.history, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Lịch sử thông báo',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              if (controller.announcementsLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Text(
                  '${controller.announcementsTotal} thông báo',
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (controller.announcementsError != null)
            Text(
              controller.announcementsError!,
              style: const TextStyle(fontSize: 12, color: AppColors.danger),
            )
          else if (items.isEmpty && !controller.announcementsLoading)
            Text(
              'Chưa có thông báo hệ thống nào được gửi.',
              style: TextStyle(fontSize: 12.5, color: muted),
            )
          else
            ...items.map(
              (AdminAnnouncement item) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.campaign_outlined, size: 20),
                title: Text(
                  item.message,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
                subtitle: Text(
                  '${item.adminName} · ${item.recipients} người nhận · '
                  '${formatRelativeTime(item.createdAt)}',
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
