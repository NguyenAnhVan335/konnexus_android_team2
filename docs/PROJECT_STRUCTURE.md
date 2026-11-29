# Konnexus — Project Structure & Working Notes

> Mục đích: tài liệu "bootstrap" cho các phiên làm việc sau. Đọc file này trước khi
> sửa code để biết dự án gồm những gì, luồng dữ liệu đi qua đâu, và các lỗi đang
> được xử lý theo thứ tự nào.
>
> Cập nhật lần cuối: 21/11/2026.

## 1. Tổng quan

Konnexus là một mạng xã hội mini gồm 2 phần nằm trong cùng repo:

| Thành phần | Công nghệ | Thư mục | Cổng mặc định |
|---|---|---|---|
| Backend (BE) | Quarkus 3.40.1, Java 17, Hibernate ORM Panache, PostgreSQL (Neon), JWT, WebSocket Next, Cloudinary, LangChain4j (Groq) | `src/main/java`, `src/main/resources` | `8080` |
| Frontend (FE) | Flutter (Dart >= 3.4), Material 3, `http`, `shared_preferences`, `cached_network_image`, `share_plus`, `image_picker`, `url_launcher` | `frontend/lib` | — |
| Tài liệu | Báo cáo triển khai FE, ghi chú build, tài liệu nhóm | `docs` | — |

Không có thư viện quản lý state bên ngoài (Bloc/Riverpod/Provider): FE dùng
`ChangeNotifier` + `ListenableBuilder` + một `InheritedWidget` (`AppScope`) làm
service locator.

## 2. Cấu trúc thư mục

```
konnexus_android_team2/
├─ pom.xml                     # Maven / Quarkus backend
├─ mvnw.cmd                    # Wrapper build BE trên Windows
├─ backend.log, backend.err.log# Log chạy BE gần nhất (có thể rỗng)
├─ src/main/java/com/meta/junior/
│  ├─ controller/              # JAX-RS resources (REST + admin + auth)
│  ├─ service/                 # Nghiệp vụ; impl/ cho Post service
│  ├─ repository/              # Panache repositories
│  ├─ entity/                  # JPA entities
│  ├─ dto/                     # Request/response DTO (social_media, chat, ...)
│  ├─ common/                  # Enum, ApiResponse, util
│  ├─ exception/               # ApiException + ExceptionMapper
│  ├─ websocket/               # ChatWebSocket + filter gắn JWT từ query
│  └─ group/                   # GroupActorProvider
├─ src/main/resources/
│  ├─ application.properties   # Cấu hình DB, JWT, CORS, Cloudinary, AI
│  └─ jwt/                     # private/public key ký & xác thực JWT
├─ src/test/java/...           # GroupApiTest
├─ docs/
│  ├─ PROJECT_STRUCTURE.md     # (file này)
│  ├─ FE_IMPLEMENTATION_REPORT.md
│  ├─ note.txt                 # Lệnh build/cài APK, biến môi trường BE
│  └─ groups/, tailieu/
└─ frontend/
   ├─ pubspec.yaml             # dependency + khai báo asset ảnh (assets/images)
   ├─ analysis_options.yaml    # flutter_lints + luật riêng (xem §5)
   ├─ test/                    # api_client_test.dart, models_test.dart
   ├─ assets/images/           # logoKonnexus.png (logo thương hiệu cho AppLogo)
   ├─ android/                 # manifest, gradle, res/ (icon launcher adaptive)
   └─ lib/
      ├─ main.dart             # bootstrap AppServices -> runApp
      ├─ app.dart              # MaterialApp, theme, AppGate (login/MainShell)
      ├─ config/api_config.dart
      ├─ core/
      │  ├─ api/               # ApiClient, ApiException
      │  ├─ auth/jwt_utils.dart
      │  ├─ di/                # AppServices (service locator), AppScope
      │  └─ storage/           # PreferencesStore (token, cache user, cài đặt)
      ├─ models/               # Post, User, Comment, Chat, Notification, ...
      ├─ services/             # Lớp gọi REST (mỗi service nhận ApiClient)
      ├─ state/                # ChangeNotifier controllers
      ├─ navigation/           # AppRoutes, AppRouter, AppArguments, AppNavigator
      ├─ features/             # Màn hình theo tính năng (xem §4.3)
      ├─ widgets/              # Widget dùng chung (PostCard, AppBar, AppLogo, ...)
      ├─ theme/                # AppColors, AppSpacing, AppTheme
      └─ utils/                # validators, formatters, json_utils, share_utils
```

## 3. Backend

### 3.1 Cấu hình & biến môi trường

`src/main/resources/application.properties` đọc các biến sau (không commit giá trị thật):

| Biến | Ý nghĩa |
|---|---|
| `DB_USERNAME`, `DB_PASSWORD`, `DB_JDBC_URL` | Kết nối PostgreSQL/Neon |
| `CLOUDINARY_URL` | `cloudinary://api_key:api_secret@cloud_name` |
| `JWT_PRIVATE_KEY_LOCATION`, `JWT_PUBLIC_KEY_LOCATION`, `JWT_ISSUER` | JWT (mặc định `jwt/privateKey.pem`, `jwt/publicKey.pem`, `konnexus-jwt`) |
| `JWT_TTL_SECONDS` | Thời hạn token, mặc định `604800` (7 ngày) — `app.jwt.ttl-seconds` |
| `REQUIRE_EMAIL_VERIFICATION` | Mặc định `true`; đặt `false` để bỏ bước xác thực email khi demo (`app.auth.require-email-verification`) |
| `SQL_LOG` | Bật/tắt log SQL Hibernate, mặc định `false` |
| `GROQ_API_KEY` | Chatbot "Charles" qua Groq/OpenAI-compatible API |
| `GROQ_MODEL` | Model Groq, mặc định `openai/gpt-oss-120b` (model cũ `llama-3.3-70b-versatile` đã bị gỡ) |

Cấu hình khác: `quarkus.http.cors.*` mở cho mọi origin; Hibernate
`schema-management.strategy=update`; giới hạn body request upload đặt
`quarkus.http.limits.max-body-size=200M` (200 MB).

### 3.2 Phân lớp & luồng

