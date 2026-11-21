import '../utils/json_utils.dart';

/// Thống kê thật từ `GET /api/admin/stats?days=7|30`.
///
/// Khớp với `AdminStatsDTO` của backend: `summary`, `series`,
/// `topHashtags`, `topUsers`, `bot`.
class AdminStats {
  const AdminStats({
    this.summary = const AdminSummary(),
    this.series = const AdminSeries(),
    this.topHashtags = const <AdminTagCount>[],
    this.topUsers = const <AdminTopUser>[],
    this.bot = const AdminBotInfo(),
  });

  final AdminSummary summary;
  final AdminSeries series;
  final List<AdminTagCount> topHashtags;
  final List<AdminTopUser> topUsers;
  final AdminBotInfo bot;

  factory AdminStats.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> seriesJson = asMap(json['series']);
    return AdminStats(
      summary: AdminSummary.fromJson(asMap(json['summary'])),
      series: AdminSeries(
        newUsers: _parseDays(seriesJson['newUsers']),
        posts: _parseDays(seriesJson['posts']),
        messages: _parseDays(seriesJson['messages']),
      ),
      topHashtags: asList(json['topHashtags'])
          .whereType<Map>()
          .map((Map<dynamic, dynamic> item) =>
              AdminTagCount.fromJson(asMap(item)))
          .toList(growable: false),
      topUsers: asList(json['topUsers'])
          .whereType<Map>()
          .map((Map<dynamic, dynamic> item) =>
              AdminTopUser.fromJson(asMap(item)))
          .toList(growable: false),
      bot: AdminBotInfo.fromJson(asMap(json['bot'])),
    );
  }

  static List<AdminDayCount> _parseDays(dynamic value) {
    return asList(value)
        .whereType<Map>()
        .map(
            (Map<dynamic, dynamic> item) => AdminDayCount.fromJson(asMap(item)))
        .toList(growable: false);
  }

  /// Giữ nguyên số liệu, chỉ thay trạng thái bot sau khi bật/tắt thành công.
  AdminStats copyWithBot(AdminBotInfo value) {
    return AdminStats(
      summary: summary,
      series: series,
      topHashtags: topHashtags,
      topUsers: topUsers,
      bot: value,
    );
  }
}

/// Số liệu tổng hợp (mọi thời điểm + hôm nay).
class AdminSummary {
  const AdminSummary({
    this.totalUsers = 0,
    this.onlineUsers = 0,
    this.newUsersToday = 0,
    this.totalPosts = 0,
    this.postsToday = 0,
    this.totalMessages = 0,
    this.messagesToday = 0,
    this.totalRooms = 0,
    this.totalComments = 0,
    this.totalReactions = 0,
  });

  final int totalUsers;
  final int onlineUsers;
  final int newUsersToday;
  final int totalPosts;
  final int postsToday;
  final int totalMessages;
  final int messagesToday;
  final int totalRooms;
  final int totalComments;
  final int totalReactions;

  factory AdminSummary.fromJson(Map<String, dynamic> json) {
    return AdminSummary(
      totalUsers: asInt(json['totalUsers']),
      onlineUsers: asInt(json['onlineUsers']),
      newUsersToday: asInt(json['newUsersToday']),
      totalPosts: asInt(json['totalPosts']),
      postsToday: asInt(json['postsToday']),
      totalMessages: asInt(json['totalMessages']),
      messagesToday: asInt(json['messagesToday']),
      totalRooms: asInt(json['totalRooms']),
      totalComments: asInt(json['totalComments']),
      totalReactions: asInt(json['totalReactions']),
    );
  }
}

/// Ba chuỗi số liệu theo ngày; mỗi chuỗi đủ N ngày, ngày trống = 0.
class AdminSeries {
  const AdminSeries({
    this.newUsers = const <AdminDayCount>[],
    this.posts = const <AdminDayCount>[],
    this.messages = const <AdminDayCount>[],
  });

