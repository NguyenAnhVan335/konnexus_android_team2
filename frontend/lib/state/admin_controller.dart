import 'dart:typed_data';

import 'app_change_notifier.dart';

import '../core/api/api_exception.dart';
import '../models/admin_model.dart';
import '../models/page_data.dart';
import '../services/admin_service.dart';

/// Controller cho module Admin Dashboard.
///
/// Quản lý thống kê (7/30 ngày), danh sách người dùng/phòng chat/nhật ký
/// (phân trang server-side) và các thao tác quản trị (khóa, đổi role, xóa).
class AdminController extends AppChangeNotifier {
  AdminController({required AdminService service}) : _service = service;

  final AdminService _service;

  /// Số dòng mỗi trang của bảng người dùng/phòng chat.
  static const int pageSize = 10;

  /// Số dòng mỗi trang của nhật ký admin.
  static const int auditPageSize = 15;

  // ---- Thống kê ----
  AdminStats? _stats;
  int _statsDays = 7;
  bool _statsLoading = false;
  String? _statsError;
  int _statsRequest = 0;

  AdminStats? get stats => _stats;
  int get statsDays => _statsDays;
  bool get statsLoading => _statsLoading;
  String? get statsError => _statsError;

  // ---- Bot ----
  bool _botBusy = false;

  bool get botBusy => _botBusy;

  // ---- Người dùng ----
  List<AdminUser> _users = <AdminUser>[];
  int _usersPage = 0;
  int _usersTotal = 0;
  int _usersTotalPages = 0;
  String _usersKeyword = '';
  String _usersRole = '';
  String _usersStatus = '';
  String _usersSort = 'newest';
  bool _usersLoading = false;
  String? _usersError;
  int _usersRequest = 0;

  List<AdminUser> get users => _users;
  int get usersPage => _usersPage;
  int get usersSize => pageSize;
  int get usersTotal => _usersTotal;
  int get usersTotalPages => _usersTotalPages;
  String get usersKeyword => _usersKeyword;
  String get usersRole => _usersRole;
  String get usersStatus => _usersStatus;
  String get usersSort => _usersSort;
  bool get usersLoading => _usersLoading;
  String? get usersError => _usersError;

  // ---- Chi tiết người dùng ----
  AdminUserDetail? _userDetail;
  String? _userDetailId;
  bool _userDetailLoading = false;
  String? _userDetailError;
  bool _notifyUserBusy = false;
  int _userDetailRequest = 0;

  AdminUserDetail? get userDetail => _userDetail;
  bool get userDetailLoading => _userDetailLoading;
  String? get userDetailError => _userDetailError;
  bool get notifyUserBusy => _notifyUserBusy;

  // ---- Phòng chat ----
  List<AdminRoom> _rooms = <AdminRoom>[];
  int _roomsPage = 0;
  int _roomsTotal = 0;
  int _roomsTotalPages = 0;
  bool _roomsLoading = false;
  String? _roomsError;
  int _roomsRequest = 0;

  List<AdminRoom> get rooms => _rooms;
  int get roomsPage => _roomsPage;
  int get roomsSize => pageSize;
  int get roomsTotal => _roomsTotal;
  int get roomsTotalPages => _roomsTotalPages;
  bool get roomsLoading => _roomsLoading;
  String? get roomsError => _roomsError;

  // ---- Nhật ký admin ----
  List<AdminAuditLog> _audit = <AdminAuditLog>[];
  int _auditPage = 0;
  int _auditTotal = 0;
  int _auditTotalPages = 0;
  bool _auditLoading = false;
  String? _auditError;
  int _auditRequest = 0;

  List<AdminAuditLog> get audit => _audit;
  int get auditPage => _auditPage;
  int get auditSize => auditPageSize;
  int get auditTotal => _auditTotal;
  int get auditTotalPages => _auditTotalPages;
  bool get auditLoading => _auditLoading;
  String? get auditError => _auditError;