`Controller` (nhận JWT qua `JsonWebToken.getSubject()` = user UUID) → `Service`
(nghiệp vụ + `@Transactional`) → `Repository` (Panache) → `Entity`.

- Bảo mật: hầu hết controller gắn `@Authenticated`; lớp `@Path` gốc thường đã
  gắn sẵn nên từng method không cần lặp lại.
- Lỗi: `ApiException` + `ApiExceptionMapper` trả JSON `{message, code?}`; các
  controller cũ trả `Response.status(...).entity(Map.of("message", ...))`.

### 3.3 API chính (đường dẫn đã kiểm tra trong code)

| Nhóm | Endpoint tiêu biểu |
|---|---|
| Auth | `POST /api/auth/login`, `POST /api/auth/register`, `GET /api/auth/verify?token=`, `POST /api/auth/forgot-password` (`{email}`), `POST /api/auth/reset-password` (`{token, new_password}`) |
| Upload | `POST /api/upload` — multipart, field tên `file`, trả `{"url": "..."}` |
| User | `GET /api/users`, `PUT/DELETE /api/users/{id}`, `GET /api/users/search?keyword=`, `PUT /api/users/status?online=` |
| Post | `POST/GET /api/v1/posts`; `GET /api/v1/posts/{id}`, `/feed`, `/user/{userId}`, `/trending`; `PUT/DELETE /api/v1/posts/{id}`; `GET /api/v1/posts/search`, `/tags/{tagName}` |
| Interaction | `POST /api/v1/posts/{postId}/reactions`; `POST/GET /api/v1/posts/{postId}/comments`; `PUT/DELETE /api/v1/posts/comments/{commentId}`; `POST/GET .../comments/{commentId}/reactions` |
| Notification | `GET/POST/PUT/DELETE /api/v1/notifications` (DTO trong body cho PUT/DELETE) |
| Friendship | `/api/friends/...`: gửi/duyệt/từ chối/huỷ lời mời, danh sách bạn, trạng thái quan hệ |
| Chat REST | `GET /api/conversations` (trả `ConversationSummaryDTO`), `POST /api/conversations`, `POST /api/conversations/direct/{userId}`, `POST /api/conversations/{id}/read`, `GET /api/conversations/{id}/members`, `GET /api/conversations/{id}/online-users`, `GET /api/messages/{conversation_id}?page&size`, `POST /api/messages`, `GET /api/messages/recent/{id}`; quản lý nhóm: `PUT/DELETE /api/conversations/{id}`, `POST .../members`, `PUT .../members/{userId}/role`, `DELETE .../members/{userId}` |
| Chat WS | `ws://<host>:8080/chat/{conversation_id}?token=<JWT>` |
| Group | `GroupController`, `GroupPostController`, `HashtagController` (group posts, thành viên, hashtag) |
| Admin | `/api/admin/dashboard`, `/api/admin/stats?days=7 hoặc 30` (summary + series đủ N ngày + top hashtag/user + bot thật), `/api/admin/users?keyword=&role=&status=&page=&size=`, `PUT /users/{id}/ban`, `PUT /users/{id}/role`, `/api/admin/rooms?keyword=&page=&size=`, `DELETE /rooms/{id}`, `/api/admin/audit`, `/api/admin/bot/toggle`; giữ `/api/admin/users/list`, `/api/admin/rooms/list` |

### 3.4 WebSocket chat

- `ChatWebSocket` (`@WebSocket(path = "/chat/{conversation_id}")` + `@Authenticated`).
- `WebSocketAuthFilter` (Vert.x `@RouteFilter(10000)`) lấy `?token=` và thêm
  header `Authorization: Bearer ...` để JWT filter chấp nhận handshake.
- Client gửi JSON `MessageRequestDTO` với `type`:
  - `CHAT` (mặc định khi `type` null/blank) → lưu DB và broadcast
    `{type:"CHAT", ...MessageViewDTO fields}` (kèm `username`/`avatar_url`);
  - `TYPING` → broadcast `{type:"TYPING", senderId}`;
  - `READ` → đánh dấu đã đọc (không chèn trùng) + dời `last_read_at` + broadcast
    `{type:"READ", userId, message_id}`.
- `ChatWebSocket.onOpen` kiểm tra `ParticipantRepo.isMember`; không phải thành
  viên thì đóng kết nối. Mỗi tin nhắn được xử lý trong khối try/catch để lỗi
  không làm đóng kết nối. JSON TYPING/READ dựng bằng `ObjectNode`.
- Tin nhắn `@charles` (từ WebSocket **hoặc** `POST /api/messages`) được
  `BotReplyService` xử lý bất đồng bộ: lưu tin bot vào DB trước rồi broadcast
  entity thật qua `ChatBroadcaster` (dùng chung với `ChatWebSocket`).
- `PresenceService` (`service/PresenceService.java`, `@Scheduled(every="30s")`)
  đặt `is_online=false` cho user có `last_seen` null hoặc cũ hơn 90 giây;
  `AdminController` gọi `expireStalePresence()` trước khi đếm online.
- `CharlesBotInitializer` (`@Observes StartupEvent`) bảo đảm user
  `CHARLES_BOT_ID` tồn tại trong bảng `users`; bot bị loại khỏi danh sách /
  tìm kiếm người dùng và thống kê admin.