  final List<AdminDayCount> newUsers;
  final List<AdminDayCount> posts;
  final List<AdminDayCount> messages;
}

/// Một điểm dữ liệu theo ngày; `date` có dạng `dd/MM`.
class AdminDayCount {
  const AdminDayCount({required this.date, required this.count});

  final String date;
  final int count;

  factory AdminDayCount.fromJson(Map<String, dynamic> json) {
    return AdminDayCount(
      date: asString(json['date']) ?? '',
      count: asInt(json['count']),
    );
  }
}

/// Hashtag thịnh hành kèm số lượt dùng.
class AdminTagCount {
  const AdminTagCount({required this.name, required this.count});

  final String name;
  final int count;

  factory AdminTagCount.fromJson(Map<String, dynamic> json) {
    return AdminTagCount(
      name: asString(json['name']) ?? '',
      count: asInt(json['count']),
    );
  }
}

/// Người dùng nổi bật theo tổng số bài viết + tin nhắn.
class AdminTopUser {
  const AdminTopUser({
    required this.id,
    required this.username,
    this.posts = 0,
    this.messages = 0,
  });

  final String id;
  final String username;
  final int posts;
  final int messages;

  int get total => posts + messages;

  String get displayName => username.trim().isEmpty ? 'Người dùng' : username;

  factory AdminTopUser.fromJson(Map<String, dynamic> json) {
    return AdminTopUser(
      id: asString(json['id']) ?? '',
      username: asString(json['username']) ?? '',
      posts: asInt(json['posts']),
      messages: asInt(json['messages']),
    );
  }
}

/// Trạng thái và bộ đếm thật của chatbot Charles.
class AdminBotInfo {
  const AdminBotInfo({
    this.enabled = false,
    this.repliesTotal = 0,
    this.estimatedTokens = 0,
  });

  final bool enabled;
  final int repliesTotal;
  final int estimatedTokens;

  factory AdminBotInfo.fromJson(Map<String, dynamic> json) {
    return AdminBotInfo(
      enabled: asBool(json['enabled']),
      repliesTotal: asInt(json['repliesTotal']),
      estimatedTokens: asInt(json['estimatedTokens']),
    );
  }
}

/// Người dùng từ `GET /api/admin/users` (khớp `AdminUserDTO`).
class AdminUser {
  const AdminUser({
    required this.id,
    required this.username,
    this.email,
    this.avatarUrl,
    this.role = 'USER',
    this.isOnline = false,
    this.isActive = true,
    this.isBanned = false,
    this.createdAt,
    this.lastSeen,
  });

  final String id;
  final String username;
  final String? email;
  final String? avatarUrl;
  final String role;
  final bool isOnline;

  /// `false` khi tài khoản chưa xác thực email (hoặc đã bị ẩn danh).
  final bool isActive;
  final bool isBanned;
  final DateTime? createdAt;
  final DateTime? lastSeen;

  bool get isAdmin => role.trim().toUpperCase() == 'ADMIN';

  /// Tài khoản đã bị ẩn danh bởi admin (username `deleted_<uuid8>`).
  bool get isDeleted => username.trim().toLowerCase().startsWith('deleted_');

  /// Tài khoản tồn tại nhưng chưa kích hoạt/xác thực.
  bool get isUnverified => !isActive && !isBanned && !isDeleted;