  // ---- Kiểm duyệt bài viết ----
  List<AdminPost> _posts = <AdminPost>[];
  int _postsPage = 0;
  int _postsTotal = 0;
  int _postsTotalPages = 0;
  String _postsKeyword = '';
  String _postsDeleted = 'all';
  String _postsAuthor = '';
  String _postsFrom = '';
  String _postsTo = '';
  bool _postsLoading = false;
  bool _postMutationBusy = false;
  String? _postsError;
  int _postsRequest = 0;

  List<AdminPost> get posts => _posts;
  int get postsPage => _postsPage;
  int get postsSize => pageSize;
  int get postsTotal => _postsTotal;
  int get postsTotalPages => _postsTotalPages;
  String get postsKeyword => _postsKeyword;
  String get postsDeleted => _postsDeleted;
  String get postsAuthor => _postsAuthor;
  String get postsFrom => _postsFrom;
  String get postsTo => _postsTo;
  bool get postsLoading => _postsLoading;
  bool get postMutationBusy => _postMutationBusy;
  String? get postsError => _postsError;

  // ---- Báo cáo vi phạm ----
  List<AdminReport> _reports = <AdminReport>[];
  int _reportsPage = 0;
  int _reportsTotal = 0;
  int _reportsTotalPages = 0;
  String _reportsStatus = 'PENDING';
  String _reportsTargetType = '';
  bool _reportsLoading = false;
  bool _reportMutationBusy = false;
  String? _reportsError;
  int _reportsRequest = 0;
  int _pendingReports = 0;

  List<AdminReport> get reports => _reports;
  int get reportsPage => _reportsPage;
  int get reportsSize => pageSize;
  int get reportsTotal => _reportsTotal;
  int get reportsTotalPages => _reportsTotalPages;
  String get reportsStatus => _reportsStatus;
  String get reportsTargetType => _reportsTargetType;
  bool get reportsLoading => _reportsLoading;
  bool get reportMutationBusy => _reportMutationBusy;
  String? get reportsError => _reportsError;

  /// Số báo cáo đang chờ xử lý (badge trên điều hướng admin).
  int get pendingReportCount => _pendingReports;

  // ---- Thông báo hệ thống ----
  bool _announcementBusy = false;

  bool get announcementBusy => _announcementBusy;

  List<AdminAnnouncement> _announcements = <AdminAnnouncement>[];
  int _announcementsTotal = 0;
  bool _announcementsLoading = false;
  String? _announcementsError;

  List<AdminAnnouncement> get announcements => _announcements;
  int get announcementsTotal => _announcementsTotal;
  bool get announcementsLoading => _announcementsLoading;
  String? get announcementsError => _announcementsError;

  // ---- Sức khỏe hệ thống ----
  SystemHealth? _health;
  bool _healthLoading = false;
  String? _healthError;
  int _healthRequest = 0;

  SystemHealth? get health => _health;
  bool get healthLoading => _healthLoading;
  String? get healthError => _healthError;

  // ---- Cấu hình Charles ----
  BotConfig? _botConfig;
  BotHealth? _botHealth;
  bool _botConfigLoading = false;
  bool _botConfigSaving = false;
  bool _botHealthChecking = false;
  String? _botConfigError;

  BotConfig? get botConfig => _botConfig;
  BotHealth? get botHealth => _botHealth;
  bool get botConfigLoading => _botConfigLoading;
  bool get botConfigSaving => _botConfigSaving;
  bool get botHealthChecking => _botHealthChecking;
  String? get botConfigError => _botConfigError;

  // ---- Xuất CSV ----
  bool _exportBusy = false;

  bool get exportBusy => _exportBusy;