- `@OnClose` **không** còn set user offline (đã sửa lỗi #6); trạng thái online do
  heartbeat 30 giây và vòng đời app ở FE quyết định.

### 3.5 Entity đáng chú ý

- `User`: `username`, `email`, `password`, `avatar_url`, `is_online`,
  `last_seen`, `created_at`, ... (dùng cho hồ sơ + trạng thái online);
  `verification_token` + `reset_token`/`reset_token_expiry` đều nullable
  (`WRITE_ONLY`, không trả ra JSON) cho xác thực email và quên mật khẩu.
- `Post`, `PostMedia`, `PostReaction`, `PostComment` (`parentId` cho reply),
  `PostHashtag`.
- `Notification`: người nhận, actor, type, post/comment tham chiếu, `is_read`.
- `Conversation`, `Participant`, `Message`, `MessageRead`. `Participant` có thêm
  `last_read_at` (nullable) — mốc đã đọc dùng để tính `unread_count`; người tham
  gia mới được đặt bằng thời điểm hiện tại, dữ liệu cũ NULL được khởi tạo khi
  gọi `GET /api/conversations`.

## 4. Frontend

### 4.1 Khởi động & DI

```
main() → AppServices.bootstrap()
          ├─ PreferencesStore.create()
          ├─ SessionController(store)  → restore() (token + cached user)
          ├─ ApiClient(headersProvider: session.authHeaders)
          ├─ ApiClient.onUnauthorized → session.handleUnauthorized + popToRoot
          └─ các service: Auth, User, Post, Friendship, Interaction, Chat,
             Notification, FileUpload, UsersDirectory, Settings
runApp(KonnexusApp(services))
  └─ AppScope (InheritedWidget) → MaterialApp(onGenerateRoute: AppRouter)
       └─ AppGate: starting → Splash; authenticated → MainShell; else → LoginPage
```

- Lấy service trong widget: `AppScope.of(context)`.
- `MainShell` giữ 5 tab bằng `IndexedStack`: Trang chủ, Khám phá, Tin nhắn, Bạn
  bè, Cá nhân; có heartbeat 30 giây gọi `session.setOnline(true)` và refresh
  `UsersDirectory`, đồng thời bật/tắt online theo vòng đời app.

### 4.2 `ApiClient` (`lib/core/api/api_client.dart`)

- Base URL: `ApiConfig.baseUrl` (`--dart-define=KONNEXUS_API_BASE_URL=...`,
  mặc định `http://10.0.2.2:8080` cho Android Emulator).
- Tự gắn `Authorization` từ `SessionController.authHeaders`; timeout
  `ApiConfig.requestTimeout` (20 s).
- `_decode`: JSON hoá body; lỗi HTTP → `ApiException` (đọc `message`/`error`);
  `401` gọi `onUnauthorized`; `ApiClient.unwrap(response)` bóc vỏ
  `{success, message, data}` nếu có.
- `postMultipart(...)` dùng cho upload file (multipart, timeout riêng
  `ApiConfig.uploadTimeout` = 300 s để chịu được file lớn).

### 4.3 Màn hình (`lib/features`)

| Thư mục | Màn hình / widget | Controller |
|---|---|---|
| `auth` | `login_page`, `register_page`, `forgot_password_page`, `reset_password_page` | `SessionController`, `AuthService` |
| `shell` | `main_shell` (bottom nav 5 tab) | — |
| `home` | `home_page` (feed) | `PagedPostsController` |
| `explore` | `explore_page` (bài trending/khám phá) | `PagedPostsController` |
| `messages` | `messages_page`, `chat_page`, `chat_thread_tile`, `message_bubble`, `group_info_page`, `widgets/chat_image_viewer` | `MessagesController` |
| `notifications` | `notifications_page`, `notification_tile` | `NotificationsController` |
| `post` | `post_detail_page`, `post_composer_page`, `comment_tile`, `media_*` | `PostDetailController` |
| `profile` | `profile_page`, `edit_profile_page`, `settings_page`, `profile_*` | `ProfileController`, `SettingsController`, `SessionController` |
| `friends` | `friends_page`, `friend_tile` | `FriendsController` |
| `search` | `search_page`, `search_result_tile` | `UserSearchController` + `PostSearchController` |

### 4.4 State & service đáng chú ý

- `AppChangeNotifier` bọc `ChangeNotifier`, có cờ `disposed` để tránh
  `notifyListeners()` sau khi dispose.
- `SessionController`: token, `userId`, `user`, cập nhật hồ sơ, online/offline,
  `handleUnauthorized`.
- `PagedPostsController`: phân trang feed/trending/timeline; thao tác thay thế
  hoặc chèn bài mới tại chỗ.
- `PostDetailController`: chi tiết bài + comment + reaction comment.
- `MessagesController`: singleton trong `AppServices` — danh sách hội thoại, tin
  nhắn, `totalUnread`, poll 6 giây (`startPolling`/`stopPolling`),
  `markThreadRead` lạc quan (unread = 0 cục bộ rồi mới gọi API) và luồng
  `newMessageStream` cho snackbar "Xem"; gọi REST và lắng nghe realtime qua
  WebSocket (xem `ApiChatService`). Có thêm `watchEvents`/`sendTyping`/
  `sendRead` (TYPING/READ) và các thao tác nhóm `loadMembers`, `updateGroup`,
  `addMembers`, `removeMember`, `leaveGroup`, `changeRole`.
- `NotificationsController`: tải/đánh dấu đã đọc/xoá thông báo.
- `UsersDirectory`: cache `List<UserModel>` dùng cho search/friends/chat.
- `PreferencesStore`: token, `userId`, cached user, saved searches, theme/accent.

### 4.5 Navigation

- Route khai báo trong `AppRoutes` (`/login`, `/register`, `/forgot-password`,
  `/reset-password`, `/search`, `/friends`, `/notifications`, `/profile`, `/profile/edit`,
  `/settings`, `/post/detail`, `/post/composer`, `/messages/chat`,
  `/messages/group/info`).
- `AppRouter.onGenerateRoute` map route → page; tham số truyền qua
  `AppArguments` (`PostDetailArgs`, `PostComposerArgs`, `ChatArgs`, `ProfileArgs`).
- `AppNavigator.key` cho phép điều hướng/`popToRoot` từ tầng service (xử lý 401).

## 5. Quy ước code

- **Ngôn ngữ**: comment và chuỗi UI bằng tiếng Việt; tên class/biến bằng tiếng Anh.
- **FE**: 2 space, khai báo type rõ ràng (`always_declare_return_types`,
  `prefer_final_locals`, `prefer_const_constructors`), widget nhỏ tách file trong
  `widgets/`.
- **FE UI**: dùng `showAppSnackBar`, `LoadingView`, `ErrorView`, `EmptyView`,
  `AvatarView`, `AppPageHeader`/`KonexusAppBar`, `AppLogo`, màu từ `AppColors`.
- **FE lỗi**: service chỉ ném `ApiException`; màn hình bắt `ApiException` và hiển
  thị `error.userMessage`; luôn kiểm tra `mounted` sau `await`.
- **BE**: constructor/field injection, `@Transactional` ở service, trả
  `Response` + `Map.of("message", ...)` cho lỗi, DTO trong `dto/`.
## 6. Chạy / build / kiểm tra

```powershell
# Backend (dev, hot reload)
.\mvnw.cmd quarkus:dev

# Backend (jar) — biến môi trường theo docs/note.txt
.\mvnw.cmd package -DskipTests
java -jar target\quarkus-app\quarkus-run.jar

# Frontend
cd frontend
flutter pub get
flutter analyze
flutter test
dart format --output=none --set-exit-if-changed lib test
flutter build apk --debug --dart-define=KONNEXUS_API_BASE_URL=http://<IP-may-tinh>:8080
```

- CI: `.github/workflows/ci.yml` chạy `./mvnw -q test` (H2, cache Maven) và
  `flutter analyze`/`flutter test`/`dart format --set-exit-if-changed` cho push/PR
  vào `main`/`vanna`; quy trình đóng gói xem `RELEASE.md`.

- Android Emulator dùng `http://10.0.2.2:8080`; điện thoại thật phải dùng IP LAN
  của máy tính và backend chạy với `QUARKUS_HTTP_HOST=0.0.0.0`.
- Sau khi sửa BE: rebuild jar + restart (không cần build lại APK). Sau khi sửa
  FE: build lại APK (hoặc `flutter run`).

## 7. Bảng theo dõi 15 lỗi

Trạng thái: `TODO` / `DONE`. Mỗi lỗi khi xong cần ghi rõ file đã sửa và điểm tự
tin (1–10).

| # | Lỗi | Khu vực chính | Trạng thái |
|---|---|---|---|
| 1 | Tải ảnh lên thất bại | `FileUploadController`, `CloudinaryService`, `application.properties`, `ApiClient`, `FileUploadService`, `post_composer_page`, `edit_profile_page` | DONE (11/10/2026) |
| 2 | Icon bị tràn (overflow) | `reaction_picker.dart` (thanh cảm xúc cuộn ngang khi hẹp) | DONE (11/10/2026) |
| 3 | Feed trang chủ | `PostServiceImpl` (`getNewsfeed`/`getUserTimeline`/`getTrendingPosts` thêm `@Transactional` để lazy-load `author`/`mediaList` không fail) | DONE (11/10/2026) |
| 4 | Tin nhắn chưa realtime | `chat_service.dart` (WS `watchMessages`/`sendMessage`/`closeSocket`), `chat_page.dart` (subscribe stream), `messages_controller.dart`, `api_config.dart` (`wsBaseUrl`), `session_controller.dart` (`token`) | DONE (11/10/2026) |
| 5 | Thông báo: trạng thái đã đọc + badge | `Notification.java` (`@JsonProperty("is_read")`), `notification_model.dart`, `notification_service.dart` (`markAsRead`), `notifications_controller.dart` (singleton, `markAsRead`, `ensureLoaded`, `refreshQuietly`, `clear`), `app_services.dart`, `main_shell.dart`, `konexus_app_bar.dart` (Badge đỏ), `notifications_page.dart` | DONE (11/10/2026) |
| 6 | Trạng thái online sai | `User.java` (`@JsonProperty("is_online")`), `ChatWebSocket.onClose` (bỏ set offline), `user_model.dart` (đọc thêm `_online`) | DONE (11/10/2026) |
| 7 | Assertion `_dependents.isEmpty` / setState sau dispose | `post_detail_page.dart` (`_CommentEditDialog` tự quản lý + dispose `TextEditingController` đúng vòng đời), `AppChangeNotifier` (guard `notifyListeners` sau dispose) | DONE (11/10/2026) |
| 8 | Cây bình luận (reply) | `interaction_model.dart` (`CommentNode` + `buildCommentTree`), `post_detail_controller.dart` (`commentTree`), `post_detail_page.dart` (render đệ quy + thụt lề), `PostInteractionServiceImpl.getPostComments` (`@Transactional`) | DONE (11/10/2026) |
| 9 | Link trong tin nhắn không bấm được | `widgets/linkified_text.dart` (mới), `message_bubble.dart`, `pubspec.yaml` (`url_launcher`), `AndroidManifest.xml` (queries http/https) | DONE (11/10/2026) |
| 10 | Thứ tự bài ở Explore | `PostRepo.findTrending` (thêm `p.id desc`), `paged_posts_controller.dart` (`TrendingController` sort theo điểm tương tác rồi mới nhất) | DONE (11/10/2026) |
| 11 | Lỗi khi tìm kiếm | `PostRepo.searchByKeyword` (sửa `escape` trong JPQL text block từ 4 ký tự về 1 ký tự `\`), `PostSearchController` (log + trả 500 JSON rõ ràng) | DONE (11/10/2026) |
| 12 | Đổi mật khẩu tách riêng + kiểm tra mật khẩu hiện tại | BE: `ChangePasswordRequestDTO` (mới), `UserService.changePassword`, `UserController` `PUT /api/users/password`, `UpdateProfileDTO` (bỏ password); FE: `change_password_page.dart` (mới), `app_routes.dart`, `app_router.dart`, `edit_profile_page.dart` (bỏ field mật khẩu + mục Bảo mật), `settings_page.dart`, `user_service.dart`, `session_controller.dart` | DONE (11/10/2026) |
| 13 | Quy trình xác thực email | BE: `User` (thêm `verification_token`), `EmailService` (mới — ghi log link vì chưa có SMTP), `UserService.registerUser` (tạo token + `is_active=false`), `UserService.verifyEmail`, `JwtService` (chặn đăng nhập khi chưa xác thực), `AuthController` (`GET /api/auth/verify?token=`); FE: `register_page.dart` (không tự đăng nhập, nhắc kiểm tra email) | DONE (11/10/2026) |
| 14 | Tìm kiếm bài viết trả 500 | `SqlUtils.escapeLike` (escape `!` thay `\`), `PostRepo.searchByKeyword`/`searchByHashtag` (`escape '!'`, bỏ `join fetch p.author`), `PostSearchServiceImpl` (`@Transactional`, `count()` 1 lần + tự tính số trang), `post_search_controller.dart` (debounce 400 ms + bỏ kết quả request cũ), `search_page.dart`; test `PostSearchTest` | DONE (20/11/2026) |
| 15 | Chatbot Charles không hoạt động | `application.properties` (`GROQ_MODEL` mặc định `openai/gpt-oss-120b`, timeout 30 s, sửa comment JWT), `pom.xml` (bỏ gemini + flyway), `BotConstants` (mới), `ChatBroadcaster` (mới), `BotReplyService` (mới), `CharlesBotInitializer` (mới), `ChatWebSocket`, `MessageController`, `MessageService.getRecentMessages`, `UserService`, `UserSearchRepo`, `AIService`; test `MessageRecentTest`; README + SETUP | DONE (20/11/2026) |
| 16 | Chat P2: không có thông báo tin nhắn/số chưa đọc, luôn offline, thiếu phân quyền | `Participant` (`last_read_at`), `PresenceService` (mới), `ConversationSummaryDTO`/`MessageViewDTO` (mới), `ConversationRepo`/`ParticipantRepo`/`MessageRepo`, `ConversationService`/`ParticipantService`/`MessageService`/`MessageReadService`, `ConversationController`/`MessageController`/`AdminController`, `ChatWebSocket`, `BotReplyService`, `pom.xml` (`quarkus-scheduler`); test `ChatConversationTest`; README + docs | DONE (20/11/2026) |
| 17 | Chat P3: thiếu thông báo tin nhắn/số chưa đọc, trạng thái online sai trên FE | `frontend/lib`: `models/chat_model.dart` (`isGroup`/`lastSenderId`/`lastSeen`/`memberCount`, `ChatThread.fromApi`, `ChatMessage.fromApi`), `services/chat_service.dart` (`fetchMessages(page)`, `markRead`, parse `unread_count`/`other_user_online`), `state/messages_controller.dart` (singleton, `totalUnread`, poll 6 s, `markThreadRead`, `newMessageStream`), `core/di/app_services.dart`, `features/shell/main_shell.dart` (badge + snackbar "Xem"), `widgets/konexus_bottom_nav.dart` (`badges`), `widgets/feedback.dart` (snackbar floating + action), `features/messages/{messages_page,chat_page,create_group_page}.dart`, `features/messages/widgets/{chat_thread_tile,message_bubble}.dart`, `features/friends/friends_page.dart`, `features/profile/profile_page.dart`, `utils/formatters.dart`, `data/mock/mock_seed.dart`; test `models_test`, `chat_service_test` | DONE (20/11/2026) |
| 18 | P4: lỗ hổng bảo mật/xác thực | `pom.xml` (`quarkus-elytron-security-common`), `UserController` (`POST /api/users` → `ADMIN`; `DELETE /api/users/{id}` dùng chung luồng ẩn danh), `service/UserService` (bcrypt + di trú plaintext, 403 khi sửa hồ sơ người khác, lưu `note`/`birthday`/`address`/`gender`, anonymize `deleted_<uuid8>` + chặn xoá admin, bỏ hard-delete), `service/auth/JwtService` (TTL/issuer theo config, chặn 5 lần sai/15 phút → 429, cờ xác thực email), `dto/UpdateProfileDTO`, `controller/admin/AdminController`, `application.properties`, `.gitignore`; FE: `services/user_service.dart`, `state/session_controller.dart`, comment ở `models/user_model.dart` + `features/profile/edit_profile_page.dart`; test `AuthSecurityTest`; README + docs | DONE (21/11/2026) |
| 19 | P5: dashboard admin dùng số liệu giả, thiếu quản lý user/phòng/audit | `entity/SystemConfig` + `entity/AdminAuditLog` (mới), `User.is_banned` (wrapper Boolean + `default false not null`), `repository/SystemConfigRepo`/`AdminAuditLogRepo`/`UserRepo` (đếm user theo ngày)/`PostRepo` (bài theo ngày + top tác giả)/`HashtagRepo`, `service/admin/{SystemConfigService,AdminAuditService,BannedUserRegistry,AdminStatsService,AdminStartupLoader}` (mới), `filter/BannedUserFilter` (mới), `dto/admin/*` (mới), `service/UserService` (lọc/ban/đổi role + audit), `service/MessageService` (top người gửi), `service/ConversationService` (`getAdminRooms`), `service/chatbot/BotReplyService` (bộ đếm `bot.replies`/`bot.estimated_tokens`), `service/auth/JwtService` (chặn tài khoản bị khóa), `controller/admin/AdminController`; test `AdminP5Test`; README + docs | DONE (21/11/2026) |
| 20 | P6: thiếu kiểm duyệt bài viết, báo cáo vi phạm và thông báo hệ thống | `common/{ReportTargetType,ReportStatus}` + `entity/Report` + `repository/ReportRepo` + `dto/{ReportRequestDTO,ReportResponseDTO}` + `dto/admin/{AdminPostDTO,AdminReportUpdateDTO,AnnouncementRequestDTO}` (mới), `service/ReportService` + `service/admin/AdminPostService` (mới), `controller/ReportController` (mới), `common/NortificationType` (`SYSTEM` — `Notification.type` lưu STRING), `entity/Notification.message` (TEXT nullable) + `dto/NotificationDTO.message`, `service/NotificationService` (`notifySystem`, `announceToActiveUsers` ghi theo lô), `repository/PostRepo` (`findForAdmin`, `findByIdIncludingDeleted`) + `PostCommentRepo` (`findByIdIncludingDeleted`), `controller/admin/AdminController` (`/posts`, `/reports`, `/announcements` + audit); test `ModerationP6Test`; README + docs | DONE (21/11/2026) |

| 21 | P7: dashboard admin FE còn dùng endpoint/lọc cũ, thiếu nhật ký | FE: `frontend/lib/models/admin_model.dart` (`AdminStats`/`AdminSummary`/`AdminSeries`/`AdminTagCount`/`AdminTopUser`/`AdminBotInfo`, `AdminUser` đọc `is_banned`/`is_active`, `AdminRoom` số thành viên/tin/lần nhắn cuối, `AdminAuditLog`), `services/admin_service.dart` (bỏ lọc client → `/api/admin/stats`, `/users`, `/rooms`, `/audit`, ban/role/delete, bot toggle), `state/admin_controller.dart` (chọn 7/30 ngày, lọc role/status, token chống kết quả cũ, thao tác trả lỗi `ApiException`), `features/admin/{dashboard_page,users_page,rooms_page,audit_page (mới),admin_shell}.dart` (8 thẻ số liệu + 3 biểu đồ `CustomPainter`, top hashtag/user, bot thật; bảng user server-side + debounce + menu; phòng chat có số liệu + xóa; nhật ký phân trang); test `admin_model_test`, `admin_service_test` | DONE (21/11/2026) |
| 22 | P8: Admin FE thiếu kiểm duyệt bài viết/báo cáo/thông báo, người dùng chưa báo cáo được nội dung | FE: `frontend/lib/models/admin_model.dart` (`AdminPost`, `AdminReport`, enum `AdminReportStatus`/`AdminReportTarget`), `models/notification_model.dart` (`message`, `hasPostTarget`, SYSTEM), `services/admin_service.dart` (`getPosts`, `deletePost`, `restorePost`, `getReports`, `handleReport`, `sendAnnouncement`), `services/report_service.dart` (mới) + `core/di/app_services.dart`, `state/admin_controller.dart` (state kiểm duyệt/báo cáo, badge chờ xử lý, gửi thông báo), `features/admin/{posts_page,reports_page,announcement_page}.dart` (mới) + `admin_shell.dart` (7 mục điều hướng + badge), `widgets/{post_actions (hộp thoại báo cáo),post_header,post_card}.dart`, `features/post/{post_detail_page,widgets/comment_tile}.dart` (báo cáo bình luận), `features/notifications/{notifications_page,widgets/notification_tile}.dart`; test `admin_moderation_model_test`, `report_service_test` + bổ sung `admin_service_test` | DONE (21/11/2026) |
| 23 | P9.1: màn thông tin nhóm chat | FE: `models/chat_model.dart` (`GroupMember`), `services/chat_service.dart` (`fetchMembers`, `updateGroup`, `addMembers`, `removeMember`, `changeRole`), `state/messages_controller.dart` (wrapper + `leaveGroup`), `features/messages/group_info_page.dart` (mới), `chat_page.dart` (nút thông tin nhóm), `navigation/{app_routes,app_router}.dart`; BE: `ConversationService.updateConv` (giữ field không gửi) + `ConversationRepo.updateConv`; test `GroupChatInfoTest`, `chat_service_test` | DONE (21/11/2026) |
| 24 | P9.2: gửi ảnh trong chat | FE: `chat_service.dart` (`sendMessage` nhận `attachmentUrl`, payload WS/REST), `messages_controller.dart`, `chat_page.dart` (nút đính kèm + `image_picker` + `FileUploadService`, chặn gửi khi đang tải), `widgets/message_bubble.dart` (`CachedNetworkImage`), `widgets/chat_image_viewer.dart` (mới); `last_message = [Hình ảnh]` do backend; test `models_test`, `chat_service_test` | DONE (21/11/2026) |
| 25 | P9.3: đang nhập + đã xem ở FE | FE: `models/chat_model.dart` (`ChatRealtimeEvent`/`ChatRealtimeType`), `chat_service.dart` (`_handleIncoming` xử lý TYPING/READ, `watchEvents`, `sendTyping`, `sendRead`), `messages_controller.dart`, `chat_page.dart` (throttle 2 s, tự tắt sau 3 s, READ khi mở/nhận tin, "Đã xem" ở tin cuối 1-1, tải tên thành viên nhóm); test `chat_service_test`, `models_test` | DONE (21/11/2026) |
| 26 | P9.4: quên/đặt lại mật khẩu | BE: `entity/User` (`reset_token`, `reset_token_expiry` nullable), `dto/{ForgotPasswordRequestDTO,ResetPasswordRequestDTO}` (mới), `service/EmailService.sendPasswordResetEmail` (log link), `service/UserService` (`requestPasswordReset`, `resetPassword` bcrypt + token dùng một lần/30 phút), `controller/auth/AuthController` (`/forgot-password`, `/reset-password`); FE: `services/auth_service.dart`, `features/auth/{forgot_password_page,reset_password_page}.dart` (mới), `login_page.dart` (nút "Quên mật khẩu?"), `navigation/{app_routes,app_router}.dart`; test `PasswordResetTest`, `auth_service_test` | DONE (21/11/2026) |
| 27 | P9.5: test + tài liệu cho P9 | `src/test/.../{PasswordResetTest,GroupChatInfoTest}.java`, `frontend/test/{auth_service_test,chat_service_test,models_test}.dart`, `README.md` (Tính năng/API/Xử lý sự cố), `docs/PROJECT_STRUCTURE.md` | DONE (21/11/2026) |
| 28 | E/F: tạo nhóm chỉ chọn bạn bè + không nuốt lỗi ở màn chat | BE: `service/ConversationService.createGroupChat` (cờ `systemAdmin`, lọc trùng/chính mình, tối đa 50, chỉ bạn bè `ACCEPTED`), `service/ParticipantService.addMember` (bạn bè `ACCEPTED` + giới hạn 50), `controller/ConversationController`; test `GroupFriendsOnlyTest` (mới) + cập nhật `GroupChatInfoTest` (tạo friendship trước khi lập nhóm). FE: `features/messages/create_group_page.dart` (nguồn `GET /api/friends` + `UsersDirectory`, EmptyView "Tìm bạn bè", bắt `ApiException` → `showAppSnackBar`), `navigation/{app_routes,app_router}.dart` (route `/friends`), `features/friends/friends_page.dart` (`standalone` để mở dạng trang có nút quay lại); test `friendship_model_test` (mới); `group_info_page` đã lọc bạn bè từ trước, đã kiểm tra không còn `catch (_)` | DONE (21/11/2026) |
| 29 | P11: ảnh/ngày/thành viên/vai trò + tin hệ thống | BE: `entity/{Message,Participant}` (`message_type`, `joined_at` nullable), `dto/chat/message/MessageViewDTO` (`message_type`), `dto/chat/conversation/{ConversationSummaryDTO (last_message_type),MemberResponseDTO (is_online)}`, `service/SystemMessageService` (mới — lưu + broadcast tin SYSTEM), `service/{ConversationService,ParticipantService}` (tin hệ thống, chặn hạ ADMIN cuối, tự chuyển quyền, xóa nhóm rỗng), `repository/ParticipantRepo` (getMembers kèm online, ADMIN trước, countAdmins/listByConversation); FE: `models/chat_model.dart` (`message_type`, `last_message_type`, `is_online`, `ChatMessageStatus`, parse `isGroup` chắc hơn), `utils/formatters.dart` (`formatDayLabel`), `utils/chat_timeline.dart` (mới — gom tin 5 phút + thanh ngày), `features/messages/{chat_page,group_info_page,chat_info_page}` (mới chat_info, nút i/tiêu đề mở thông tin, badge vai trò, trạng thái gửi, cuộn xuống, sao chép), `widgets/{message_bubble,avatar_view,chat_thread_tile}`; test `GroupManagementP11Test` (mới) + `chat_timeline_test`, `chat_model_p11_test` (mới) + cập nhật `AdminP5Test`/`README.md` | DONE (21/11/2026) |
| 30 | P12: giao diện hiện đại, đồng nhất, dark mode, không vỡ 360dp/textScale 1.3 | FE: `theme/{app_theme,app_spacing,app_colors}.dart`, `widgets/{skeleton,state_views,surface_card,remote_image,media_gallery,media_viewer,post_card,post_header,post_actions,konexus_bottom_nav,konexus_app_bar,auth_scaffold,paging_bar,app_button,feedback}.dart`, `features/{shell/main_shell,home,explore,messages,notifications,friends,post,profile,auth,admin}`, test `ui_theme_widgets_test.dart` (mới) | DONE (21/11/2026) |
| 31 | P13: sửa/thu hồi/trả lời tin nhắn, tắt thông báo/ghim hội thoại, chặn người dùng, lưu bài viết | BE: `entity/{Message (edited_at,is_recalled,reply_to_id),Participant (muted,pinned),UserBlock,PostBookmark}`, `dto/chat/message/{MessageViewDTO,MessageUpdateDTO}`, `dto/chat/conversation/{ConversationSummaryDTO,ConversationSettingsDTO}`, `dto/BlockedUserDTO`, `repository/{MessageRepo,ParticipantRepo,UserBlockRepo,PostBookmarkRepo,PostRepo,UserSearchRepo}`, `service/{MessageService,ConversationService,BlockService,FriendshipService,PostService}`, `service/impl/{PostServiceImpl,PostSearchServiceImpl}`, `dto/social_media/post/PostResponseDTO`, `controller/{MessageController,ConversationController,BlockController,PostController}`, `websocket/ChatWebSocket`; FE: `models/{chat_model,post_model}`, `services/{chat_service,post_service,block_service}`, `state/{messages_controller,paged_posts_controller}`, `features/messages/{chat_page,messages_page,chat_info_page,widgets/{message_bubble,chat_thread_tile}}`, `features/profile/{profile_page,settings_page,saved_posts_page,blocked_users_page}`, `widgets/{post_card,post_header}`, `core/di/app_services.dart`, `navigation/{app_routes,app_router}.dart`; test `SocialP13Test`, `social_p13_models_test`; README | DONE (21/11/2026) |
| 32 | P10: chi tiết người dùng, cấu hình Charles, export CSV, sức khỏe hệ thống, lịch sử thông báo, lọc nâng cao | BE: `controller/admin/AdminController` (endpoint mới + `API_LEVEL=2`), `common/{BotConfigDefaults,ApiVersion}`, `dto/admin/{AdminUserDetailDTO,AdminNotifyRequestDTO,BotConfigDTO,BotConfigUpdateDTO,BotHealthDTO,SystemHealthDTO,AnnouncementHistoryDTO}`, `entity/Announcement`, `repository/{AnnouncementRepo,ActivityLogRepo,ReportRepo,PostRepo,FriendshipRepo}`, `service/admin/{AdminUserDetailService,AnnouncementService,AdminExportService,SystemHealthService,SystemConfigService,AdminPostService}`, `service/{ActivityLogService,ReportService,UserService}`, `service/chatbot/{AIService,ChatbotService,BotReplyService,BotRateLimiter}`, `controller/MessageController`, `websocket/ChatWebSocket`; FE: `core/api/api_client.dart` (`getBytes`), `models/admin_model.dart` (model mới), `services/admin_service.dart`, `state/admin_controller.dart`, `features/admin/{user_detail_page,bot_config_page,system_health_card,users_page,dashboard_page,posts_page,reports_page,announcement_page,admin_shell}.dart`, `utils/share_utils.dart` (`shareCsvBytes`); test `AdminP10Test`, `admin_p10_test`; README | DONE (21/11/2026) |
| 33 | P14: format toàn FE, sửa font PostRepo, dọn dead code, test bổ sung, CI, tài liệu phát hành | FE: `dart format lib test` (56 file), `services/{chat_service,notification_service}.dart` (bỏ `MockChatService`/`MockNotificationService`), xoá `data/mock/mock_seed.dart`, `core/di/app_services.dart` (`bootstrapForTest`), test mới `messages_widgets_test.dart`, `create_group_page_test.dart`; BE: `repository/PostRepo.java` (comment mojibake → UTF-8), `controller/FileUploadController.java` (Logger thay `printStackTrace`), xoá `dto/chat/user/{LoginRequestDTO,RegisterRequestDTO,UpdateProfileDTO,UserDTO,ProfileResponseDTO}.java` (không được import), test mới `MainFlowIntegrationTest`; `.github/workflows/ci.yml`, `RELEASE.md`, `README.md`, `SETUP.md` | DONE (21/11/2026) |
| 34 | P14 (kiểm chứng lại): còn 4 comment lỗi mã hóa trong `PostRepo` (doc §7 ghi đã sửa nhưng thực tế chưa hết) | `repository/PostRepo.java` (4 comment “Quy tắc privacy”/“Nếu currentUserId” ở dòng 100/149/150/204 nay đúng UTF-8); rà soát `dart format --set-exit-if-changed lib test` (0 file đổi), `mvnw compile`, quét mojibake toàn bộ `.java/.dart/.md` (sạch, không BOM), `System.out/err.println`/`printStackTrace` (sạch); `docs/PROJECT_STRUCTURE.md` (bỏ dòng `data/mock/mock_seed.dart` đã xoá) | DONE (21/11/2026) |

API_LEVEL hiện tại: **2** (`src/main/java/com/meta/junior/common/ApiVersion.java`).
P14 chỉ dọn dẹp/test bổ sung nên **không tăng** API_LEVEL.


## 8. Ghi chú / nợ kỹ thuật đã biết

- Endpoint upload trả object JSON `{"url": ...}`; FE dùng `ApiClient.postMultipart`
  với timeout riêng (300 s) và xử lý lỗi chuẩn.
- Giới hạn upload: BE đặt `quarkus.http.limits.max-body-size=200M` và FE timeout
  300 s. Lưu ý **Cloudinary free tier** giới hạn riêng (~10 MB ảnh / ~100 MB
  video) nên file lớn hơn sẽ bị Cloudinary từ chối dù Quarkus đã nhận; muốn upload
  thật sự tới 200 MB cần gói Cloudinary trả phí.
- Không còn `quarkus-flyway` trong `pom.xml` (đã bỏ cùng extension Gemini không dùng);
  schema do Hibernate `update` quản lý, chưa có migration.
- `frontend/test` có test cho `ApiClient`, model, `ApiChatService` (http client giả)
  và **widget test** cho `ChatThreadTile`, `MessageBubble`, `CreateGroupPage`
  (`MockClient` + `AppServices.bootstrapForTest`, không gọi mạng thật).
- DTO trùng tên: chỉ còn một bản `dto/LoginRequestDTO`,
  `dto/RegisterRequestDTO`, `dto/UpdateProfileDTO`, `dto/UserDTO` (bản trong
  `dto/chat/user/` không được import ở đâu nên đã xoá cùng `ProfileResponseDTO`).
  `dto/chat/user/{ParticipantDTO,PromotingRoleDTO}` vẫn được dùng nên giữ nguyên.
- Xác thực email (#13): `EmailService` hiện **ghi link xác thực ra log** vì chưa
  có SMTP (`quarkus-mailer`). Để gửi email thật, thêm dependency `quarkus-mailer`
  + cấu hình `quarkus.mailer.*` rồi gọi `Mailer.send(...)` trong `EmailService`.
- Quên mật khẩu (#26) dùng `users.reset_token` + `reset_token_expiry` (nullable,
  `WRITE_ONLY`) và cũng ghi link ra log với nhãn `[PasswordReset]`; token dùng
  một lần, hết hạn sau 30 phút. Khi có SMTP, thay nội dung
  `EmailService.sendPasswordResetEmail` bằng `Mailer.send(...)`.
- Gửi ảnh trong chat hiện dùng `image_picker` (chỉ ảnh); backend vẫn nhận mọi
  `attachment_url` nên có thể mở rộng sang tệp/video ở FE sau này.
- "Đã xem" của chat 1-1 phụ thuộc sự kiện `READ` qua WebSocket; lịch sử tin nhắn
  không lưu trạng thái đã đọc nên mở lại màn chat sẽ chỉ thấy "Đã xem" sau khi
  người kia gửi `READ` mới.
- P11 thêm 2 cột nullable do Hibernate `update` tạo: `messages.message_type`
  (`null`/`TEXT`/`SYSTEM`) và `participants.joined_at` (chọn ADMIN kế nhiệm).
  Dữ liệu cũ được coi là tin `TEXT` và thành viên vào nhóm trước mọi người mới.
  Tin hệ thống được broadcast ngay trong transaction của thao tác nhóm; nếu
  transaction rollback sau đó, client có thể đã thấy tin hệ thống (hiếm gặp).
- ChatPage gửi tin qua WebSocket sẽ tạo bong bóng `pending-...` cục bộ và chờ
  bản ghi thật từ broadcast; nếu WS đột ngột mất kết nối ngay sau khi gửi, tin
  có thể kẹt ở trạng thái đồng hồ cho tới lần mở lại màn hình (REST fallback chỉ
  dùng khi chưa kết nối được socket).
- P13 thêm các cột nullable do Hibernate `update` tạo: `messages.edited_at`,
  `messages.is_recalled` (`Boolean`), `messages.reply_to_id`, và
  `participants.muted`/`participants.pinned` (`Boolean`). Hai bảng mới
  `user_blocks` (unique cặp blocker/blocked) và `post_bookmarks` (unique cặp
  user/post) do Hibernate tạo khi khởi động. Dữ liệu cũ được coi là chưa sửa,
  chưa thu hồi, chưa tắt thông báo và chưa ghim.
- Chặn là một chiều nhưng có hiệu lực hai phía với chat 1-1, lời mời kết bạn,
  tìm kiếm người dùng và feed/trending/tìm kiếm bài viết (JPQL `not exists`
  trên `UserBlock`). Ẩn danh/xoá tài khoản không xoá bản ghi chặn/bookmark;
  bookmark của bài đã xoá mềm được lọc khỏi `GET /api/v1/posts/bookmarks`.
- P10 thêm bảng `announcements` (Hibernate `update` tự tạo) lưu lịch sử thông
  báo hệ thống. Cấu hình Charles nằm trong `system_configs` với các khóa
  `bot.system_prompt`, `bot.model`, `bot.max_replies_per_user_per_hour`; prompt
  áp dụng ngay, còn **model mới chỉ áp dụng sau khi restart BE** (LangChain4j
  đọc model lúc khởi động). Giới hạn lượt hỏi/giờ lưu trong RAM nên mất khi
  restart; giá trị 0 = không giới hạn.
- CSV export (`/api/admin/export/*.csv`) trả UTF-8 kèm BOM và thêm dấu nháy
  đơn trước ô bắt đầu bằng `= + - @` để chặn CSV injection. FE tải bằng
  `ApiClient.getBytes`, ghi file vào `Directory.systemTemp` rồi chia sẻ bằng
  `share_plus` (không cần thêm `path_provider`).


