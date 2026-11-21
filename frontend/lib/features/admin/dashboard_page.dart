import 'package:flutter/material.dart';

import '../../models/admin_model.dart';
import '../../core/api/api_exception.dart';
import '../../state/admin_controller.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/formatters.dart';
import '../../utils/share_utils.dart';
import '../../widgets/feedback.dart';
import '../../widgets/surface_card.dart';
import '../../widgets/state_views.dart';
import 'admin_page_scaffold.dart';
import 'system_health_card.dart';

/// Tổng quan: số liệu thật, 3 biểu đồ vẽ tay, top hashtag/user và bot.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.controller});

  final AdminController controller;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.loadStats();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? _) {
        final AdminController controller = widget.controller;
        return AdminPageScaffold(
          title: 'Tổng quan',
          actions: <Widget>[
            IconButton(
              tooltip: 'Xuất CSV',
              icon: const Icon(Icons.file_download_outlined),
              onPressed:
                  controller.exportBusy ? null : () => _exportStats(controller),
            ),
            IconButton(
              tooltip: 'Làm mới',
              icon: const Icon(Icons.refresh),
              onPressed: controller.statsLoading
                  ? null
                  : () => controller.loadStats(force: true),
            ),
          ],
          child: _buildBody(controller),
        );
      },
    );
  }

  /// Bật/tắt bot rồi báo kết quả.
  Future<void> _toggleBot(AdminController controller, bool value) async {
    final String? error = await controller.setBotEnabled(value);
    if (!mounted) {
      return;
    }
    showAppSnackBar(
      context,
      error ?? (value ? 'Đã bật trợ lý Charles' : 'Đã tắt trợ lý Charles'),
      isError: error != null,
    );
  }

  /// Tải stats.csv và mở share sheet để lưu/chia sẻ.
  Future<void> _exportStats(AdminController controller) async {
    try {
      final bytes = await controller.downloadStatsCsv();
      if (!mounted) {
        return;
      }
      await shareCsvBytes(
        bytes,
        fileName: 'konnexus_stats.csv',
        subject: 'Báo cáo thống kê Konnexus',
      );
    } on ApiException catch (error) {
      if (!mounted) {
        return;
      }
      showAppSnackBar(context, error.userMessage, isError: true);
    }
  }

  Widget _buildBody(AdminController controller) {
    if (controller.statsLoading && controller.stats == null) {
      return const LoadingView();
    }
    if (controller.statsError != null && controller.stats == null) {
      return ErrorView(
        message: controller.statsError!,
        onRetry: () => controller.loadStats(force: true),
      );
    }
    final AdminStats stats = controller.stats ?? const AdminStats();
    final AdminSummary summary = stats.summary;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth - AppSpacing.xl * 2;
        final int columns = width >= 1080
            ? 4
            : width >= 600
                ? 2
                : 1;
        final double cardWidth = columns == 1
            ? width
            : (width - AppSpacing.lg * (columns - 1)) / columns;
        final double chartWidth =
            width >= 900 ? (width - AppSpacing.lg * 2) / 3 : width;
        final double halfWidth =
            width >= 760 ? (width - AppSpacing.lg) / 2 : width;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (controller.statsError != null) ...<Widget>[
                ErrorView(
                  message: controller.statsError!,
                  onRetry: () => controller.loadStats(force: true),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              _RangeSelector(
                days: controller.statsDays,
                onChanged: (int days) => controller.loadStats(days: days),
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.lg,
                children: <Widget>[
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.people_outline,
                    label: 'Tổng người dùng',
                    value: formatCount(summary.totalUsers),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.wifi_tethering,
                    iconColor: AppColors.success,
                    label: 'Đang online',
                    value: formatCount(summary.onlineUsers),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.person_add_alt,
                    label: 'Người dùng mới hôm nay',
                    value: formatCount(summary.newUsersToday),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.article_outlined,
                    label: 'Bài viết',
                    value: formatCount(summary.totalPosts),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.chat_bubble_outline,
                    label: 'Tin nhắn',
                    value: formatCount(summary.totalMessages),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.forum_outlined,
                    label: 'Phòng chat',
                    value: formatCount(summary.totalRooms),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.mode_comment_outlined,
                    label: 'Bình luận',
                    value: formatCount(summary.totalComments),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.favorite_border,
                    iconColor: AppColors.danger,
                    label: 'Reaction',
                    value: formatCount(summary.totalReactions),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              SectionHeading(
                title: 'Biểu đồ ${controller.statsDays} ngày gần nhất',
              ),
              Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.lg,
                children: <Widget>[
                  _ChartCard(
                    width: chartWidth,
                    title: 'Người dùng mới',
                    points: stats.series.newUsers,
                    color: AppColors.primary,
                  ),
                  _ChartCard(
                    width: chartWidth,
                    title: 'Bài viết',
                    points: stats.series.posts,
                    color: AppColors.success,
                  ),
                  _ChartCard(
                    width: chartWidth,
                    title: 'Tin nhắn',
                    points: stats.series.messages,
                    color: AppColors.warning,
                    drawLine: true,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              Wrap(
                spacing: AppSpacing.lg,
                runSpacing: AppSpacing.lg,
                children: <Widget>[
                  SizedBox(
                    width: halfWidth,
                    child: _TopHashtagsCard(tags: stats.topHashtags),
                  ),
                  SizedBox(
                    width: halfWidth,
                    child: _TopUsersCard(users: stats.topUsers),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              _BotCard(
                bot: stats.bot,
                busy: controller.botBusy,
                onChanged: (bool value) => _toggleBot(controller, value),
              ),
              const SizedBox(height: AppSpacing.lg),
              SystemHealthCard(controller: controller),
            ],
          ),
        );
      },
    );
  }
}

/// Bộ chọn khoảng thời gian 7/30 ngày.
class _RangeSelector extends StatelessWidget {
  const _RangeSelector({required this.days, required this.onChanged});

  final int days;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          'Khoảng thời gian',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color:
                isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
          ),
        ),
        SegmentedButton<int>(
          segments: const <ButtonSegment<int>>[
            ButtonSegment<int>(value: 7, label: Text('7 ngày')),
            ButtonSegment<int>(value: 30, label: Text('30 ngày')),
          ],
          selected: <int>{days},
          showSelectedIcon: false,
          onSelectionChanged: (Set<int> selection) =>
              onChanged(selection.first),
        ),
      ],
    );
  }
}