  String get displayName =>
      username.trim().isEmpty ? 'Người dùng' : username.trim();

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    final String? role = asString(json['role']);
    return AdminUser(
      id: asString(json['id']) ?? '',
      username: asString(json['username']) ?? '',
      email: asString(json['email']),
      avatarUrl: asString(json['avatar_url']) ?? asString(json['avatarUrl']),
      role: role == null || role.trim().isEmpty ? 'USER' : role,
      isOnline: asBool(
        json['is_online'],
        fallback: asBool(json['_online'], fallback: asBool(json['online'])),
      ),
      isActive: asBool(
        json['is_active'],
        fallback: asBool(
          json['_active'],
          fallback: asBool(json['active'], fallback: true),
        ),
      ),
      isBanned: asBool(
        json['is_banned'],
        fallback: asBool(json['_banned'], fallback: asBool(json['banned'])),
      ),
      createdAt: parseApiDate(json['created_at']),
      lastSeen: parseApiDate(json['last_seen']),
    );
  }

  AdminUser copyWith({String? role, bool? isActive, bool? isBanned}) {
    return AdminUser(
      id: id,
      username: username,
      email: email,
      avatarUrl: avatarUrl,
      role: role ?? this.role,
      isOnline: isOnline,
      isActive: isActive ?? this.isActive,
      isBanned: isBanned ?? this.isBanned,
      createdAt: createdAt,
      lastSeen: lastSeen,
    );
  }
}

/// Phòng chat từ `GET /api/admin/rooms` (khớp `AdminRoomDTO`).
class AdminRoom {
  const AdminRoom({
    required this.id,
    this.type = 'DIRECT',
    this.title,
    this.avatarUrl,
    this.createdBy,
    this.createdAt,
    this.memberCount = 0,
    this.messageCount = 0,
    this.lastMessageAt,
  });

  final String id;
  final String type;
  final String? title;
  final String? avatarUrl;
  final String? createdBy;
  final DateTime? createdAt;
  final int memberCount;
  final int messageCount;
  final DateTime? lastMessageAt;

  bool get isGroup => type.trim().toUpperCase() == 'GROUP';

  String get displayName =>
      (title ?? '').trim().isEmpty ? 'Phòng chat' : title!.trim();

  factory AdminRoom.fromJson(Map<String, dynamic> json) {
    return AdminRoom(
      id: asString(json['id']) ?? '',
      type: asString(json['type']) ??
          asString(json['conversation_type']) ??
          'DIRECT',
      title: asString(json['title']),
      avatarUrl: asString(json['avatar_url']) ?? asString(json['avatarUrl']),
      createdBy: asString(json['created_by']) ?? asString(json['createdBy']),
      createdAt: parseApiDate(json['created_at']),
      memberCount: asInt(
        json['member_count'],
        fallback: asInt(json['memberCount']),
      ),
      messageCount: asInt(
        json['message_count'],
        fallback: asInt(json['messageCount']),
      ),
      lastMessageAt: parseApiDate(json['last_message_at']) ??
          parseApiDate(json['lastMessageAt']),
    );
  }
}

/// Trạng thái xử lý báo cáo vi phạm (khớp enum `ReportStatus` của backend).
enum AdminReportStatus {
  pending('PENDING', 'Chờ xử lý'),
  resolved('RESOLVED', 'Đã xử lý'),
  dismissed('DISMISSED', 'Bỏ qua'),
  unknown('UNKNOWN', 'Không rõ');

  const AdminReportStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  bool get isPending => this == AdminReportStatus.pending;

  static AdminReportStatus fromApi(String? raw) {
    switch ((raw ?? '').trim().toUpperCase()) {
      case 'PENDING':
        return AdminReportStatus.pending;
      case 'RESOLVED':
        return AdminReportStatus.resolved;
      case 'DISMISSED':
        return AdminReportStatus.dismissed;
      default:
        return AdminReportStatus.unknown;
    }
  }
}

/// Loại đối tượng bị báo cáo (khớp enum `ReportTargetType` của backend).
enum AdminReportTarget {
  post('POST', 'Bài viết'),
  comment('COMMENT', 'Bình luận'),
  user('USER', 'Tài khoản'),
  unknown('UNKNOWN', 'Khác');

