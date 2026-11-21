import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Xem ảnh trong tin nhắn ở chế độ toàn màn hình (zoom/pinch được).
class ChatImageViewerPage extends StatelessWidget {
  const ChatImageViewerPage({super.key, required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Xem ảnh'),
      ),
      body: SafeArea(
        child: GestureDetector(
          onTap: () => Navigator.of(context).maybePop(),
          child: InteractiveViewer(
            minScale: 0.8,
            maxScale: 4,
            child: Center(
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.contain,
                placeholder: (BuildContext context, String url) => const Center(
                  child: CircularProgressIndicator(color: Colors.white70),
                ),
                errorWidget: (
                  BuildContext context,
                  String url,
                  Object error,
                ) =>
                    const Center(
                  child: Text(
                    'Không tải được ảnh.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