/// Thẻ số liệu tổng quan.
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    this.iconColor,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color color = iconColor ?? AppColors.primary;
    return SizedBox(
      width: width,
      child: SurfaceCard(
        child: Row(
          children: <Widget>[
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: color.withAlpha(isDark ? 54 : 22),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 23, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 24,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ bot Charles: số liệu thật + Switch bật/tắt.
class _BotCard extends StatelessWidget {
  const _BotCard({
    required this.bot,
    required this.busy,
    required this.onChanged,
  });

  final AdminBotInfo bot;
  final bool busy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    return SurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(Icons.smart_toy_outlined,
              size: 30, color: AppColors.primary),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Trợ lý Charles',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'Bật/tắt chatbot trả lời khi nhắn "@charles".',
                  style: TextStyle(fontSize: 12.5, color: secondary),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xl,
                  runSpacing: AppSpacing.sm,
                  children: <Widget>[
                    _BotMetric(
                      label: 'Số trả lời',
                      value: formatCount(bot.repliesTotal),
                    ),
                    _BotMetric(
                      label: 'Token ước tính',
                      value: formatCount(bot.estimatedTokens),
                    ),
                    _BotMetric(
                      label: 'Trạng thái',
                      value: bot.enabled ? 'Đang bật' : 'Đang tắt',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (busy)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.sm),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
            )
          else
            Switch(value: bot.enabled, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// Một chỉ số nhỏ trong thẻ bot.
class _BotMetric extends StatelessWidget {
  const _BotMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}

/// Thẻ biểu đồ: cột cho user/bài viết, đường cho tin nhắn.
class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.width,
    required this.title,
    required this.points,
    required this.color,
    this.drawLine = false,
  });

  final double width;
  final String title;
  final List<AdminDayCount> points;
  final Color color;
  final bool drawLine;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color grid = isDark ? AppColors.darkBorder : AppColors.border;
    final Color label =
        isDark ? AppColors.darkTextSecondary : AppColors.textMuted;
    int maxValue = 0;
    for (final AdminDayCount point in points) {
      if (point.count > maxValue) {
        maxValue = point.count;
      }
    }
    final CustomPainter painter = drawLine
        ? _LineChartPainter(
            points: points,
            lineColor: color,
            gridColor: grid,
            labelColor: label,
          )
        : _BarChartPainter(
            points: points,
            barColor: color,
            gridColor: grid,
            labelColor: label,
          );

    return SizedBox(
      width: width,
      child: SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'Cao nhất: ${formatCount(maxValue)} · trục ngang: ngày',
              style: TextStyle(fontSize: 11.5, color: label),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 170,
              width: double.infinity,
              child: points.isEmpty
                  ? const EmptyView(
                      message: 'Chưa có dữ liệu',
                      icon: Icons.bar_chart,
                    )
                  : CustomPaint(painter: painter),
            ),
          ],
        ),
      ),
    );
  }
}

