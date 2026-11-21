import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'skeleton.dart';

/// Ảnh mạng dùng chung: skeleton khi đang tải, khối báo lỗi + icon khi hỏng.
class RemoteImage extends StatelessWidget {
  const RemoteImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 12,
    this.errorText = 'Không tải được ảnh',
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;
  final String errorText;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color muted =
        isDark ? AppColors.darkTextSecondary : AppColors.textMuted;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        fit: fit,
        fadeInDuration: const Duration(milliseconds: 180),
        placeholder: (BuildContext context, String imageUrl) => SkeletonBox(
          width: width ?? double.infinity,
          height: height ?? double.infinity,
          radius: radius,
        ),
        errorWidget: (BuildContext context, String imageUrl, Object error) {
          return Container(
            width: width,
            height: height,
            color: isDark ? AppColors.darkSurface : AppColors.surfaceMuted,
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(Icons.broken_image_outlined, size: 26, color: muted),
                const SizedBox(height: 4),
                Text(
                  errorText,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10.5, color: muted),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