  const AdminReportTarget(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static AdminReportTarget fromApi(String? raw) {
    switch ((raw ?? '').trim().toUpperCase()) {
      case 'POST':
        return AdminReportTarget.post;
      case 'COMMENT':
        return AdminReportTarget.comment;
      case 'USER':
        return AdminReportTarget.user;
      default:
        return AdminReportTarget.unknown;
    }
  }
}

/// Bài viết trong bảng kiểm duyệt (khớp `AdminPostDTO`, gồm cả bài đã gỡ).
class AdminPost {
  const AdminPost({
    required this.id,
    this.contentExcerpt = '',
    this.authorId,
    this.authorUsername,
    this.createdAt,
    this.reactionCount = 0,
    this.commentCount = 0,
    this.isDeleted = false,
  });

  final String id;
  final String contentExcerpt;
  final String? authorId;
  final String? authorUsername;
  final DateTime? createdAt;
  final int reactionCount;
  final int commentCount;
  final bool isDeleted;

  /// Tên tác giả hiển thị; bài của tài khoản đã ẩn danh có thể không còn tên.
  String get authorName {
    final String value = (authorUsername ?? '').trim();
    return value.isEmpty ? 'Người dùng' : value;
  }

  /// Nội dung rút gọn; bài chỉ có media sẽ hiển thị nhãn thay thế.
  String get displayContent {
    final String value = contentExcerpt.trim();
    return value.isEmpty ? '(Bài viết không có nội dung chữ)' : value;
  }

  factory AdminPost.fromJson(Map<String, dynamic> json) {
    return AdminPost(
      id: asString(json['id']) ?? '',
      contentExcerpt: asString(json['content_excerpt']) ??
          asString(json['contentExcerpt']) ??
          '',
      authorId: asString(json['author_id']) ?? asString(json['authorId']),
      authorUsername:
          asString(json['author_username']) ?? asString(json['authorUsername']),
      createdAt:
          parseApiDate(json['created_at']) ?? parseApiDate(json['createdAt']),
      reactionCount: asInt(
        json['reaction_count'],
        fallback: asInt(json['reactionCount']),
      ),
      commentCount: asInt(
        json['comment_count'],
        fallback: asInt(json['commentCount']),
      ),
      isDeleted:
          asBool(json['is_deleted'], fallback: asBool(json['isDeleted'])),
    );
  }
}

/// Báo cáo vi phạm trả cho trang quản trị (khớp `ReportResponseDTO`).
class AdminReport {
  const AdminReport({
    required this.id,
    this.reporterId,
    this.reporterUsername,
    this.targetType = AdminReportTarget.unknown,
    this.targetId,
    this.targetExcerpt,
    this.targetOwner,
    this.reason = '',
    this.status = AdminReportStatus.unknown,
    this.handledBy,
    this.handledByUsername,
    this.handledAt,
    this.createdAt,
  });

  final String id;
  final String? reporterId;
  final String? reporterUsername;
  final AdminReportTarget targetType;
  final String? targetId;
  final String? targetExcerpt;
  final String? targetOwner;
  final String reason;
  final AdminReportStatus status;
  final String? handledBy;
  final String? handledByUsername;
  final DateTime? handledAt;
  final DateTime? createdAt;

  /// Tên người báo cáo hiển thị trên hàng đợi.
  String get reporterName {
    final String value = (reporterUsername ?? '').trim();
    return value.isEmpty ? 'Người dùng ẩn danh' : value;
  }

  /// Tên tác giả của nội dung bị báo cáo (nếu backend còn xác định được).
  String get targetOwnerName {
    final String value = (targetOwner ?? '').trim();
    return value.isEmpty ? 'Không xác định' : value;
  }

  /// Trích đoạn nội dung/đối tượng bị báo cáo.
  String get displayTarget {
    final String value = (targetExcerpt ?? '').trim();
    return value.isEmpty ? 'Đối tượng không còn tồn tại' : value;
  }

  /// Lý do báo cáo; backend bắt buộc có nhưng vẫn phòng dữ liệu cũ.
  String get displayReason {
    final String value = reason.trim();
    return value.isEmpty ? 'Không có lý do' : value;
  }

