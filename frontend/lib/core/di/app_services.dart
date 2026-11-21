import 'dart:async';

import 'package:http/http.dart' as http;

import '../api/api_client.dart';
import '../storage/preferences_store.dart';
import '../../navigation/app_navigator.dart';
import '../../services/admin_service.dart';
import '../../services/activity_service.dart';
import '../../services/auth_service.dart';
import '../../services/block_service.dart';
import '../../services/chat_service.dart';
import '../../services/file_upload_service.dart';
import '../../services/friendship_service.dart';
import '../../services/interaction_service.dart';
import '../../services/notification_service.dart';
import '../../services/post_service.dart';
import '../../services/report_service.dart';
import '../../services/user_service.dart';
import '../../state/messages_controller.dart';
import '../../state/notifications_controller.dart';
import '../../state/session_controller.dart';
import '../../state/settings_controller.dart';
import '../../state/users_directory.dart';

/// "Service locator" thủ công của ứng dụng: tạo một lần ở `main()` và chia sẻ
/// qua `AppScope`, tránh phụ thuộc thư viện DI bên ngoài.
class AppServices {
  AppServices._({
    required this.apiClient,
    required this.session,
    required this.authService,
    required this.userService,
    required this.postService,
    required this.reportService,
    required this.blockService,
    required this.friendshipService,
    required this.interactionService,
    required this.chatService,
    required this.notificationService,
    required this.fileUploadService,
    required this.adminService,
    required this.activityService,
    required this.notifications,
    required this.messages,
    required this.settings,
    required this.usersDirectory,
    required this.preferencesStore,
  });

  final ApiClient apiClient;
  final SessionController session;
  final AuthService authService;
  final UserService userService;
  final PostService postService;
  final ReportService reportService;
  final BlockService blockService;
  final FriendshipService friendshipService;
  final InteractionService interactionService;

  /// Chat & notification gọi REST (backend đã có API); file upload dùng multipart.
  final ChatService chatService;
  final NotificationService notificationService;
  final FileUploadService fileUploadService;
  final AdminService adminService;
  final ActivityService activityService;

  /// Controller dùng chung cho màn Thông báo và badge trên chuông app bar.
  final NotificationsController notifications;

  /// Controller dùng chung cho danh sách hội thoại, badge tin nhắn và ChatPage.
  final MessagesController messages;

  final SettingsController settings;
  final UsersDirectory usersDirectory;
  final PreferencesStore preferencesStore;

  static Future<AppServices> bootstrap() => _build();

  /// Dựng bộ service với HTTP client giả cho widget/unit test: không gọi mạng
  /// thật nhưng vẫn khôi phục phiên từ `shared_preferences` như lúc chạy app.
  static Future<AppServices> bootstrapForTest(http.Client httpClient) =>
      _build(httpClient: httpClient);

  static Future<AppServices> _build({http.Client? httpClient}) async {
    final PreferencesStore store = await PreferencesStore.create();
    final SessionController session = SessionController(store: store);
    final ApiClient api = ApiClient(
      headersProvider: () => session.authHeaders,
      httpClient: httpClient,
    );
    final AuthService authService = AuthService(api);
    final UserService userService = UserService(api);
    final UsersDirectory usersDirectory = UsersDirectory(userService);
    final SettingsController settings = SettingsController(store)..load();
    final NotificationService notificationService = ApiNotificationService(api);
    final NotificationsController notifications =
        NotificationsController(notificationService);
    final ChatService chatService = ApiChatService(api, session);
    final MessagesController messages = MessagesController(chatService);

    session.attach(
      authService: authService,
      userService: userService,
      onSessionCleared: () {
        usersDirectory.clear();
        notifications.clear();
        messages.clear();
      },
    );

    // Xử lý 401 tập trung: token hết hạn ở bất kỳ endpoint nào cũng đưa người
    // dùng về màn hình đăng nhập kèm thông báo, thay vì mỗi màn hình tự xử lý.
    api.onUnauthorized = () {
      unawaited(session.handleUnauthorized());
      AppNavigator.popToRoot();
    };

    await session.restore();

    return AppServices._(
      apiClient: api,
      session: session,
      authService: authService,
      userService: userService,
      postService: PostService(api),
      reportService: ReportService(api),
      blockService: BlockService(api),
      friendshipService: FriendshipService(api),
      interactionService: InteractionService(api),
      chatService: chatService,
      notificationService: notificationService,
      fileUploadService: FileUploadService(api),
      adminService: AdminService(api),
      activityService: ActivityService(api),
      notifications: notifications,
      messages: messages,
      settings: settings,
      usersDirectory: usersDirectory,
      preferencesStore: store,
    );
  }

  void dispose() {
    messages.dispose();
    apiClient.dispose();
    usersDirectory.dispose();
    notifications.dispose();
    settings.dispose();
    session.dispose();
  }
}
