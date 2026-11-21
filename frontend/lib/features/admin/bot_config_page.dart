import 'package:flutter/material.dart';

import '../../models/admin_model.dart';
import '../../state/admin_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/formatters.dart';
import '../../widgets/feedback.dart';
import '../../widgets/state_views.dart';
import '../../widgets/surface_card.dart';
import 'admin_page_scaffold.dart';

/// Màn "Cấu hình Charles": prompt hệ thống, model và giới hạn lượt/giờ.
class BotConfigPage extends StatefulWidget {
  const BotConfigPage({super.key, required this.controller});

  final AdminController controller;

  @override
  State<BotConfigPage> createState() => _BotConfigPageState();
}

class _BotConfigPageState extends State<BotConfigPage> {
  static const int maxPromptLength = 4000;

  final TextEditingController _prompt = TextEditingController();
  final TextEditingController _model = TextEditingController();
  final TextEditingController _limit = TextEditingController();
  bool _fieldsReady = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _prompt.dispose();
    _model.dispose();
    _limit.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await widget.controller.loadBotConfig();
    if (!mounted) {
      return;
    }
    _syncFields();
  }

  void _syncFields() {
    final BotConfig? config = widget.controller.botConfig;
    if (config == null) {
      return;
    }
    _prompt.text = config.systemPrompt;
    _model.text = config.model;
    _limit.text = '${config.maxRepliesPerUserPerHour}';
    setState(() => _fieldsReady = true);
  }

  Future<void> _save() async {
    final String prompt = _prompt.text.trim();
    if (prompt.isEmpty) {
      showAppSnackBar(context, 'Prompt hệ thống không được để trống.',
          isError: true);
      return;
    }
    if (prompt.length > maxPromptLength) {
      showAppSnackBar(context, 'Prompt tối đa $maxPromptLength ký tự.',
          isError: true);
      return;
    }
    final int? limit = int.tryParse(_limit.text.trim());
    if (limit == null || limit < 0) {
      showAppSnackBar(context, 'Giới hạn/giờ phải là số từ 0 trở lên.',
          isError: true);
      return;
    }
    final String model = _model.text.trim().isEmpty
        ? (widget.controller.botConfig?.defaultModel ?? '')
        : _model.text.trim();
    final String? error = await widget.controller.saveBotConfig(
      systemPrompt: prompt,
      model: model,
      maxRepliesPerUserPerHour: limit,
    );
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? 'Đã lưu cấu hình Charles',
      isError: error != null,
    );
    if (error == null) {
      _syncFields();
    }
  }

  Future<void> _restoreDefaults() async {
    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Khôi phục mặc định',
      message: 'Prompt, model và giới hạn/giờ sẽ trở về giá trị mặc định của '
          'ứng dụng. Tiếp tục?',
      confirmLabel: 'Khôi phục',
    );
    if (!confirmed || !mounted) {
      return;
    }
    final String? error = await widget.controller.restoreBotDefaults();
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? 'Đã khôi phục cấu hình mặc định',
      isError: error != null,
    );
    if (error == null) {
      _syncFields();
    }
  }

  Future<void> _checkHealth() async {
    final String? error = await widget.controller.checkBotHealth();
    if (!mounted) {
      return;
    }
    if (error != null) {
      showAppSnackBar(context, error, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AdminController controller = widget.controller;
        final BotConfig? config = controller.botConfig;
        if (config == null) {
          return AdminPageScaffold(
            title: 'Cấu hình Charles',
            child: controller.botConfigError != null
                ? ErrorView(
                    message: controller.botConfigError!,
                    onRetry: _load,
                  )
                : const LoadingView(),
          );
        }
        if (!_fieldsReady) {
          return const AdminPageScaffold(
            title: 'Cấu hình Charles',
            child: LoadingView(),
          );
        }
        return AdminPageScaffold(
          title: 'Cấu hình Charles',
          actions: <Widget>[
            IconButton(
              tooltip: 'Tải lại cấu hình',
              icon: const Icon(Icons.refresh),
              onPressed: controller.botConfigSaving
                  ? null
                  : () async {
                      await controller.loadBotConfig(force: true);
                      if (mounted) {
                        _syncFields();
                      }
                    },
            ),
          ],
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            children: <Widget>[
              _ConfigFormCard(
                prompt: _prompt,
                model: _model,
                limit: _limit,
                config: config,
                saving: controller.botConfigSaving,
                checking: controller.botHealthChecking,
                error: controller.botConfigError,
                onChanged: () => setState(() {}),
                onSave: _save,
                onRestoreDefaults: _restoreDefaults,
                onCheckHealth: _checkHealth,
              ),
              const SizedBox(height: AppSpacing.lg),
              _HealthCard(health: controller.botHealth),
            ],
          ),
        );
      },
    );
  }
}

