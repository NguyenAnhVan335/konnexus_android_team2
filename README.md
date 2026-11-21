<div align="center">

<img src="frontend/assets/images/logoKonnexus.png" alt="Konnexus" width="160" />

# Konnexus — Mạng xã hội mini

**Backend Quarkus 3.40.1 (Java 17) · Frontend Flutter (Material 3) · PostgreSQL · JWT · WebSocket · AI chatbot**

[![Flutter](https://img.shields.io/badge/Flutter-Material%203-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Quarkus](https://img.shields.io/badge/Quarkus-3.40.1-4695EB?logo=quarkus&logoColor=white)](https://quarkus.io)
[![Java](https://img.shields.io/badge/Java-17-orange?logo=openjdk&logoColor=white)](https://openjdk.org)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white)](https://www.postgresql.org)

</div>

---

## 1. Giới thiệu

**Konnexus** là đồ án môn học xây dựng một mạng xã hội thu nhỏ theo mô hình client–server,
gồm hai phần nằm trong cùng repository:

| Thành phần | Công nghệ | Thư mục | Cổng |
|---|---|---|---|
| **Backend** | Quarkus 3.40.1, Java 17, Hibernate ORM Panache, PostgreSQL (Neon/local), SmallRye JWT, WebSocket Next, Cloudinary, LangChain4j + Groq | `src/main/java`, `src/main/resources` | `8080` |
| **Frontend** | Flutter (Dart >= 3.4), Material 3, `http`, `shared_preferences`, `cached_network_image`, `share_plus`, `image_picker`, `url_launcher` | `frontend/lib` | — |

> Frontend **không** dùng Bloc/Riverpod/Provider: toàn bộ state dùng
> `ChangeNotifier` + `ListenableBuilder`, service locator là `AppScope` (InheritedWidget).

- Repository: <https://github.com/NguyenAnhVan335/konnexus_android_team2>
- Nhánh phát triển chính: **`vanna`**
- Hướng dẫn cài đặt chi tiết từng bước: **[SETUP.md](SETUP.md)**

---

## 2. Tính năng

| Nhóm | Chức năng |
|---|---|
| **Xác thực** | Đăng ký (kèm xác thực email), đăng nhập JWT, khôi phục phiên, đăng xuất, đổi mật khẩu (kiểm tra mật khẩu hiện tại), quên mật khẩu (token dùng một lần, hạn 30 phút, gửi qua email/log) |
| **Bài viết** | Bảng tin phân trang + kéo làm mới, Khám phá (trending theo 7/30/365 ngày), tạo/sửa/xoá mềm, quyền riêng tư `PUBLIC` / `FRIENDS` / `PRIVATE`, media upload qua Cloudinary, hashtag, chia sẻ bài, **lưu bài viết (bookmark)** + màn "Bài viết đã lưu" |
| **Tương tác** | 6 loại cảm xúc (`LIKE`, `LOVE`, `HAHA`, `WOW`, `SAD`, `ANGRY`), bình luận + trả lời dạng cây, cảm xúc cho bình luận |
| **Kiểm duyệt & báo cáo** | Người dùng báo cáo bài viết/bình luận từ menu "..." (lý do mẫu + mô tả, tổng ≤ 500 ký tự), chống báo cáo trùng còn chờ xử lý; admin gỡ nội dung, khóa tác giả hoặc bỏ qua báo cáo |
| **Bạn bè** | Tìm kiếm người dùng, gửi/nhận lời mời, chấp nhận/từ chối/huỷ, bỏ kết bạn, trạng thái quan hệ, **chặn/bỏ chặn người dùng** (chặn cũng huỷ kết bạn; ẩn khỏi tìm kiếm/feed của nhau và không cho nhắn tin) |
| **Tin nhắn** | Chat 1-1 và chat nhóm, **realtime qua WebSocket**, trạng thái đang nhập (typing), đã đọc (read receipt ở chat 1-1), gửi ảnh trong chat (bấm xem toàn màn hình), tạo nhóm + **thông tin nhóm** (thành viên/vai trò/online, đổi tên/ảnh, thêm thành viên từ bạn bè, kick/đổi quyền, rời nhóm, tự chuyển quyền ADMIN), **tin hệ thống** cho thao tác nhóm, **phân cách ngày** + gom tin theo người gửi, trạng thái đang gửi/gửi lỗi (chạm để gửi lại), nút cuộn xuống khi có tin mới; **trả lời tin nhắn, sửa trong 15 phút, thu hồi (quản trị nhóm thu hồi được tin người khác)**, **tắt thông báo/ghim hội thoại**; badge số chưa đọc + thông báo tin mới trong app (poll 6 giây) |
| **Chatbot "Charles"** | Trả lời tự động khi được tag `@charles` trong hội thoại (Groq — `openai/gpt-oss-120b`, đổi được qua `GROQ_MODEL` hoặc cấu hình quản trị + restart), prompt hệ thống và giới hạn số lượt/giờ mỗi người dùng cấu hình từ trang admin |
| **Thông báo** | Danh sách thông báo, badge số chưa đọc, đánh dấu đã đọc, xoá thông báo; thông báo hệ thống (`SYSTEM`) hiển thị nội dung tuỳ biến và không điều hướng khi thiếu `post_id` |
| **Hồ sơ** | Trang cá nhân (mình/người khác), chỉnh sửa hồ sơ + avatar, lịch sử hoạt động, cài đặt giao diện |
| **Nhóm (Groups)** | Tạo/tham gia nhóm, duyệt yêu cầu thành viên, bài đăng nhóm chờ duyệt, phân quyền thành viên |
| **Quản trị (ADMIN)** | Dashboard thống kê thật (7/30 ngày, biểu đồ vẽ bằng `CustomPainter`), top hashtag/người dùng, thẻ **sức khỏe hệ thống** (DB/WebSocket/tin giờ/JVM/uptime, tự làm mới 15 giây), kiểm duyệt bài viết (tìm kiếm, lọc đang hiển thị/đã gỡ + **lọc theo tác giả/khoảng ngày**), hàng đợi báo cáo theo trạng thái + **loại đối tượng** kèm badge số chờ xử lý, gửi thông báo hệ thống + **lịch sử thông báo**, quản lý người dùng (khóa/đổi role/xóa, **sắp xếp mới nhất/hoạt động gần nhất/tên**, **chi tiết người dùng** với thống kê + 5 hoạt động + gửi thông báo riêng) & phòng chat, nhật ký thao tác admin, **cấu hình Charles** (prompt/model/giới hạn lượt mỗi giờ + kiểm tra `/bot/health`), **xuất CSV** người dùng/thống kê (UTF-8 BOM, chống CSV injection) |

---

## 3. Kiến trúc hệ thống

```
┌─────────────────────────────┐
│   Flutter App (Android)     │
│  ChangeNotifier + AppScope  │
└──────────────┬──────────────┘
               │  REST (HTTP + JWT)          WebSocket
               ▼                                  │
┌─────────────────────────────────────────────────┴──────────────┐
│                     Quarkus Backend (:8080)                    │
│  Controller (@Authenticated) → Service (@Transactional)        │
│        → Repository (Panache) → Entity (JPA)                   │
│  WebSocket /chat/{conversation_id}?token=<JWT>                 │
└───────┬───────────────────────┬───────────────────────┬────────┘
        │                       │                       │
        ▼                       ▼                       ▼
 PostgreSQL (Neon)        Cloudinary (media)      Groq API (AI)
```

- **Bảo mật**: hầu hết endpoint gắn `@Authenticated`; JWT chứa `sub` = UUID người dùng,
  `groups` = `USER`/`ADMIN`. Controller admin dùng `@RolesAllowed("ADMIN")`.
- **Lỗi**: `ApiException` + `ApiExceptionMapper` trả JSON `{message, code?}`.
- **Schema**: Hibernate `schema-management.strategy=update` (chưa dùng Flyway migration).
- **Frontend**: luồng khởi động `main()` → `AppServices.bootstrap()` → `AppScope` →
  `MaterialApp(onGenerateRoute: AppRouter)` → `AppGate` (Splash / Login / MainShell).
- **Kiểm thử & CI**: backend chạy `@QuarkusTest` trên H2 (không cần DB thật),
  frontend dùng `flutter_test` + `MockClient` (không chạm mạng). GitHub Actions
  (`.github/workflows/ci.yml`) chạy `./mvnw -q test`, `flutter analyze`,
  `flutter test` và kiểm tra format cho push/PR vào `main`/`vanna`.

---

## 4. Cấu trúc thư mục

```
konnexus_android_team2/
├─ pom.xml                      # Maven / Quarkus backend
├─ mvnw.cmd, mvnw               # Maven wrapper
├─ README.md                    # (file này)
├─ SETUP.md                     # Hướng dẫn cài đặt & chạy chi tiết
├─ src/main/java/com/meta/junior/
│  ├─ controller/               # REST resources (auth, user, post, chat, group, admin...)
│  ├─ service/                  # Nghiệp vụ (+ impl/)
│  ├─ repository/               # Panache repositories
│  ├─ entity/                   # JPA entities
│  ├─ dto/                      # Request/response DTO
│  ├─ common/                   # Enum, ApiResponse, util
│  ├─ exception/                # ApiException + ExceptionMapper
│  └─ websocket/                # ChatWebSocket + WebSocketAuthFilter
├─ src/main/resources/
│  ├─ application.properties    # Cấu hình DB, JWT, CORS, Cloudinary, AI
│  └─ jwt/                      # Khóa ký/xác thực JWT môi trường dev
└─ frontend/
   ├─ pubspec.yaml              # Dependencies + assets
   ├─ android/                  # Cấu hình Android (Gradle, manifest, icon)
   ├─ test/                     # Unit test (ApiClient, models)
   └─ lib/
      ├─ main.dart, app.dart    # Bootstrap + MaterialApp + AppGate
      ├─ config/                # ApiConfig (base URL, timeout)
      ├─ core/                  # ApiClient, JWT utils, AppServices/AppScope, PreferencesStore
      ├─ models/                # Post, User, Comment, Chat, Notification...
      ├─ services/              # Gọi REST + WebSocket
      ├─ state/                 # ChangeNotifier controllers
      ├─ navigation/            # AppRoutes, AppRouter, AppArguments
      ├─ features/              # auth, shell, home, explore, messages, friends,
      │                         # profile, search, notifications, post, admin
      ├─ widgets/               # Widget dùng chung
      ├─ theme/                 # AppColors, AppSpacing, AppTheme
      └─ utils/                 # validators, formatters, share_utils
```

---

## 5. Yêu cầu môi trường

| Công cụ | Phiên bản / ghi chú |
|---|---|
| **JDK** | 17 (Temurin 17.0.x) — backend và Gradle Android đều dùng Java 17 |
| **Maven** | Không cần cài — dùng `mvnw.cmd` (Windows) / `./mvnw` (macOS/Linux) |
| **PostgreSQL** | 14+ (local) hoặc database **Neon** (cloud) |
| **Flutter SDK** | 3.24+ (Dart >= 3.4); đã kiểm chứng với Flutter 3.47.7 / Dart 3.13.5 |
| **Android SDK** | Platform 36, Build-Tools 35, NDK 28.2.13676358, CMake 3.22.1 |
| **Thiết bị** | Android Emulator (API 30+) hoặc điện thoại thật Android 5.0+ |
| **Tài khoản dịch vụ** | Cloudinary (upload media), Groq (chatbot) — có thể bỏ trống nếu không dùng |

---

## 6. Cài đặt nhanh (5 bước)

> Chi tiết đầy đủ, kèm xử lý lỗi: xem **[SETUP.md](SETUP.md)**.

### Bước 1 — Clone mã nguồn

```powershell
git clone https://github.com/NguyenAnhVan335/konnexus_android_team2.git
cd konnexus_android_team2
git checkout vanna
```

### Bước 2 — Tạo database PostgreSQL

```sql
CREATE DATABASE konnexus_db;
CREATE USER konnexus WITH PASSWORD 'konnexus';
GRANT ALL PRIVILEGES ON DATABASE konnexus_db TO konnexus;
```

> Dùng Neon: tạo project → copy **JDBC connection string** (thêm `?sslmode=require` nếu cần).

### Bước 3 — Cấu hình biến môi trường và chạy backend

```powershell
$env:DB_JDBC_URL   = "jdbc:postgresql://localhost:5432/konnexus_db"
$env:DB_USERNAME   = "konnexus"
$env:DB_PASSWORD   = "konnexus"
$env:CLOUDINARY_URL = "cloudinary://<api_key>:<api_secret>@<cloud_name>"
$env:GROQ_API_KEY  = "gsk_<your_key>"
$env:GROQ_MODEL    = "openai/gpt-oss-120b"   # tùy chọn: đổi model Groq khi cần
$env:QUARKUS_HTTP_HOST = "0.0.0.0"      # cần khi chạy app trên điện thoại thật

.\mvnw.cmd quarkus:dev
```

Backend chạy tại `http://localhost:8080` (Dev UI: `http://localhost:8080/q/dev`).
Lần chạy đầu, Hibernate tự tạo bảng.

### Bước 4 — Tạo tài khoản

Đăng ký qua app hoặc bằng curl:

```powershell
curl.exe -X POST http://localhost:8080/api/auth/register `
  -H "Content-Type: application/json" `
  -d '{\"username\":\"demo\",\"email\":\"demo@konnexus.dev\",\"password\":\"123456\"}'
```

Tài khoản mới ở trạng thái **chưa xác thực**. Link xác thực được **ghi ra log backend**
(chưa cấu hình SMTP), dạng:

```
[EmailVerification] Gửi email xác thực tới demo@konnexus.dev. Mở link: http://localhost:8080/api/auth/verify?token=...
```

Mở link đó bằng trình duyệt (trên máy chạy backend) rồi đăng nhập.
Muốn cấp quyền admin: cập nhật trực tiếp DB
`UPDATE users SET role = 'ADMIN' WHERE email = 'demo@konnexus.dev';`.

> Demo nhanh (chưa có SMTP): đặt `REQUIRE_EMAIL_VERIFICATION=false` trước khi chạy
> backend để tài khoản đăng ký xong dùng được ngay. Đăng nhập sai 5 lần trong
> 15 phút sẽ bị tạm khoá và trả `429` với JSON `{"message": ...}`.

### Bước 5 — Chạy ứng dụng Flutter

```powershell
cd frontend
flutter pub get
flutter run --dart-define=KONNEXUS_API_BASE_URL=http://10.0.2.2:8080
```

| Nơi chạy app | URL backend |
|---|---|
| Android Emulator | `http://10.0.2.2:8080` (mặc định) |
| Điện thoại thật cùng Wi-Fi | `http://<IP-LAN-máy-tính>:8080` (xem `ipconfig`) |
| Backend trên máy khác | `http://<IP-máy-backend>:8080` |

---

## 7. Cấu hình

### 7.1 Backend — biến môi trường

`src/main/resources/application.properties` đọc các biến sau (không commit giá trị thật):

| Biến | Bắt buộc | Ý nghĩa |
|---|---|---|
| `DB_JDBC_URL` | ✅ | `jdbc:postgresql://<host>:5432/<db>` |
| `DB_USERNAME`, `DB_PASSWORD` | ✅ | Tài khoản PostgreSQL/Neon |
| `CLOUDINARY_URL` | ✅ khi upload media | `cloudinary://<api_key>:<api_secret>@<cloud_name>` |
| `GROQ_API_KEY` | ✅ khi dùng chatbot | API key Groq (OpenAI-compatible) |
| `GROQ_MODEL` | ❌ | Mặc định `openai/gpt-oss-120b`; model cũ `llama-3.3-70b-versatile` đã bị Groq gỡ |
| `JWT_PRIVATE_KEY_LOCATION`, `JWT_PUBLIC_KEY_LOCATION` | ❌ | Mặc định `jwt/privateKey.pem`, `jwt/publicKey.pem`. **Khóa trong repo chỉ để demo — phải sinh cặp khóa mới khi triển khai thật** và không commit khóa thật |
| `JWT_ISSUER` | ❌ | Mặc định `konnexus-jwt` (dùng chung cho ký và `mp.jwt.verify.issuer`) |
| `JWT_TTL_SECONDS` | ❌ | Thời hạn token, mặc định `604800` (7 ngày) |
| `REQUIRE_EMAIL_VERIFICATION` | ❌ | Mặc định `true`; đặt `false` để đăng ký xong dùng ngay (demo, chưa có SMTP) |
| `SQL_LOG` | ❌ | `true/false` — log câu lệnh SQL của Hibernate, mặc định `false` |
| `QUARKUS_HTTP_HOST` | ❌ | Đặt `0.0.0.0` để thiết bị khác trong LAN truy cập |

### 7.2 Frontend — địa chỉ backend

Cấu hình tập trung tại `frontend/lib/config/api_config.dart`, ghi đè khi chạy/build:

```powershell
flutter run   --dart-define=KONNEXUS_API_BASE_URL=http://192.168.1.20:8080
flutter build apk --debug --dart-define=KONNEXUS_API_BASE_URL=http://192.168.1.20:8080
```

WebSocket tự động suy ra từ URL này (`http` → `ws`, `https` → `wss`).

---

## 8. API chính

| Nhóm | Endpoint tiêu biểu |
|---|---|
| **Auth** | `POST /api/auth/login` (sai 5 lần/15 phút → `429`), `POST /api/auth/register`, `GET /api/auth/verify?token=`, `POST /api/auth/forgot-password` (`{email}` → luôn cùng thông báo), `POST /api/auth/reset-password` (`{token, new_password ≥ 6}`, token hết hạn sau 30 phút) |
| **Upload** | `POST /api/upload` (multipart, field `file`) → `{"url": "..."}` |
| **User** | `GET /api/users`, `PUT /api/users/{id}` (chỉ tự sửa hồ sơ của mình; lưu cả `note`/`birthday`/`address`/`gender`), `PUT /api/users/password`, `GET /api/users/search?keyword=`, `PUT /api/users/status?online=`; `POST /api/users` chỉ dành cho `ADMIN`; `DELETE /api/users/{id}` chỉ `ADMIN` — ẩn danh tài khoản (`deleted_<uuid8>`), không xoá cứng và không cho tự xoá mình/xoá ADMIN khác |
| **Post** | `GET/POST /api/v1/posts`, `GET /api/v1/posts/{id}`, `/feed`, `/user/{userId}`, `/trending`, `GET /api/v1/posts/search`, `/tags/{tagName}`; lưu bài: `POST/DELETE /api/v1/posts/{id}/bookmark`, `GET /api/v1/posts/bookmarks?page=&size=` (lọc bài đã xoá/không còn quyền xem, DTO có `bookmarked`) |
| **Interaction** | `POST /api/v1/posts/{postId}/reactions`, `GET/POST /api/v1/posts/{postId}/comments`, `POST/GET .../comments/{commentId}/reactions` |
| **Friendship** | `/api/friends/...` — danh sách bạn, lời mời, chấp nhận/từ chối/huỷ, trạng thái quan hệ |
| **Chat REST** | `GET/POST /api/conversations` và `POST /api/conversations/direct/{userId}` (trả `ConversationSummaryDTO`: `unread_count`, `other_user_online`, `last_message`, `last_message_type`, `muted`, `pinned`, ...), `POST /api/conversations/{id}/read`, `PUT /api/conversations/{id}/settings` (`{muted?, pinned?}`), `GET /api/conversations/{id}/members` (kèm `group_role`, `avatar_url`, `is_online`), `GET /api/conversations/{id}/online-users`, `GET/POST /api/messages` (trả `MessageViewDTO` kèm `username`/`avatar_url`/`message_type`/`edited_at`/`is_recalled`/`reply_to`; POST nhận thêm `reply_to_id`), `PUT /api/messages/{id}` (`{content}`, chỉ người gửi, trong 15 phút, không phải tin ảnh/SYSTEM), `DELETE /api/messages/{id}` (thu hồi; người gửi hoặc ADMIN nhóm), `GET /api/messages/recent/{id}`. Quản lý nhóm: `PUT/DELETE /api/conversations/{id}`, `POST /api/conversations/{id}/members`, `PUT .../members/{userId}/role`, `DELETE .../members/{userId}` — chỉ ADMIN của nhóm hoặc ADMIN hệ thống; chat DIRECT trả 403 |
| **Block** | `GET /api/blocks` (danh sách người đã chặn), `POST /api/blocks/{userId}`, `DELETE /api/blocks/{userId}` — chặn 2 chiều với chat 1-1/lời mời kết bạn/tìm kiếm/feed và huỷ kết bạn |
| **Chat WS** | `ws://<host>:8080/chat/{conversation_id}?token=<JWT>` |
| **Notification** | `GET/POST/PUT/DELETE /api/v1/notifications` — DTO/entity trả thêm `message` (dùng cho loại `SYSTEM`) |
| **Report** | `POST /api/v1/reports` (`{target_type: POST\|COMMENT\|USER, target_id, reason ≤ 500}`) — kiểm tra đối tượng tồn tại, chặn tự báo cáo mình và báo cáo trùng còn `PENDING` (409) |
| **Group** | `/api/groups` (tạo/tham gia/duyệt thành viên), `/api/groups/{id}/posts` (bài nhóm + duyệt) |
| **Hashtag** | `GET /api/v1/hashtags/trending`, `GET /api/v1/hashtags/search` |
| **Activity** | `GET /api/activities?from=&to=` — lịch sử hoạt động của chính mình |
| **Admin** | `GET /api/admin/dashboard`; `GET /api/admin/stats?days=7` hoặc `days=30` (`summary` + `series` đủ N ngày kể cả ngày 0 + `topHashtags`/`topUsers` + `bot` với số liệu thật); `GET /api/admin/users?keyword=&role=&status=active\|banned\|online&sort=newest\|active\|name&page=&size=` (phân trang ở server, trả `is_banned`), `PUT /api/admin/users/{id}/ban` (`{banned}`), `PUT /api/admin/users/{id}/role` (`{role}`), `GET /api/admin/users/{id}/detail` (hồ sơ + `stats` bài/bình luận/tin nhắn/bạn bè/báo cáo + 5 `recent_activities`), `POST /api/admin/users/{id}/notify` (`{message ≤ 500}` → thông báo `SYSTEM` riêng + audit); `GET /api/admin/rooms?keyword=&page=&size=` (kèm `member_count`, `message_count`, `last_message_at`), `DELETE /api/admin/rooms/{id}` (dọn message/message_reads/participants); `GET /api/admin/audit?page=&size=` (kèm `admin_username`); `POST /api/admin/bot/toggle` — trạng thái lưu ở bảng `system_configs`; `GET/PUT /api/admin/bot/config` (`system_prompt`, `model`, `max_replies_per_user_per_hour`; 0 = không giới hạn; model đổi cần restart BE), `GET /api/admin/bot/health` (không trả API key); `GET /api/admin/posts?keyword=&deleted=false\|true\|all&author=&from=&to=&page=&size=` (kèm số reaction/comment + `is_deleted`; `from`/`to` dạng `yyyy-MM-dd`), `DELETE /api/admin/posts/{id}` (xóa mềm + thông báo `SYSTEM` cho tác giả), `POST /api/admin/posts/{id}/restore`; `GET /api/admin/reports?status=PENDING\|RESOLVED\|DISMISSED&target_type=POST\|COMMENT\|USER&page=&size=` (kèm trích đoạn đối tượng + tên người báo cáo), `PUT /api/admin/reports/{id}` (`{status, action?: DELETE_TARGET\|BAN_USER\|NONE}`); `POST /api/admin/announcements` (`{message ≤ 500}` → tạo thông báo `SYSTEM` cho mọi user active + lưu lịch sử), `GET /api/admin/announcements?page=&size=` (kèm `admin_username`, `recipients`); `GET /api/admin/system/health` (DB + `latency_ms`, `websocket_connections`, `messages_last_hour`, bộ nhớ JVM, `uptime_seconds`, trạng thái bot, `api_level`); `GET /api/admin/export/users.csv` và `GET /api/admin/export/stats.csv` (UTF-8 BOM, escape dấu phẩy/nháy kép/xuống dòng, chặn CSV injection). Mọi thao tác ghi đều lưu `/api/admin/audit`. Vẫn giữ `/api/admin/users/list` và `/api/admin/rooms/list`. Tài khoản bị khóa: đăng nhập trả `403` "Tài khoản đã bị khóa" và token cũ bị `BannedUserFilter` chặn |

### WebSocket realtime

Client gửi JSON `MessageRequestDTO` với `type`:

| `type` | Hành vi |
|---|---|
| `CHAT` | Lưu DB và broadcast tin nhắn (nhận thêm `reply_to_id`) |
| `TYPING` | Broadcast trạng thái đang nhập |
| `READ` | Đánh dấu đã đọc + broadcast |

Server còn broadcast `type = "UPDATE"` (kèm `MessageViewDTO`) khi một tin được sửa
hoặc thu hồi qua REST; FE cập nhật bong bóng tại chỗ và làm mới preview hội thoại.

JWT được truyền qua query `?token=`; `WebSocketAuthFilter` chuyển thành header
`Authorization: Bearer ...` cho handshake. Tin nhắn có `@charles` (gửi qua cả
WebSocket lẫn `POST /api/messages`) đều được `BotReplyService` xử lý bất đồng bộ:
lưu tin bot vào DB trước rồi broadcast entity thật qua `ChatBroadcaster`.
Tin nhắn gửi qua REST cũng được broadcast để client đang mở WS nhận ngay.

Lưu ý vận hành chat:

- Chỉ thành viên của hội thoại mới mở được WebSocket / xem thành viên / gửi tin
  (người lạ nhận 403 JSON `{"message": ...}`, WebSocket bị đóng).
- `type` thiếu hoặc null được coi là `CHAT`; lỗi khi xử lý một tin không làm
  đóng kết nối.
- `unread_count` tính từ `participants.last_read_at`; `POST
  /api/conversations/{id}/read` và WS `READ` đều dời mốc này.
- `PresenceService` chạy mỗi 30 giây, đặt `is_online=false` cho user có
  `last_seen` cũ hơn 90 giây; dashboard admin dọn trạng thái trước khi đếm.
- Tạo nhóm (`POST /api/conversations`) và thêm thành viên (`POST
  /api/conversations/{id}/members`) chỉ chấp nhận **bạn bè đã `ACCEPTED`**
  (`FriendshipRepo.areFriends`), loại id trùng/chính mình và giới hạn tối đa
  **50 thành viên**; người lạ nhận `400 {"message":"Chỉ có thể thêm bạn bè vào
  nhóm."}`. Tài khoản `ADMIN` hệ thống (JWT group `ADMIN`) không bị giới hạn.
- Thao tác nhóm (tạo nhóm, thêm/xóa/rời nhóm, đổi tên/ảnh, đổi quyền) sinh tin
  hệ thống `message_type = "SYSTEM"` với `user_id` là người thực hiện; tin này
  được broadcast WS `type=CHAT`, hiển thị dạng dòng chữ nhỏ ở FE và không tính
  vào `unread_count` của chính người thực hiện. Tin thường dùng `"TEXT"`, dữ
  liệu cũ `null` được coi là `TEXT`.
- Không thể hạ quyền quản trị viên cuối cùng (`400 {"message": ...}`). Khi ADMIN
  cuối cùng bị kick/rời nhóm, người vào nhóm sớm nhất (`participants.joined_at`,
  dữ liệu cũ null coi như vào trước) được chuyển thành ADMIN; nếu nhóm hết thành
  viên thì hội thoại, tin nhắn và bản ghi đã đọc bị xóa.

---

## 9. Build & kiểm thử

```powershell
# ===== Backend =====
.\mvnw.cmd test                       # unit/integration test
.\mvnw.cmd package -DskipTests        # build jar
java -jar target\quarkus-app\quarkus-run.jar

# ===== Frontend =====
cd frontend
flutter pub get
flutter analyze                       # static analysis
flutter test                          # unit test
dart format --output=none --set-exit-if-changed lib test

# Build APK (debug)
flutter build apk --debug --dart-define=KONNEXUS_API_BASE_URL=http://192.168.1.20:8080

# Cài lên điện thoại qua ADB
adb install -r -d frontend\build\app\outputs\flutter-apk\app-debug.apk
```

APK nằm tại `frontend/build/app/outputs/flutter-apk/app-debug.apk`.
Sau khi sửa **backend**: rebuild jar + restart (không cần build lại APK).
Sau khi sửa **frontend**: build lại APK hoặc dùng `flutter run` (hot reload).

### CI và quy trình phát hành

- Mỗi push/PR vào `main` hoặc `vanna`, GitHub Actions chạy 2 job: **backend**
  (`./mvnw -q test` trên H2, cache Maven) và **frontend** (`flutter pub get`,
  `flutter analyze`, `flutter test`, `dart format --set-exit-if-changed`).
- Không cần secret nào trong CI. Trước khi merge, chạy lại 2 lệnh test ở máy:
  `.\mvnw.cmd -q test` và `flutter test`.
- Các bước đóng gói jar + kiểm tra `/q/openapi` + build APK với đúng
  `KONNEXUS_API_BASE_URL`: xem **[RELEASE.md](RELEASE.md)**.

---

## 10. Xử lý sự cố nhanh

| Triệu chứng | Nguyên nhân thường gặp | Cách xử lý |
|---|---|---|
| App báo lỗi mạng / `Connection refused` | Sai IP backend hoặc backend chưa chạy | Kiểm tra `ipconfig`, chạy BE với `QUARKUS_HTTP_HOST=0.0.0.0`, build lại APK với IP đúng |
| Emulator không kết nối được `localhost` | Emulator không dùng chung localhost với máy tính | Dùng `http://10.0.2.2:8080` |
| `401 Unauthorized` | Token hết hạn / chưa đăng nhập | Đăng nhập lại (app tự `popToRoot` khi gặp 401) |
| Đăng nhập báo tài khoản chưa kích hoạt | Chưa mở link xác thực email | Tìm `[EmailVerification]` trong log backend và mở link |
| Quên mật khẩu không nhận được email | Dự án chưa cấu hình SMTP (`quarkus-mailer`) | Tìm `[PasswordReset]` trong log backend để lấy token/link; token dùng một lần và hết hạn sau 30 phút |
| Không thấy nút "Thông tin nhóm" | Màn thông tin nhóm chỉ có ở chat nhóm; chat 1-1 mở thông tin cá nhân gọn | Bấm vào tiêu đề/avatar hoặc biểu tượng ⓘ/người ở góc phải app bar |
| "Đã xem" không hiển thị | Chỉ áp dụng chat 1-1 và cần WebSocket | Kiểm tra kết nối `ws://<host>:8080/chat/{id}?token=`; trên web (`dart:io` không có) chỉ có REST nên không nhận sự kiện READ |
| `403` ở màn hình admin | Tài khoản không có role `ADMIN` | `UPDATE users SET role='ADMIN' WHERE email='...'` rồi đăng nhập lại |
| Lỗi upload ảnh | Thiếu/sai `CLOUDINARY_URL` hoặc file vượt hạn mức Cloudinary | Kiểm tra biến môi trường; Cloudinary free ~10 MB ảnh / ~100 MB video |
| Chatbot không trả lời | Thiếu `GROQ_API_KEY`, bot bị tắt, hoặc `GROQ_MODEL` trỏ tới model đã bị gỡ (`llama-3.3-70b-versatile` → 404 `model_not_found`) | Kiểm tra key; bật bot trong trang Admin; đặt `GROQ_MODEL=openai/gpt-oss-120b` (hoặc model Groq còn hỗ trợ) |
| BE đang chạy bản cũ → 404 khi vào màn Admin | Jar backend chưa có endpoint `/api/admin/*` mới (chưa rebuild/restart) | Build lại jar và tắt hẳn tiến trình Java cũ rồi chạy lại; kiểm tra `/q/openapi` có endpoint mới |
| Charles không trả lời | Thiếu `GROQ_API_KEY`, bot bị tắt trong Admin, hoặc model Groq không còn hỗ trợ | Gọi `GET /api/admin/bot/health` (token ADMIN) để xem lý do; bật bot; đặt `GROQ_MODEL=openai/gpt-oss-120b` rồi restart |
| Gradle báo JDK sai | Flutter chọn JDK > 17 | `flutter config --jdk-dir="C:\Program Files\Eclipse Adoptium\jdk-17..."` |
| Gradle tải NDK rất lâu | Mạng chậm | Xem hướng dẫn tải NDK thủ công trong [SETUP.md](SETUP.md) |

---

## 11. Tài liệu

| Tài liệu | Nội dung |
|---|---|
| [SETUP.md](SETUP.md) | Hướng dẫn cài đặt & chạy app từ A–Z (Windows), kiểm thử API, xử lý lỗi |
| [RELEASE.md](RELEASE.md) | Quy trình phát hành: build jar, kiểm tra `/q/openapi`, build APK với đúng `KONNEXUS_API_BASE_URL` |
| `docs/PROJECT_STRUCTURE.md` | Kiến trúc chi tiết, luồng dữ liệu, quy ước code (file nội bộ) |
| `docs/FE_IMPLEMENTATION_REPORT.md` | Báo cáo triển khai frontend (file nội bộ) |

> Thư mục `docs/` nằm trong `.gitignore` (tài liệu nội bộ của nhóm).

---

## 12. Quy ước đóng góp

- Nhánh: `main` (ổn định) ← `vanna` (phát triển) ← nhánh tính năng `feat/<ten>`.
- Commit theo dạng: `feat(chat): ...`, `fix(post): ...`, `docs: ...`.
- Code style:
  - **Dart**: 2 space, `flutter analyze` phải sạch, comment/chuỗi UI tiếng Việt.
  - **Java**: constructor/field injection, `@Transactional` ở tầng service, DTO đặt trong `dto/`.
- Không commit khóa bí mật thật (`GROQ_API_KEY`, `CLOUDINARY_URL`, mật khẩu DB) — dùng biến môi trường.

---

<div align="center">

**Konnexus** — Đồ án môn học Lập trình Android · Nhóm `konnexus_android_team2`

</div>