  /// Tải thống kê dashboard; [days] đổi khoảng thời gian (7 hoặc 30 ngày).
  Future<void> loadStats({int? days, bool force = false}) async {
    final int targetDays = (days == null || days <= 0) ? _statsDays : days;
    if (!force && _stats != null && targetDays == _statsDays) {
      return;
    }
    _statsDays = targetDays;
    final int token = ++_statsRequest;
    _statsLoading = true;
    _statsError = null;
    notifyListeners();
    try {
      final AdminStats result = await _service.getStats(days: targetDays);
      if (token != _statsRequest) {
        return;
      }
      _stats = result;
    } on ApiException catch (error) {
      if (token != _statsRequest) {
        return;
      }
      _statsError = error.userMessage;
    } finally {
      if (token == _statsRequest) {
        _statsLoading = false;
        notifyListeners();
      }
    }
  }

  /// Tải danh sách người dùng theo bộ lọc server-side.
  ///
  /// Dùng token yêu cầu để bỏ kết quả cũ khi người dùng gõ tìm kiếm nhanh.
  Future<void> loadUsers({
    int? page,
    String? keyword,
    String? role,
    String? status,
    String? sort,
  }) async {
    final int requestedPage = page ?? _usersPage;
    _usersPage = requestedPage < 0 ? 0 : requestedPage;
    _usersKeyword = keyword ?? _usersKeyword;
    _usersRole = role ?? _usersRole;
    _usersStatus = status ?? _usersStatus;
    _usersSort = sort ?? _usersSort;

    final int token = ++_usersRequest;
    _usersLoading = true;
    _usersError = null;
    notifyListeners();
    try {
      PageData<AdminUser> result = await _service.getUsers(
        page: _usersPage,
        size: pageSize,
        keyword: _usersKeyword,
        role: _usersRole,
        status: _usersStatus,
        sort: _usersSort,
      );
      if (token != _usersRequest) {
        return;
      }
      // Trang hiện tại vượt quá dữ liệu (sau khi xóa/lọc): lùi về trang cuối.
      if (result.content.isEmpty &&
          result.totalElements > 0 &&
          _usersPage > 0) {
        _usersPage = result.totalPages > 0 ? result.totalPages - 1 : 0;
        result = await _service.getUsers(
          page: _usersPage,
          size: pageSize,
          keyword: _usersKeyword,
          role: _usersRole,
          status: _usersStatus,
          sort: _usersSort,
        );
        if (token != _usersRequest) {
          return;
        }
      }
      _users = result.content;
      _usersTotal = result.totalElements;
      _usersTotalPages = result.totalPages;
    } on ApiException catch (error) {
      if (token != _usersRequest) {
        return;
      }
      _usersError = error.userMessage;
    } finally {
      if (token == _usersRequest) {
        _usersLoading = false;
        notifyListeners();
      }
    }
  }

  /// Tải danh sách phòng chat (phân trang server-side).
  Future<void> loadRooms({int? page}) async {
    final int requestedPage = page ?? _roomsPage;
    _roomsPage = requestedPage < 0 ? 0 : requestedPage;
    final int token = ++_roomsRequest;
    _roomsLoading = true;
    _roomsError = null;
    notifyListeners();
    try {
      PageData<AdminRoom> result = await _service.getRooms(
        page: _roomsPage,
        size: pageSize,
      );
      if (token != _roomsRequest) {
        return;
      }
      if (result.content.isEmpty &&
          result.totalElements > 0 &&
          _roomsPage > 0) {
        _roomsPage = result.totalPages > 0 ? result.totalPages - 1 : 0;
        result = await _service.getRooms(page: _roomsPage, size: pageSize);
        if (token != _roomsRequest) {
          return;
        }
      }
      _rooms = result.content;
      _roomsTotal = result.totalElements;
      _roomsTotalPages = result.totalPages;
    } on ApiException catch (error) {
      if (token != _roomsRequest) {
        return;
      }
      _roomsError = error.userMessage;
    } finally {
      if (token == _roomsRequest) {
        _roomsLoading = false;
        notifyListeners();
      }
    }
  }

