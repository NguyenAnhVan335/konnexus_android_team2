import 'dart:async';

import 'app_change_notifier.dart';

import '../core/api/api_exception.dart';
import '../models/post_model.dart';
import '../services/post_service.dart';

/// Tìm kiếm bài viết theo từ khóa (server-side).
class PostSearchController extends AppChangeNotifier {
  PostSearchController(this._postService);

  /// Thời gian chờ sau lần gõ cuối trước khi gọi API.
  static const Duration debounceDuration = Duration(milliseconds: 400);

  final PostService _postService;

  List<PostModel> _items = <PostModel>[];
  bool _isLoading = false;
  String? _error;
  String _keyword = '';
  Timer? _debounceTimer;
  int _requestSeq = 0;

  List<PostModel> get items => _items;

  bool get isLoading => _isLoading;

  String? get error => _error;

  String get keyword => _keyword;

  /// Gọi khi người dùng đang gõ: chỉ tìm sau 400 ms kể từ ký tự cuối.
  void onQueryChanged(String keyword) {
    final String kw = keyword.trim();
    _debounceTimer?.cancel();

    // Không gọi API khi chưa có ít nhất 1 ký tự.
    if (kw.isEmpty) {
      _clear();
      return;
    }

    _debounceTimer = Timer(debounceDuration, () => search(kw));
  }

  Future<void> search(String keyword) async {
    final String kw = keyword.trim();
    if (kw.isEmpty) {
      _clear();
      return;
    }

    // Số thứ tự request: kết quả của request cũ bị bỏ qua nếu đã có request mới.
    final int requestId = ++_requestSeq;
    _keyword = kw;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final page = await _postService.searchPosts(kw);
      if (requestId != _requestSeq) {
        return;
      }
      _items = page.content;
    } on ApiException catch (error) {
      if (requestId != _requestSeq) {
        return;
      }
      _error = error.userMessage;
    } finally {
      if (requestId == _requestSeq) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  void _clear() {
    _requestSeq++;
    _items = <PostModel>[];
    _keyword = '';
    _error = null;
    _isLoading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _requestSeq++;
    super.dispose();
  }
}