  /// Chỉ bài viết/bình luận mới gỡ được nội dung (USER phải khóa tài khoản).
  bool get canRemoveTarget => targetType != AdminReportTarget.user;

  factory AdminReport.fromJson(Map<String, dynamic> json) {
    return AdminReport(
      id: asString(json['id']) ?? '',
      reporterId: asString(json['reporter_id']) ?? asString(json['reporterId']),
      reporterUsername: asString(json['reporter_username']) ??
          asString(json['reporterUsername']),
      targetType: AdminReportTarget.fromApi(
        asString(json['target_type']) ?? asString(json['targetType']),
      ),
      targetId: asString(json['target_id']) ?? asString(json['targetId']),
      targetExcerpt:
          asString(json['target_excerpt']) ?? asString(json['targetExcerpt']),
      targetOwner:
          asString(json['target_owner']) ?? asString(json['targetOwner']),
      reason: asString(json['reason']) ?? '',
      status: AdminReportStatus.fromApi(asString(json['status'])),
      handledBy: asString(json['handled_by']) ?? asString(json['handledBy']),
      handledByUsername: asString(json['handled_by_username']) ??
          asString(json['handledByUsername']),
      handledAt:
          parseApiDate(json['handled_at']) ?? parseApiDate(json['handledAt']),
      createdAt:
          parseApiDate(json['created_at']) ?? parseApiDate(json['createdAt']),
    );
  }
}

/// Một dòng nhật ký thao tác quản trị (khớp `AdminAuditLogDTO`).
class AdminAuditLog {
  const AdminAuditLog({
    required this.id,
    this.adminId,
    this.adminUsername,
    this.action = '',
    this.targetType,
    this.targetId,
    this.detail,
    this.createdAt,
  });

  final String id;
  final String? adminId;
  final String? adminUsername;
  final String action;
  final String? targetType;
  final String? targetId;
  final String? detail;
  final DateTime? createdAt;

  /// Tên admin hiển thị; tài khoản đã bị ẩn danh có thể không còn username.
  String get adminName {
    final String value = (adminUsername ?? '').trim();
    return value.isEmpty ? 'Quản trị viên' : value;
  }

  factory AdminAuditLog.fromJson(Map<String, dynamic> json) {
    return AdminAuditLog(
      id: asString(json['id']) ?? '',
      adminId: asString(json['admin_id']) ?? asString(json['adminId']),
      adminUsername:
          asString(json['admin_username']) ?? asString(json['adminUsername']),
      action: asString(json['action']) ?? '',
      targetType: asString(json['target_type']) ?? asString(json['targetType']),
      targetId: asString(json['target_id']) ?? asString(json['targetId']),
      detail: asString(json['detail']),
      createdAt:
          parseApiDate(json['created_at']) ?? parseApiDate(json['createdAt']),
    );
  }
}

/// Thống kê của một người dùng (`GET /api/admin/users/{id}/detail`).
class AdminUserStats {
  const AdminUserStats({
    this.posts = 0,
    this.comments = 0,
    this.messages = 0,
    this.friends = 0,
    this.reportsReceived = 0,
    this.reportsSent = 0,
    this.lastSeen,
    this.createdAt,
  });

  final int posts;
  final int comments;
  final int messages;
  final int friends;
  final int reportsReceived;
  final int reportsSent;
  final DateTime? lastSeen;
  final DateTime? createdAt;

  factory AdminUserStats.fromJson(Map<String, dynamic> json) {
    return AdminUserStats(
      posts: asInt(json['posts']),
      comments: asInt(json['comments']),
      messages: asInt(json['messages']),
      friends: asInt(json['friends']),
      reportsReceived: asInt(json['reports_received']),
      reportsSent: asInt(json['reports_sent']),
      lastSeen: parseApiDate(json['last_seen']),
      createdAt: parseApiDate(json['created_at']),
    );
  }
}

/// Một hoạt động gần nhất trên trang chi tiết người dùng.
class AdminActivityItem {
  const AdminActivityItem({
    this.actionType = '',
    this.preview = '',
    this.createdAt,
  });