/// Form sửa prompt/model/giới hạn của Charles.
class _ConfigFormCard extends StatelessWidget {
  const _ConfigFormCard({
    required this.prompt,
    required this.model,
    required this.limit,
    required this.config,
    required this.saving,
    required this.checking,
    required this.error,
    required this.onChanged,
    required this.onSave,
    required this.onRestoreDefaults,
    required this.onCheckHealth,
  });

  final TextEditingController prompt;
  final TextEditingController model;
  final TextEditingController limit;
  final BotConfig config;
  final bool saving;
  final bool checking;
  final String? error;
  final VoidCallback onChanged;
  final VoidCallback onSave;
  final VoidCallback onRestoreDefaults;
  final VoidCallback onCheckHealth;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _SectionTitle(
            icon: Icons.smart_toy_outlined,
            title: 'Prompt hệ thống',
            subtitle: 'Charles dùng prompt này cho cả trả lời và tóm tắt hội '
                'thoại. Tối đa 4000 ký tự.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: prompt,
            enabled: !saving,
            minLines: 6,
            maxLines: 12,
            maxLength: 4000,
            onChanged: (_) => onChanged(),
            decoration: const InputDecoration(
              labelText: 'Nội dung prompt',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${prompt.text.length}/4000 ký tự',
              style: const TextStyle(fontSize: 11.5),
            ),
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final Widget modelField = TextField(
                controller: model,
                enabled: !saving,
                decoration: const InputDecoration(
                  labelText: 'Model',
                  helperText: 'Đổi model cần khởi động lại backend.',
                  border: OutlineInputBorder(),
                ),
              );
              final Widget limitField = TextField(
                controller: limit,
                enabled: !saving,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Giới hạn lượt/giờ',
                  helperText: '0 = không giới hạn',
                  border: OutlineInputBorder(),
                ),
              );
              if (constraints.maxWidth < 520) {
                return Column(
                  children: <Widget>[
                    modelField,
                    const SizedBox(height: 12),
                    limitField,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(flex: 3, child: modelField),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: limitField),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          if (config.modelRestartRequired)
            const Text(
              'Lưu ý: model mới chỉ áp dụng sau khi khởi động lại backend '
              '(LangChain4j đọc model lúc khởi động).',
              style: TextStyle(fontSize: 12, color: AppColors.warning),
            ),
          if (error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              error!,
              style: const TextStyle(fontSize: 12, color: AppColors.danger),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              FilledButton.icon(
                onPressed: saving ? null : onSave,
                icon: saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.save_outlined, size: 18),
                label: Text(saving ? 'Đang lưu...' : 'Lưu cấu hình'),
              ),
              OutlinedButton.icon(
                onPressed: saving ? null : onRestoreDefaults,
                icon: const Icon(Icons.restore, size: 18),
                label: const Text('Khôi phục mặc định'),
              ),
              OutlinedButton.icon(
                onPressed: checking ? null : onCheckHealth,
                icon: checking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.network_check, size: 18),
                label: Text(checking ? 'Đang kiểm tra...' : 'Kiểm tra'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tiêu đề nhỏ có icon trong các thẻ cấu hình.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: AppColors.primary.withAlpha(24),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: const TextStyle(
                    fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Kết quả `/api/admin/bot/health` (không hiển thị API key).
class _HealthCard extends StatelessWidget {
  const _HealthCard({required this.health});

  final BotHealth? health;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textMuted;
    final BotHealth? value = health;
    final Color statusColor = value == null
        ? AppColors.textMuted
        : (value.isOk
            ? AppColors.success
            : (value.status == 'DISABLED'
                ? AppColors.textMuted
                : AppColors.warning));
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _SectionTitle(
            icon: Icons.monitor_heart_outlined,
            title: 'Kiểm tra kết nối',
            subtitle: 'Gọi /bot/health để xem Charles có sẵn sàng không. '
                'Backend chỉ trả việc đã cấu hình API key hay chưa.',
          ),
          const SizedBox(height: 12),
          if (value == null)
            Text(
              'Chưa kiểm tra. Bấm nút "Kiểm tra" phía trên.',
              style: TextStyle(fontSize: 12.5, color: muted),
            )
          else ...<Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  value.status,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    value.message,
                    style: TextStyle(fontSize: 12.5, color: muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Model: ${value.model.isEmpty ? '—' : value.model} · '
              'API key: ${value.apiKeyConfigured ? 'đã cấu hình' : 'chưa cấu hình'}',
              style: TextStyle(fontSize: 12, color: muted),
            ),
            const SizedBox(height: 4),
            Text(
              'Kiểm tra lúc: ${formatRelativeTime(value.checkedAt)}',
              style: TextStyle(fontSize: 11.5, color: muted),
            ),
          ],
        ],
      ),
    );
  }
}