/// Danh sách top hashtag.
class _TopHashtagsCard extends StatelessWidget {
  const _TopHashtagsCard({required this.tags});

  final List<AdminTagCount> tags;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeading(title: 'Hashtag nổi bật'),
          if (tags.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text(
                'Chưa có dữ liệu',
                style: TextStyle(fontSize: 12.5, color: secondary),
              ),
            )
          else
            for (int index = 0; index < tags.length; index++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: <Widget>[
                    Text(
                      '${index + 1}.',
                      style: TextStyle(fontSize: 12.5, color: secondary),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        '#${tags[index].name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${formatCount(tags[index].count)} lượt',
                      style: TextStyle(fontSize: 12, color: secondary),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// Danh sách người dùng nổi bật (bài viết + tin nhắn).
class _TopUsersCard extends StatelessWidget {
  const _TopUsersCard({required this.users});

  final List<AdminTopUser> users;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color secondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SectionHeading(title: 'Người dùng nổi bật'),
          if (users.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text(
                'Chưa có dữ liệu',
                style: TextStyle(fontSize: 12.5, color: secondary),
              ),
            )
          else
            for (final AdminTopUser user in users)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: AppColors.primarySoft,
                      child: Text(
                        initialsOf(user.displayName),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        user.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${formatCount(user.posts)} bài · '
                      '${formatCount(user.messages)} tin',
                      style: TextStyle(fontSize: 11.5, color: secondary),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

/// Vẽ biểu đồ cột (không dùng thư viện chart).
class _BarChartPainter extends CustomPainter {
  _BarChartPainter({
    required this.points,
    required this.barColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<AdminDayCount> points;
  final Color barColor;
  final Color gridColor;
  final Color labelColor;

  static const double _labelHeight = 18;
  static const double _topPadding = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) {
      return;
    }
    final double chartHeight = size.height - _labelHeight - _topPadding;
    if (chartHeight <= 0) {
      return;
    }
    int maxValue = 0;
    for (final AdminDayCount point in points) {
      if (point.count > maxValue) {
        maxValue = point.count;
      }
    }
    final double scale = maxValue <= 0 ? 1 : maxValue.toDouble();

    final Paint gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int index = 0; index <= 3; index++) {
      final double y = _topPadding + chartHeight * index / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final double slot = size.width / points.length;
    final double barWidth = slot * (points.length > 15 ? 0.55 : 0.45);
    final Paint barPaint = Paint()..color = barColor;
    for (int index = 0; index < points.length; index++) {
      final double value = points[index].count.toDouble();
      if (value <= 0) {
        continue;
      }
      final double height = value / scale * chartHeight;
      final Rect rect = Rect.fromLTWH(
        slot * index + (slot - barWidth) / 2,
        _topPadding + chartHeight - height,
        barWidth,
        height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        barPaint,
      );
    }

    _drawDateLabels(
      canvas: canvas,
      size: size,
      points: points,
      color: labelColor,
      labelTop: size.height - _labelHeight + 3,
      centerOf: (int index) => slot * index + slot / 2,
    );
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) {
    return points != oldDelegate.points ||
        barColor != oldDelegate.barColor ||
        gridColor != oldDelegate.gridColor ||
        labelColor != oldDelegate.labelColor;
  }
}

/// Nhãn ngày dưới biểu đồ; chỉ vẽ khoảng 6 mốc để không chồng chữ.
void _drawDateLabels({
  required Canvas canvas,
  required Size size,
  required List<AdminDayCount> points,
  required Color color,
  required double labelTop,
  required double Function(int index) centerOf,
}) {
  final int step = (points.length / 5).ceil();
  for (int index = 0; index < points.length; index++) {
    final bool isLast = index == points.length - 1;
    if (index % step != 0 && !isLast) {
      continue;
    }
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: points[index].date,
        style: TextStyle(fontSize: 9, color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    double x = centerOf(index) - painter.width / 2;
    if (x < 0) {
      x = 0;
    }
    if (x + painter.width > size.width) {
      x = size.width - painter.width;
    }
    painter.paint(canvas, Offset(x, labelTop));
  }
}

/// Vẽ biểu đồ đường + vùng tô mờ, hỗ trợ cả chế độ tối.
class _LineChartPainter extends CustomPainter {
  _LineChartPainter({
    required this.points,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<AdminDayCount> points;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;

  static const double _labelHeight = 18;
  static const double _topPadding = 6;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 0 || size.height <= 0) {
      return;
    }
    final double chartHeight = size.height - _labelHeight - _topPadding;
    if (chartHeight <= 0) {
      return;
    }
    int maxValue = 0;
    for (final AdminDayCount point in points) {
      if (point.count > maxValue) {
        maxValue = point.count;
      }
    }
    final double scale = maxValue <= 0 ? 1 : maxValue.toDouble();
    final double bottom = _topPadding + chartHeight;

    final Paint gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (int index = 0; index <= 3; index++) {
      final double y = _topPadding + chartHeight * index / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final bool single = points.length == 1;
    final double slot = single ? size.width : size.width / (points.length - 1);
    double xOf(int index) => single ? size.width / 2 : slot * index;
    Offset pointAt(int index) {
      final double value = points[index].count.toDouble();
      return Offset(
        xOf(index),
        bottom - value / scale * chartHeight,
      );
    }

    final Path line = Path();
    for (int index = 0; index < points.length; index++) {
      final Offset point = pointAt(index);
      if (index == 0) {
        line.moveTo(point.dx, point.dy);
      } else {
        line.lineTo(point.dx, point.dy);
      }
    }

    final Path area = Path()..addPath(line, Offset.zero);
    area
      ..lineTo(xOf(points.length - 1), bottom)
      ..lineTo(xOf(0), bottom)
      ..close();
    final Paint fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[lineColor.withAlpha(64), lineColor.withAlpha(0)],
      ).createShader(Rect.fromLTWH(0, _topPadding, size.width, chartHeight));
    canvas.drawPath(area, fill);

    final Paint stroke = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(line, stroke);

    final Paint dot = Paint()..color = lineColor;
    for (int index = 0; index < points.length; index++) {
      if (points.length > 15 && index % 3 != 0) {
        continue;
      }
      canvas.drawCircle(pointAt(index), 2.2, dot);
    }

    _drawDateLabels(
      canvas: canvas,
      size: size,
      points: points,
      color: labelColor,
      labelTop: size.height - _labelHeight + 3,
      centerOf: xOf,
    );
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
    return points != oldDelegate.points ||
        lineColor != oldDelegate.lineColor ||
        gridColor != oldDelegate.gridColor ||
        labelColor != oldDelegate.labelColor;
  }
}