  final String actionType;
  final String preview;
  final DateTime? createdAt;

  bool get isPost => actionType == 'POST';
  bool get isComment => actionType == 'COMMENT';
  bool get isReaction => actionType == 'REACTION';
  bool get isFriendRequest => actionType == 'FRIEND_REQUEST';

  factory AdminActivityItem.fromJson(Map<String, dynamic> json) {
    return AdminActivityItem(
      actionType: (asString(json['action_type']) ?? '').toUpperCase(),
      preview: asString(json['target_preview']) ?? '',
      createdAt: parseApiDate(json['created_at']),
    );
  }
}

/// Hồ sơ + thống kê + hoạt động gần nhất của một người dùng.
class AdminUserDetail {
  const AdminUserDetail({
    required this.profile,
    this.stats = const AdminUserStats(),
    this.recentActivities = const <AdminActivityItem>[],
  });

  final AdminUser profile;
  final AdminUserStats stats;
  final List<AdminActivityItem> recentActivities;

  factory AdminUserDetail.fromJson(Map<String, dynamic> json) {
    return AdminUserDetail(
      profile: AdminUser.fromJson(asMap(json['profile'])),
      stats: AdminUserStats.fromJson(asMap(json['stats'])),
      recentActivities: asList(json['recent_activities'])
          .whereType<Map>()
          .map((Map<dynamic, dynamic> item) =>
              AdminActivityItem.fromJson(asMap(item)))
          .toList(growable: false),
    );
  }
}

/// Cấu hình chatbot Charles (`GET/PUT /api/admin/bot/config`).
class BotConfig {
  const BotConfig({
    this.systemPrompt = '',
    this.model = '',
    this.maxRepliesPerUserPerHour = 20,
    this.enabled = true,
    this.defaultSystemPrompt = '',
    this.defaultModel = '',
    this.defaultMaxRepliesPerUserPerHour = 20,
    this.modelRestartRequired = true,
  });

  final String systemPrompt;
  final String model;
  final int maxRepliesPerUserPerHour;
  final bool enabled;
  final String defaultSystemPrompt;
  final String defaultModel;
  final int defaultMaxRepliesPerUserPerHour;
  final bool modelRestartRequired;

  factory BotConfig.fromJson(Map<String, dynamic> json) {
    return BotConfig(
      systemPrompt: asString(json['system_prompt']) ?? '',
      model: asString(json['model']) ?? '',
      maxRepliesPerUserPerHour: asInt(
        json['max_replies_per_user_per_hour'],
        fallback: 20,
      ),
      enabled: asBool(json['enabled'], fallback: true),
      defaultSystemPrompt: asString(json['default_system_prompt']) ?? '',
      defaultModel: asString(json['default_model']) ?? '',
      defaultMaxRepliesPerUserPerHour: asInt(
        json['default_max_replies_per_user_per_hour'],
        fallback: 20,
      ),
      modelRestartRequired:
          asBool(json['model_restart_required'], fallback: true),
    );
  }

  /// Bản sao dùng cho nút "Khôi phục mặc định".
  BotConfig withDefaults() {
    return BotConfig(
      systemPrompt: defaultSystemPrompt,
      model: defaultModel,
      maxRepliesPerUserPerHour: defaultMaxRepliesPerUserPerHour,
      enabled: enabled,
      defaultSystemPrompt: defaultSystemPrompt,
      defaultModel: defaultModel,
      defaultMaxRepliesPerUserPerHour: defaultMaxRepliesPerUserPerHour,
      modelRestartRequired: modelRestartRequired,
    );
  }
}

/// Trạng thái Charles từ `GET /api/admin/bot/health`.
class BotHealth {
  const BotHealth({
    this.enabled = false,
    this.model = '',
    this.apiKeyConfigured = false,
    this.status = '',
    this.message = '',
    this.checkedAt,
  });