  /// Tải nhật ký thao tác quản trị (mới nhất trước).
  Future<void> loadAudit({int? page}) async {
    final int requestedPage = page ?? _auditPage;
    _auditPage = requestedPage < 0 ? 0 : requestedPage;
    final int token = ++_auditRequest;
    _auditLoading = true;
    _auditError = null;
    notifyListeners();
    try {
      PageData<AdminAuditLog> result = await _service.getAuditLogs(
        page: _auditPage,
        size: auditPageSize,
      );
      if (token != _auditRequest) {
        return;
      }
      if (result.content.isEmpty &&
          result.totalElements > 0 &&
          _auditPage > 0) {
        _auditPage = result.totalPages > 0 ? result.totalPages - 1 : 0;
        result = await _service.getAuditLogs(
          page: _auditPage,
          size: auditPageSize,
        );
        if (token != _auditRequest) {
          return;
        }
      }
      _audit = result.content;
      _auditTotal = result.totalElements;
      _auditTotalPages = result.totalPages;
    } on ApiException catch (error) {
      if (token != _auditRequest) {
        return;
      }
      _auditError = error.userMessage;
    } finally {
      if (token == _auditRequest) {
        _auditLoading = false;
        notifyListeners();
      }
    }
  }

  /// Tải danh sách bài viết cho kiểm duyệt (phân trang + lọc phía server).
  Future<void> loadPosts({
    int? page,
    String? keyword,
    String? deleted,
    String? author,
    String? from,
    String? to,
  }) async {
    final int requestedPage = page ?? _postsPage;
    _postsPage = requestedPage < 0 ? 0 : requestedPage;
    _postsKeyword = keyword ?? _postsKeyword;
    _postsDeleted = deleted ?? _postsDeleted;
    _postsAuthor = author ?? _postsAuthor;
    _postsFrom = from ?? _postsFrom;
    _postsTo = to ?? _postsTo;

    final int token = ++_postsRequest;
    _postsLoading = true;
    _postsError = null;
    notifyListeners();
    try {
      PageData<AdminPost> result = await _service.getPosts(
        page: _postsPage,
        size: pageSize,
        keyword: _postsKeyword,
        deleted: _postsDeleted,
        author: _postsAuthor,
        from: _postsFrom,
        to: _postsTo,
      );
      if (token != _postsRequest) {
        return;
      }
      if (result.content.isEmpty &&
          result.totalElements > 0 &&
          _postsPage > 0) {
        _postsPage = result.totalPages > 0 ? result.totalPages - 1 : 0;
        result = await _service.getPosts(
          page: _postsPage,
          size: pageSize,
          keyword: _postsKeyword,
          deleted: _postsDeleted,
          author: _postsAuthor,
          from: _postsFrom,
          to: _postsTo,
        );
        if (token != _postsRequest) {
          return;
        }
      }
      _posts = result.content;
      _postsTotal = result.totalElements;
      _postsTotalPages = result.totalPages;
    } on ApiException catch (error) {
      if (token != _postsRequest) {
        return;
      }
      _postsError = error.userMessage;
    } finally {
      if (token == _postsRequest) {
        _postsLoading = false;
        notifyListeners();
      }
    }
  }

  /// Tải hàng đợi báo cáo theo trạng thái (`PENDING`/`RESOLVED`/`DISMISSED`).
  Future<void> loadReports({
    int? page,
    String? status,
    String? targetType,
  }) async {
    final int requestedPage = page ?? _reportsPage;
    _reportsPage = requestedPage < 0 ? 0 : requestedPage;
    _reportsStatus = status ?? _reportsStatus;
    _reportsTargetType = targetType ?? _reportsTargetType;

    final int token = ++_reportsRequest;
    _reportsLoading = true;
    _reportsError = null;
    notifyListeners();
    try {
      PageData<AdminReport> result = await _service.getReports(
        page: _reportsPage,
        size: pageSize,
        status: _reportsStatus,
        targetType: _reportsTargetType,
      );
      if (token != _reportsRequest) {
        return;
      }
      if (result.content.isEmpty &&
          result.totalElements > 0 &&
          _reportsPage > 0) {
        _reportsPage = result.totalPages > 0 ? result.totalPages - 1 : 0;
        result = await _service.getReports(
          page: _reportsPage,
          size: pageSize,
          status: _reportsStatus,
          targetType: _reportsTargetType,
        );
        if (token != _reportsRequest) {
          return;
        }
      }
      _reports = result.content;
      _reportsTotal = result.totalElements;
      _reportsTotalPages = result.totalPages;
      if (_reportsStatus == 'PENDING') {
        _pendingReports = result.totalElements;
      }
    } on ApiException catch (error) {
      if (token != _reportsRequest) {
        return;
      }
      _reportsError = error.userMessage;
    } finally {
      if (token == _reportsRequest) {
        _reportsLoading = false;
        notifyListeners();
      }
    }
  }

