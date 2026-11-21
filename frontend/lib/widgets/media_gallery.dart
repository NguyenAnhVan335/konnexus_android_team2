import 'package:flutter/material.dart';

import '../models/post_model.dart';
import '../theme/app_colors.dart';
import 'media_viewer.dart';
import 'remote_image.dart';

/// Lưới ảnh của bài viết: 1 ảnh lớn, 2 ảnh cạnh nhau, 3+ ảnh dạng lưới kèm +N.
class MediaGallery extends StatelessWidget {
  const MediaGallery({super.key, required this.items});

  final List<PostMedia> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    final List<PostMedia> visible = items.take(4).toList(growable: false);
    final int hiddenCount = items.length - visible.length;
    switch (visible.length) {
      case 1:
        return _Tile(
          items: items,
          index: 0,
          hiddenCount: hiddenCount,
          height: 210,
        );
      case 2:
        return SizedBox(
          height: 170,
          child: Row(
            children: <Widget>[
              Expanded(child: _Tile(items: items, index: 0)),
              const SizedBox(width: 4),
              Expanded(child: _Tile(items: items, index: 1)),
            ],
          ),
        );
      case 3:
        return SizedBox(
          height: 204,
          child: Row(
            children: <Widget>[
              Expanded(
                flex: 3,
                child: _Tile(items: items, index: 0),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 2,
                child: Column(
                  children: <Widget>[
                    Expanded(child: _Tile(items: items, index: 1)),
                    const SizedBox(height: 4),
                    Expanded(child: _Tile(items: items, index: 2)),
                  ],
                ),
              ),
            ],
          ),
        );
      default:
        return SizedBox(
          height: 204,
          child: Column(
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    Expanded(child: _Tile(items: items, index: 0)),
                    const SizedBox(width: 4),
                    Expanded(child: _Tile(items: items, index: 1)),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Expanded(child: _Tile(items: items, index: 2)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: _Tile(
                        items: items,
                        index: 3,
                        hiddenCount: hiddenCount,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
    }
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.items,
    required this.index,
    this.hiddenCount = 0,
    this.height,
  });

  final List<PostMedia> items;
  final int index;
  final int hiddenCount;
  final double? height;

  /// Mở đúng ảnh trong danh sách ảnh (bỏ qua video).
  void _open(BuildContext context) {
    if (items[index].kind == MediaKind.video) {
      return;
    }
    final int imageIndex = items
        .take(index)
        .where((PostMedia item) => item.kind == MediaKind.image)
        .length;
    openMediaViewer(context, items: items, initialIndex: imageIndex);
  }

  @override
  Widget build(BuildContext context) {
    final PostMedia media = items[index];
    final Widget tile = media.kind == MediaKind.video
        ? _VideoTile(media: media)
        : RemoteImage(
            url: media.url,
            width: double.infinity,
            height: double.infinity,
            radius: 12,
            errorText: 'Không tải được ảnh',
          );
    return GestureDetector(
      onTap: () => _open(context),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              tile,
              if (hiddenCount > 0)
                Container(
                  color: Colors.black.withAlpha(120),
                  alignment: Alignment.center,
                  child: Text(
                    '+$hiddenCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoTile extends StatelessWidget {
  const _VideoTile({required this.media});

  final PostMedia media;

  @override
  Widget build(BuildContext context) {
    final Uri? uri = Uri.tryParse(media.url);
    return Container(
      color: AppColors.textPrimary,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.play_circle_fill, color: Colors.white, size: 34),
          const SizedBox(height: 6),
          Text(
            uri?.host ?? 'Video',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
