import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Các kiểu danh sách skeleton dùng trong ứng dụng.
enum SkeletonKind { post, thread, notification, friend }

/// Bọc một nhánh widget và cấp một [Animation] shimmer dùng chung.
///
/// Chỉ tạo đúng một `AnimationController` cho cả danh sách để không tốn tài
/// nguyên; các [SkeletonBox] tự lắng nghe animation này.
class SkeletonShimmer extends StatefulWidget {
  const SkeletonShimmer({super.key, required this.builder});

  final Widget Function(BuildContext context, Animation<double> shimmer)
      builder;

  @override
  State<SkeletonShimmer> createState() => _SkeletonShimmerState();
}

class _SkeletonShimmerState extends State<SkeletonShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}

/// Một khối xám (bo góc hoặc hình tròn) có hiệu ứng gradient chạy.
///
/// Không truyền [animation] thì khối đứng yên — dùng cho placeholder ảnh;
/// truyền animation từ [SkeletonShimmer] để có hiệu ứng chạy.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 12,
    this.radius = 8,
    this.circle = false,
    this.animation,
  });

  final double? width;
  final double height;
  final double radius;
  final bool circle;
  final Animation<double>? animation;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color base = isDark ? AppColors.darkBorder : AppColors.border;
    final Color highlight =
        isDark ? AppColors.darkSurface : AppColors.surfaceMuted;
    final double? boxWidth = circle ? (width ?? height) : width;
    final double boxHeight = circle ? (width ?? height) : height;
    final BorderRadius? borderRadius =
        circle ? null : BorderRadius.circular(radius);

    final Animation<double>? anim = animation;
    if (anim == null) {
      return Container(
        width: boxWidth,
        height: boxHeight,
        decoration: BoxDecoration(
          color: base,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: borderRadius,
        ),
      );
    }
    return AnimatedBuilder(
      animation: anim,
      builder: (BuildContext context, Widget? _) {
        final double position = -1.6 + 3.2 * anim.value;
        return Container(
          width: boxWidth,
          height: boxHeight,
          decoration: BoxDecoration(
            shape: circle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: borderRadius,
            gradient: LinearGradient(
              begin: Alignment(position, 0),
              end: Alignment(position + 1, 0),
              colors: <Color>[base, highlight, base],
              stops: const <double>[0, 0.5, 1],
            ),
          ),
        );
      },
    );
  }
}

/// Danh sách skeleton cho feed / cuộc trò chuyện / thông báo / bạn bè.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.kind = SkeletonKind.post,
    this.count = 4,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 20),
  });

  final SkeletonKind kind;
  final int count;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SkeletonShimmer(
      builder: (BuildContext context, Animation<double> shimmer) {
        return Padding(
          padding: padding,
          child: Column(
            children: <Widget>[
              for (int index = 0; index < count; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _buildItem(shimmer),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildItem(Animation<double> shimmer) {
    switch (kind) {
      case SkeletonKind.post:
        return _PostSkeleton(shimmer: shimmer);
      case SkeletonKind.thread:
        return _TileSkeleton(
          shimmer: shimmer,
          avatarSize: 48,
          lines: const <double>[0.45, 0.75],
        );
      case SkeletonKind.notification:
        return _TileSkeleton(
          shimmer: shimmer,
          avatarSize: 40,
          lines: const <double>[0.7, 0.9],
        );
      case SkeletonKind.friend:
        return _TileSkeleton(
          shimmer: shimmer,
          avatarSize: 48,
          lines: const <double>[0.4, 0.6],
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SkeletonBox(
                animation: shimmer,
                width: 54,
                height: 30,
                radius: 10,
              ),
              const SizedBox(width: 8),
              SkeletonBox(
                animation: shimmer,
                width: 30,
                height: 30,
                radius: 10,
              ),
            ],
          ),
        );
    }
  }
}

class _PostSkeleton extends StatelessWidget {
  const _PostSkeleton({required this.shimmer});

  final Animation<double> shimmer;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              SkeletonBox(animation: shimmer, height: 40, circle: true),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SkeletonBox(
                      animation: shimmer,
                      width: 130,
                      height: 12,
                      radius: 6,
                    ),
                    const SizedBox(height: 7),
                    SkeletonBox(
                      animation: shimmer,
                      width: 84,
                      height: 9,
                      radius: 5,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SkeletonBox(animation: shimmer, width: double.infinity, height: 11),
          const SizedBox(height: 8),
          SkeletonBox(animation: shimmer, width: double.infinity, height: 11),
          const SizedBox(height: 8),
          SkeletonBox(animation: shimmer, width: 180, height: 11),
          const SizedBox(height: 14),
          SkeletonBox(
            animation: shimmer,
            width: double.infinity,
            height: 150,
            radius: 12,
          ),
        ],
      ),
    );
  }
}

class _TileSkeleton extends StatelessWidget {
  const _TileSkeleton({
    required this.shimmer,
    required this.avatarSize,
    required this.lines,
    this.trailing,
  });

  final Animation<double> shimmer;
  final double avatarSize;
  final List<double> lines;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.border,
        ),
      ),
      child: Row(
        children: <Widget>[
          SkeletonBox(animation: shimmer, height: avatarSize, circle: true),
          const SizedBox(width: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final double factor in lines)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SkeletonBox(
                          animation: shimmer,
                          width: constraints.maxWidth * factor,
                          height: 11,
                          radius: 6,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}