  /// Làm mới badge số báo cáo chờ xử lý mà không đổi bộ lọc đang xem.
  Future<void> refreshPendingReportCount() async {
    try {
      final PageData<AdminReport> result = await _service.getReports(
        status: 'PENDING',
        page: 0,
        size: 1,
      );
      _pendingReports = result.totalElements;
      notifyListeners();
    } on ApiException {
      // Giữ số cũ khi mất mạng; badge sẽ cập nhật ở lần tải sau.
    }
  }

  /// Gỡ (xóa mềm) bài viết rồi tải lại trang hiện tại.
  Future<String?> deletePost(AdminPost post) async {
    if (_postMutationBusy) {
      return null;
    }
    _postMutationBusy = true;
    notifyListeners();
    try {
      await _service.deletePost(post.id);
      await loadPosts();
      return null;
    } on ApiException catch (error) {
      return error.userMessage;
    } finally {
      _postMutationBusy = false;
      notifyListeners();
    }
  }

  /// Khôi phục bài viết đã gỡ rồi tải lại trang hiện tại.
  Future<String?> restorePost(AdminPost post) async {
    if (_postMutationBusy) {
      return null;
    }
    _postMutationBusy = true;
    notifyListeners();
    try {
      await _service.restorePost(post.id);
      await loadPosts();
      return null;
    } on ApiException catch (error) {
      return error.userMessage;
    } finally {
      _postMutationBusy = false;
      notifyListeners();
    }
  }

  /// Xử lý một báo cáo (RESOLVED + hành động, hoặc DISMISSED).
  Future<String?> handleReport(
    AdminReport report, {
    required String status,
    String action = 'NONE',
  }) async {
    if (_reportMutationBusy) {
      return null;
    }
    _reportMutationBusy = true;
    notifyListeners();
    try {
      await _service.handleReport(report.id, status: status, action: action);
      await loadReports();
      await refreshPendingReportCount();
      return null;
    } on ApiException catch (error) {
      return error.userMessage;
    } finally {
      _reportMutationBusy = false;
      notifyListeners();
    }
  }

  /// Gửi thông báo hệ thống cho toàn bộ người dùng đang active.
  Future<AnnouncementResult> sendAnnouncement(String message) async {
    if (_announcementBusy) {
      return const AnnouncementResult(error: 'Đang gửi thông báo...');
    }
    _announcementBusy = true;
    notifyListeners();
    try {
      final int created = await _service.sendAnnouncement(message);
      // Làm mới lịch sử bên dưới form sau khi gửi thành công.
      await loadAnnouncements();
      return AnnouncementResult(created: created);
    } on ApiException catch (error) {
      return AnnouncementResult(error: error.userMessage);
    } finally {
      _announcementBusy = false;
      notifyListeners();
    }
  }

  /// Bật/tắt trợ lý Charles; trả thông báo lỗi (null = thành công).
  Future<String?> setBotEnabled(bool enabled) async {
    if (_botBusy) {
      return null;
    }
    _botBusy = true;
    notifyListeners();
    try {
      final bool actual = await _service.toggleBot(enabled);
      final AdminStats? current = _stats;
      if (current != null) {
        _stats = current.copyWithBot(
          AdminBotInfo(
            enabled: actual,
            repliesTotal: current.bot.repliesTotal,
            estimatedTokens: current.bot.estimatedTokens,
          ),
        );
      }
      return null;
    } on ApiException catch (error) {
      return error.userMessage;
    } finally {
      _botBusy = false;
      notifyListeners();
    }
  }

