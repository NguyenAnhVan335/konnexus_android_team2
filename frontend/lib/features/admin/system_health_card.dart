import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/admin_model.dart';
import '../../state/admin_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/surface_card.dart';

/// Thẻ "Sức khỏe hệ thống" trên dashboard, tự làm mới mỗi 15 giây.
class SystemHealthCard extends StatefulWidget {
  const SystemHealthCard({super.key, required this.controller});

  final AdminController controller;

  @override
  State<SystemHealthCard> createState() => _SystemHealthCardState();
}

class _SystemHealthCardState extends State<SystemHealthCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.controller.loadSystemHealth();
    _timer = Timer.periodic(const Duration(seconds: 15), (Timer _) {
      widget.controller.loadSystemHealth(silent: true);
    });
  }

  @override
  void dispose() {
    // Hủy timer khi rời dashboard để không gọi API nền ngoài màn hình.
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AdminController controller = widget.controller;
        final SystemHealth? health = controller.health;
        final bool isDark = Theme.of(context).brightness == Brightness.dark;
        final Color muted =
            isDark ? AppColors.darkTextSecondary : AppColors.textMuted;

        return SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Icon(Icons.monitor_heart_outlined,
                      size: 20, color: AppColors.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Sức khỏe hệ thống',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (controller.healthLoading)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Text(
                      'tự làm mới 15s',
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  IconButton(
                    tooltip: 'Làm mới ngay',
                    icon: const Icon(Icons.refresh, size: 20),
                    onPressed: controller.healthLoading
                        ? null
                        : () => controller.loadSystemHealth(),
                  ),
                ],
              ),
              if (health == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    controller.healthError ?? 'Đang tải trạng thái hệ thống...',
                    style: TextStyle(fontSize: 12.5, color: muted),
                  ),
                )
              else ...<Widget>[
                if (controller.healthError != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      controller.healthError!,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.danger),
                    ),
                  ),
                _HealthMetrics(health: health),
                const SizedBox(height: 8),
                Text(
                  'API level ${health.apiLevel} · '
                  'Charles: ${health.bot.model.isEmpty ? '—' : health.bot.model}',
                  style: TextStyle(fontSize: 11.5, color: muted),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Cụm ô số liệu của thẻ sức khỏe.
class _HealthMetrics extends StatelessWidget {
  const _HealthMetrics({required this.health});

  final SystemHealth health;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.md,
      children: <Widget>[
        _MetricTile(
          icon: health.db.up ? Icons.storage : Icons.error_outline,
          label: 'Cơ sở dữ liệu',
          value:
              health.db.up ? 'OK · ${health.db.latencyMs} ms' : 'Lỗi kết nối',
          color: health.db.up ? AppColors.success : AppColors.danger,
        ),
        _MetricTile(
          icon: Icons.cable,
          label: 'WebSocket mở',
          value: '${health.websocketConnections}',
          color: AppColors.primary,
        ),
        _MetricTile(
          icon: Icons.schedule,
          label: 'Tin nhắn/giờ',
          value: '${health.messagesLastHour}',
          color: AppColors.primary,
        ),
        _MetricTile(
          icon: Icons.memory,
          label: 'Bộ nhớ JVM',
          value: '${health.jvmUsedMb}/${health.jvmMaxMb} MB',
          color:
              health.memoryRatio >= 0.9 ? AppColors.danger : AppColors.success,
        ),
        _MetricTile(
          icon: Icons.timer_outlined,
          label: 'Uptime',
          value: _formatUptime(health.uptimeSeconds),
          color: AppColors.primary,
        ),
        _MetricTile(
          icon: Icons.smart_toy_outlined,
          label: 'Charles',
          value: health.bot.isOk
              ? 'Sẵn sàng'
              : (health.bot.status.isEmpty ? 'Chưa rõ' : health.bot.status),
          color: health.bot.isOk ? AppColors.success : AppColors.warning,
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 170,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withAlpha(isDark ? 24 : 14),
        borderRadius: AppSpacing.cardRadius,
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w700),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Đổi số giây uptime thành chuỗi dễ đọc (ngày/giờ/phút/giây).
String _formatUptime(int seconds) {
  final int safe = seconds < 0 ? 0 : seconds;
  final int days = safe ~/ 86400;
  final int hours = (safe % 86400) ~/ 3600;
  final int minutes = (safe % 3600) ~/ 60;
  if (days > 0) {
    return '$days ngày ${hours}h';
  }
  if (hours > 0) {
    return '${hours}h ${minutes}m';
  }
  if (minutes > 0) {
    return '${minutes}m';
  }
  return '${safe}s';
}