  final bool enabled;
  final String model;
  final bool apiKeyConfigured;
  final String status;
  final String message;
  final DateTime? checkedAt;

  bool get isOk => status == 'OK';

  factory BotHealth.fromJson(Map<String, dynamic> json) {
    return BotHealth(
      enabled: asBool(json['enabled']),
      model: asString(json['model']) ?? '',
      apiKeyConfigured: asBool(json['api_key_configured']),
      status: asString(json['status']) ?? '',
      message: asString(json['message']) ?? '',
      checkedAt: parseApiDate(json['checked_at']),
    );
  }
}

/// Trạng thái kết nối DB trong `GET /api/admin/system/health`.
class AdminDbHealth {
  const AdminDbHealth({
    this.up = false,
    this.latencyMs = 0,
    this.message = '',
  });

  final bool up;
  final int latencyMs;
  final String message;

  factory AdminDbHealth.fromJson(Map<String, dynamic> json) {
    return AdminDbHealth(
      up: asBool(json['up']),
      latencyMs: asInt(json['latency_ms']),
      message: asString(json['message']) ?? '',
    );
  }
}

/// Sức khỏe hệ thống (`GET /api/admin/system/health`).
class SystemHealth {
  const SystemHealth({
    this.apiLevel = 0,
    this.db = const AdminDbHealth(),
    this.websocketConnections = 0,
    this.messagesLastHour = 0,
    this.jvmUsedMb = 0,
    this.jvmMaxMb = 0,
    this.uptimeSeconds = 0,
    this.bot = const BotHealth(),
    this.checkedAt,
  });

  final int apiLevel;
  final AdminDbHealth db;
  final int websocketConnections;
  final int messagesLastHour;
  final int jvmUsedMb;
  final int jvmMaxMb;
  final int uptimeSeconds;
  final BotHealth bot;
  final DateTime? checkedAt;

  /// Tỷ lệ bộ nhớ JVM đã dùng (0..1); max = 0 thì trả 0.
  double get memoryRatio {
    if (jvmMaxMb <= 0) {
      return 0;
    }
    final double ratio = jvmUsedMb / jvmMaxMb;
    return ratio < 0 ? 0 : (ratio > 1 ? 1 : ratio);
  }

  factory SystemHealth.fromJson(Map<String, dynamic> json) {
    return SystemHealth(
      apiLevel: asInt(json['api_level']),
      db: AdminDbHealth.fromJson(asMap(json['db'])),
      websocketConnections: asInt(json['websocket_connections']),
      messagesLastHour: asInt(json['messages_last_hour']),
      jvmUsedMb: asInt(json['jvm_used_mb']),
      jvmMaxMb: asInt(json['jvm_max_mb']),
      uptimeSeconds: asInt(json['uptime_seconds']),
      bot: BotHealth.fromJson(asMap(json['bot'])),
      checkedAt: parseApiDate(json['checked_at']),
    );
  }
}

/// Một dòng lịch sử thông báo hệ thống (`GET /api/admin/announcements`).
class AdminAnnouncement {
  const AdminAnnouncement({
    required this.id,
    this.adminId,
    this.adminUsername,
    this.message = '',
    this.recipients = 0,
    this.createdAt,
  });

  final String id;
  final String? adminId;
  final String? adminUsername;
  final String message;
  final int recipients;
  final DateTime? createdAt;

  String get adminName {
    final String value = (adminUsername ?? '').trim();
    return value.isEmpty ? 'Quản trị viên' : value;
  }

  factory AdminAnnouncement.fromJson(Map<String, dynamic> json) {
    return AdminAnnouncement(
      id: asString(json['id']) ?? '',
      adminId: asString(json['admin_id']),
      adminUsername: asString(json['admin_username']),
      message: asString(json['message']) ?? '',
      recipients: asInt(json['recipients']),
      createdAt: parseApiDate(json['created_at']),
    );
  }
}