  /// Khóa/mở khóa tài khoản; trả thông báo lỗi (null = thành công).
  Future<String?> setUserBanned(AdminUser user, bool banned) async {
    try {
      final AdminUser updated = await _service.setUserBanned(user.id, banned);
      _replaceUser(updated);
      return null;
    } on ApiException catch (error) {
      return error.userMessage;
    }
  }

  /// Đổi vai trò người dùng; trả thông báo lỗi (null = thành công).
  Future<String?> updateUserRole(AdminUser user, String role) async {
    try {
      final AdminUser updated = await _service.updateUserRole(user.id, role);
      _replaceUser(updated);
      return null;
    } on ApiException catch (error) {
      return error.userMessage;
    }
  }

  /// Xóa (ẩn danh) người dùng rồi tải lại trang hiện tại.
  Future<String?> deleteUser(AdminUser user) async {
    try {
      await _service.deleteUser(user.id);
      await loadUsers();
      return null;
    } on ApiException catch (error) {
      return error.userMessage;
    }
  }

  /// Xóa phòng chat rồi tải lại trang hiện tại.
  Future<String?> deleteRoom(AdminRoom room) async {
    try {
      await _service.deleteRoom(room.id);
      await loadRooms();
      return null;
    } on ApiException catch (error) {
      return error.userMessage;
    }
  }

  /// Thay một dòng người dùng tại chỗ sau khi ban/đổi role thành công.
  void _replaceUser(AdminUser updated) {
    final int index =
        _users.indexWhere((AdminUser item) => item.id == updated.id);
    if (index < 0) {
      return;
    }
    final List<AdminUser> next = List<AdminUser>.of(_users);
    next[index] = updated;
    _users = next;
    notifyListeners();
  }

  /// Tải chi tiết một người dùng (hồ sơ + thống kê + hoạt động gần nhất).
  Future<void> loadUserDetail(String userId, {bool force = false}) async {
    if (!force && _userDetailId == userId && _userDetail != null) {
      return;
    }
    _userDetailId = userId;
    final int token = ++_userDetailRequest;
    _userDetailLoading = true;
    _userDetailError = null;
    _userDetail = null;
    notifyListeners();
    try {
      final AdminUserDetail result = await _service.getUserDetail(userId);
      if (token != _userDetailRequest) {
        return;
      }
      _userDetail = result;
    } on ApiException catch (error) {
      if (token != _userDetailRequest) {
        return;
      }
      _userDetailError = error.userMessage;
    } finally {
      if (token == _userDetailRequest) {
        _userDetailLoading = false;
        notifyListeners();
      }
    }
  }

  /// Gửi thông báo riêng; trả thông báo lỗi (null = thành công).
  Future<String?> notifyUser(AdminUser user, String message) async {
    if (_notifyUserBusy) {
      return 'Đang gửi thông báo...';
    }
    _notifyUserBusy = true;
    notifyListeners();
    try {
      await _service.notifyUser(user.id, message);
      return null;
    } on ApiException catch (error) {
      return error.userMessage;
    } finally {
      _notifyUserBusy = false;
      notifyListeners();
    }
  }

  /// Tải cấu hình Charles; [force] = bỏ qua cache trong bộ nhớ.
  Future<void> loadBotConfig({bool force = false}) async {
    if (!force && _botConfig != null) {
      return;
    }
    _botConfigLoading = true;
    _botConfigError = null;
    notifyListeners();
    try {
      _botConfig = await _service.getBotConfig();
    } on ApiException catch (error) {
      _botConfigError = error.userMessage;
    } finally {
      _botConfigLoading = false;
      notifyListeners();
    }
  }

