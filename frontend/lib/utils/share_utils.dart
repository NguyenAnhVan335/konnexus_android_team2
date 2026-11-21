import 'dart:io';
import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import '../config/api_config.dart';
import '../models/post_model.dart';
import '../models/user_model.dart';

/// Mở share sheet hệ thống để chia sẻ một bài viết.
Future<void> sharePost(PostModel post) async {
  final String content = (post.content ?? '').trim();
  final String link = '${ApiConfig.normalizedBaseUrl}/api/v1/posts/${post.id}';
  final String text = <String>[
    '${post.author.displayName} trên Konnexus',
    if (content.isNotEmpty) content,
    link,
  ].join('\n\n');
  await Share.share(
    text,
    subject: '${post.author.displayName} trên Konnexus',
  );
}

/// Mở share sheet hệ thống để chia sẻ trang cá nhân của một người dùng.
Future<void> shareUser(UserModel user) async {
  final String link = '${ApiConfig.normalizedBaseUrl}/api/users/${user.id}';
  await Share.share(
    '${user.displayName} trên Konnexus\n\n$link',
    subject: '${user.displayName} trên Konnexus',
  );
}

/// Lưu bytes CSV vào thư mục tạm rồi mở share sheet để lưu/chia sẻ file.
///
/// Dùng API `share_plus` đã có trong pubspec; không cần thêm path_provider vì
/// `Directory.systemTemp` luôn tồn tại trên Android.
Future<void> shareCsvBytes(
  Uint8List bytes, {
  required String fileName,
  required String subject,
}) async {
  final Directory dir = await Directory.systemTemp.createTemp('konnexus_csv_');
  final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
  await file.writeAsBytes(bytes, flush: true);
  await Share.shareXFiles(
    <XFile>[XFile(file.path, mimeType: 'text/csv', name: fileName)],
    subject: subject,
  );
}
