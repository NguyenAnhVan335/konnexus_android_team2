import 'package:flutter/material.dart';

import '../models/post_model.dart';
import 'remote_image.dart';

/// Mở trình xem ảnh toàn màn hình: pinch zoom + vuốt giữa các ảnh.
Future<void> openMediaViewer(
  BuildContext context, {
  required List<PostMedia> items,
  int initialIndex = 0,
}) async {
  final List<PostMedia> images = items
      .where((PostMedia media) =>
          media.kind == MediaKind.image && media.url.trim().isNotEmpty)
      .toList(growable: false);
  if (images.isEmpty) {
    return;
  }
  final int index = initialIndex < 0
      ? 0
      : (initialIndex >= images.length ? images.length - 1 : initialIndex);
  await Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
      ) {
        return _MediaViewerPage(items: images, initialIndex: index);
      },
      transitionsBuilder: (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        Widget child,
      ) {
        return FadeTransition(opacity: animation, child: child);
      },
    ),
  );
}

class _MediaViewerPage extends StatefulWidget {
  const _MediaViewerPage({required this.items, required this.initialIndex});

  final List<PostMedia> items;
  final int initialIndex;

  @override
  State<_MediaViewerPage> createState() => _MediaViewerPageState();
}

class _MediaViewerPageState extends State<_MediaViewerPage> {
  late final PageController _pageController =
      PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          '${_index + 1}/${widget.items.length}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Stack(
        children: <Widget>[
          PageView.builder(
            controller: _pageController,
            itemCount: widget.items.length,
            onPageChanged: (int value) => setState(() => _index = value),
            itemBuilder: (BuildContext context, int index) {
              return InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: SizedBox.expand(
                  child: RemoteImage(
                    url: widget.items[index].url,
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.contain,
                    radius: 0,
                    errorText: 'Không tải được ảnh',
                  ),
                ),
              );
            },
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 20,
            child: IgnorePointer(
              child: Text(
                'Kéo hai ngón để phóng to',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