  /// Lưu cấu hình Charles; trả thông báo lỗi (null = thành công).
  Future<String?> saveBotConfig({
    required String systemPrompt,
    required String model,
    required int maxRepliesPerUserPerHour,
  }) async {
    if (_botConfigSaving) {
      return 'Đang lưu cấu hình...';
    }
    _botConfigSaving = true;
    notifyListeners();
    try {
      _botConfig = await _service.saveBotConfig(
        systemPrompt: systemPrompt,
        model: model,
        maxRepliesPerUserPerHour: maxRepliesPerUserPerHour,
      );
      return null;
    } on ApiException catch (error) {
      return error.userMessage;
    } finally {
      _botConfigSaving = false;
      notifyListeners();
    }
  }

  /// Khôi phục prompt/model/giới hạn về mặc định backend cung cấp.
  Future<String?> restoreBotDefaults() async {
    final BotConfig? config = _botConfig;
    if (config == null) {
      await loadBotConfig(force: true);
      return _botConfig == null ? 'Chưa tải được cấu hình Charles' : null;
    }
    return saveBotConfig(
      systemPrompt: config.defaultSystemPrompt,
      model: config.defaultModel,
      maxRepliesPerUserPerHour: config.defaultMaxRepliesPerUserPerHour,
    );
  }

  /// Gọi `/bot/health` để kiểm tra cấu hình (không gọi AI).
  Future<String?> checkBotHealth() async {
    if (_botHealthChecking) {
      return null;
    }
    _botHealthChecking = true;
    notifyListeners();
    try {
      _botHealth = await _service.checkBotHealth();
      return null;
    } on ApiException catch (error) {
      return error.userMessage;
    } finally {
      _botHealthChecking = false;
      notifyListeners();
    }
  }

  /// Tải sức khỏe hệ thống; [silent] = làm mới nền (không bật loading).
  Future<void> loadSystemHealth({bool silent = false}) async {
    final int token = ++_healthRequest;
    if (!silent) {
      _healthLoading = true;
      _healthError = null;
      notifyListeners();
    }
    try {
      final SystemHealth result = await _service.getSystemHealth();
      if (token != _healthRequest) {
        return;
      }
      _health = result;
      _healthError = null;
    } on ApiException catch (error) {
      if (token != _healthRequest) {
        return;
      }
      _healthError = error.userMessage;
    } finally {
      if (token == _healthRequest) {
        _healthLoading = false;
        notifyListeners();
      }
    }
  }

  /// Lịch sử thông báo hệ thống (mới nhất trước).
  Future<void> loadAnnouncements({int page = 0, int size = 20}) async {
    _announcementsLoading = true;
    _announcementsError = null;
    notifyListeners();
    try {
      final PageData<AdminAnnouncement> result =
          await _service.getAnnouncements(page: page, size: size);
      _announcements = result.content;
      _announcementsTotal = result.totalElements;
    } on ApiException catch (error) {
      _announcementsError = error.userMessage;
    } finally {
      _announcementsLoading = false;
      notifyListeners();
    }
  }

  /// Tải CSV người dùng (bytes thô, giữ BOM UTF-8).
  Future<Uint8List> downloadUsersCsv() async {
    _exportBusy = true;
    notifyListeners();
    try {
      return await _service.downloadUsersCsv();
    } finally {
      _exportBusy = false;
      notifyListeners();
    }
  }

  /// Tải CSV số liệu 30 ngày (bytes thô, giữ BOM UTF-8).
  Future<Uint8List> downloadStatsCsv() async {
    _exportBusy = true;
    notifyListeners();
    try {
      return await _service.downloadStatsCsv();
    } finally {
      _exportBusy = false;
      notifyListeners();
    }
  }
}

/// Kết quả gửi thông báo hệ thống: thành công có [created], lỗi có [error].
class AnnouncementResult {
  const AnnouncementResult({this.created, this.error});

  final int? created;
  final String? error;

  bool get isSuccess => error == null;
}
