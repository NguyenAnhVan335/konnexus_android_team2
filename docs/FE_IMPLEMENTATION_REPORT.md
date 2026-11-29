# Báo cáo triển khai Frontend — Konexus (Flutter)

> Phạm vi: xây dựng frontend Flutter cho mạng xã hội Konexus, kết nối backend Quarkus có sẵn trong repository.
> Ngày thực hiện: 19/10/2026.

---

## 1. Tổng quan

### 1.1. Công nghệ

| Hạng mục | Lựa chọn |
|---|---|
| Framework | Flutter (Material 3), Dart 3.13.5 |
| Điều hướng | `Navigator` + named routes (`AppRouter.onGenerateRoute`) |
| Quản lý trạng thái | `ChangeNotifier` + `ListenableBuilder` + `InheritedWidget` (`AppScope`) — không dùng thư viện ngoài |
| Gọi API | `package:http` |
| Ảnh mạng | `cached_network_image` (cache avatar/ảnh bài viết) |
| Lưu trữ cục bộ | `shared_preferences` (token, theme, từ khoá tìm kiếm) |
| Nền tảng | Android (điện thoại/emulator) |

Chỉ thêm 3 thư viện (`http`, `shared_preferences`, `cached_network_image`); không thêm DI/state-management/router/UI kit bên ngoài để giữ dự án ở quy mô môn học.

### 1.2. Phạm vi đã hoàn thành

- Đăng nhập, đăng ký, khôi phục phiên, đăng xuất.
- Bảng tin phân trang + kéo làm mới + tải thêm; Khám phá (bài nổi bật theo 7/30/365 ngày).
- Tạo, sửa, xoá mềm bài viết; quyền riêng tư PUBLIC/FRIENDS/PRIVATE; media bằng URL; cảm xúc; bình luận.
- Bạn bè: danh sách, lời mời nhận/gửi, chấp nhận/từ chối/huỷ, bỏ kết bạn.
- Trang cá nhân (mình/người khác), chỉnh sửa hồ sơ, tìm kiếm người dùng, thông báo & chat (mock), cài đặt.
- 14 màn hình/nhóm màn hình, 14 widget dùng chung, 10 controller trạng thái, **20 endpoint backend** đã kết nối.
- Xử lý **401 tập trung** và **cache ảnh** bằng `cached_network_image`.

### 1.3. Phần chưa hoàn thành (do backend chưa có API)

| Phần | Nguyên nhân |
|---|---|
| Chat thời gian thực | Backend chưa có endpoint/websocket chat |
| Thông báo | Backend chưa có endpoint thông báo |
| Tìm kiếm phía server | FE lọc phía client trên `GET /api/users` |
| Upload ảnh/video | FE nhập URL media |
| Tác giả bình luận | Bảng `post_comments` chưa có `author_id` |
| Trạng thái online | `UserService.updateUserStatus` backend đang rỗng |
| Chạy trên emulator/thiết bị | Máy thực hiện không có AVD (APK đã build thành công) |

## 2. Cấu trúc dự án

```text
frontend/
├── pubspec.yaml / analysis_options.yaml / .gitignore / README.md
├── android/                      # cấu hình Android (manifest, Gradle, icon, MainActivity)
├── lib/
│   ├── main.dart, app.dart
│   ├── config/api_config.dart    # địa chỉ backend (override bằng --dart-define)
│   ├── core/
│   │   ├── api/                  # ApiClient (base URL, header, 401 tập trung), ApiException
│   │   ├── auth/jwt_utils.dart   # giải mã JWT (đọc id người dùng)
│   │   ├── di/                   # AppServices + AppScope (DI thủ công)
│   │   └── storage/              # PreferencesStore (SharedPreferences)
│   ├── models/                   # User, Post, Interaction, Friendship, PageData, Chat, Notification
│   ├── services/                 # auth/post/user/friendship/interaction + chat/notification (mock)
│   ├── state/                    # 10 controller (session, feed, profile, friends, search, ...)
│   ├── navigation/               # routes, arguments, router, navigator (popToRoot cho 401)
│   ├── theme/ utils/ widgets/    # bảng màu, formatter/validator, 14 widget dùng chung
│   ├── data/mock/mock_seed.dart  # dữ liệu mẫu cho chat/thông báo
│   └── features/                 # auth, shell, home, explore, messages, friends, profile,
│                                 # search, notifications, post
└── test/                         # models_test.dart, api_client_test.dart
```

Kiến trúc nhiều lớp, phụ thuộc một chiều: `config` → `core` → `models` → `services` → `state` → `widgets` → `features`.

- **`core/api`**: một `ApiClient` duy nhất giữ base URL + header xác thực; mọi lỗi trả về `ApiException`; hook `onUnauthorized`.
- **`core/di`**: `AppServices` khởi tạo toàn bộ service/controller ở `main()`, chia sẻ qua `AppScope` (InheritedWidget) — không dùng thư viện DI.
- **`models`**: DTO khớp contract backend (kể cả envelope `PageData`).
- **`services`**: mỗi nhóm endpoint một service; `ChatService`/`NotificationService` là interface + mock vì backend chưa có API.
- **`state`**: toàn bộ controller kế thừa `AppChangeNotifier` (bỏ qua `notifyListeners()` sau `dispose`).
- **`widgets`**: thẻ bài viết, media gallery, avatar có cache, app bar, bottom nav, button/input, state views (loading/lỗi/rỗng), dialog, reaction picker.
- **`features`**: màn hình theo nghiệp vụ, mỗi màn hình một file (widget con đặt trong `widgets/` cùng cấp).

## 3. Tình trạng tích hợp Backend

Các endpoint được **xác minh trực tiếp từ mã nguồn backend** (không suy đoán). **20 endpoint đã kết nối.**

| Nhóm | Endpoint | Ghi chú |
|---|---|---|
| Xác thực | `POST /api/auth/login`, `POST /api/auth/register` | id người dùng đọc từ claim `sub` của JWT |
| Hồ sơ | `GET /api/users`, `PUT /api/users/{id}` | backend chưa có `/me` nên FE tìm theo id trong JWT; PUT bắt buộc nhập lại mật khẩu |
| Bài viết | `GET /api/v1/posts`, `GET /api/v1/posts/trending`, `GET/POST/PUT /api/v1/posts/{id}`, `GET /api/v1/users/{userId}/posts` | xoá mềm bằng `PUT {"status":"DELETED"}`; envelope `PageData` |
| Cảm xúc | `POST /api/emojis` | `active=false` khi bỏ cảm xúc |
| Bình luận | `POST /api/comments` | hỗ trợ `cmtId` (trả lời) trong model |
| Bạn bè | `GET /api/friends`, `GET .../requests/received`, `GET .../requests/sent`, `POST .../requests/{id}`, `PUT .../{id}/accept`, `DELETE .../{id}` (từ chối), `DELETE .../{id}/cancel`, `DELETE /api/friends/{id}`, `GET /api/friends/status/{id}` | chỉ chạy ở dev/test (header `X-Test-User-Id`) |

**Cơ chế xác thực FE đang dùng:** `/api/auth/*` không cần header; `/api/users*` gửi `Authorization: Bearer <JWT>`; `/api/v1/posts*` gửi `X-User-Id`; `/api/emojis` + `/api/comments` gửi `authorId` trong body (đúng contract hiện tại).

Một số API đã xác minh nhưng UI chưa gọi (GET emoji/comment theo id, `POST/DELETE /api/users` cho admin...) — không cần thiết cho luồng người dùng hiện tại.

## 4. Kỹ thuật đáng chú ý

### 4.1. Xử lý 401 tập trung

`ApiClient.onUnauthorized` → `SessionController.handleUnauthorized()` (xoá phiên, đặt thông báo một lần) → `AppNavigator.popToRoot()` đưa người dùng về `LoginPage` kèm snackbar. Login/register gọi với `authenticated: false` để sai mật khẩu không bị coi là hết phiên. `AppChangeNotifier` chặn `notifyListeners()` sau `dispose` khi response về muộn (đã có test trong `api_client_test.dart`).

### 4.2. Cache ảnh

`AvatarView` và `MediaGallery` dùng `CachedNetworkImage` với placeholder + ảnh lỗi (avatar dùng chữ cái đầu), tránh tải lại mỗi lần cuộn bảng tin.

## 5. Kiểm chứng

Đã chạy thật với Flutter 3.47.7 / Dart 3.13.5 / JDK 17:

| Lệnh | Kết quả |
|---|---|
| `flutter pub get` | Thành công (76 dependency) |
| `flutter analyze` | **No issues found!** |
| `flutter test` | **14/14 pass** (8 test model + 6 test `ApiClient`/401) |
| `dart format --set-exit-if-changed lib test` | 0/87 file cần đổi |
| `flutter build apk --debug` | Thành công — `app-debug.apk` (149,4 MB) |

Lỗi phát hiện và đã sửa khi chạy thật:

| Lỗi | Cách sửa |
|---|---|
| `undefined_class: ReactionSummary` ở `post_card.dart` | thêm `import '../models/interaction_model.dart'` |
| Lint `prefer_const_constructors`, `use_build_context_synchronously`, `prefer_conditional_assignment` | sửa tại `home_page`, `profile_page`, `profile_controller` |
| Gradle 8.7 không chạy với Java 25 | chọn JDK 17: `flutter config --jdk-dir=...` |
| Flutter 3.47 yêu cầu Gradle ≥ 8.14, Kotlin ≥ 2.2.20 | nâng Gradle 8.14.3, AGP 8.13.0, Kotlin 2.2.20, Java 17 |
| AGP cần NDK 28.2 (do `sqflite_android`/`jni`) nhưng trình tải SDK treo | tải thủ công `android-ndk-r28c` và giải nén vào SDK |
| Test 401 lỗi `Invalid argument (string)` | thêm helper `jsonResponse` với `charset=utf-8` |
| Nguy cơ `notifyListeners` sau `dispose` | thêm `AppChangeNotifier` cho mọi controller |

Backend không bị sửa trong nhiệm vụ này; `ExampleResourceTest` fail sẵn từ trước (thiếu `ExampleResource.java`), không liên quan frontend.

**Chưa kiểm tra được:** chạy app trên emulator/điện thoại (máy không có AVD), luồng end-to-end với backend, build release.

## 6. Hướng dẫn chạy

**Toolchain đã kiểm chứng:** Flutter 3.47.7, JDK 17, Gradle 8.14.3, AGP 8.13.0, Kotlin 2.2.20, NDK 28.2.13676358, CMake 3.22.1 (NDK/CMake do `sqflite_android`/`jni` kéo theo).

```powershell
# 1. Chạy backend (dev mode để Friendship API nhận X-Test-User-Id)
$env:DB_USERNAME="<user>"; $env:DB_PASSWORD="<password>"
$env:DB_JDBC_URL="jdbc:postgresql://<host>/<db>?sslmode=require"
.\mvnw.cmd quarkus:dev          # http://localhost:8080

# 2. Chạy Flutter
cd frontend
flutter pub get
flutter run
```

Cấu hình địa chỉ backend (điện thoại thật không dùng `localhost`):

```bash
flutter run --dart-define=KONNEXUS_API_BASE_URL=http://192.168.1.20:8080
```

Manifest đã bật `usesCleartextTraffic="true"` cho HTTP dev. Chi tiết đăng nhập thử, lưu ý emulator (dùng `10.0.2.2`) và cấu hình JDK 17 xem `frontend/README.md`.

## 7. Hạn chế & việc tiếp theo

### Backend nên bổ sung
1. `GET /api/users/me` trả DTO công khai (hiện `GET /api/users` trả cả `password`).
2. Cập nhật hồ sơ từng phần (PATCH) — tránh bắt buộc nhập lại mật khẩu.
3. `author_id` cho bình luận + trả username/avatar.
4. Cài `UserService.updateUserStatus` để "số người online" có ý nghĩa.
5. Xác thực JWT thật cho Post/Friendship API (bỏ `X-User-Id`, `X-Test-User-Id`).
6. API chat, thông báo, tìm kiếm, upload ảnh, `GET /api/users/{id}` công khai.

### Frontend nên hoàn thiện
1. Chạy thử trên emulator/thiết bị và đăng nhập với backend thật.
2. Widget test cho `PostCard`/`LoginPage`, test tích hợp với backend giả lập.
3. Làm mới `UsersDirectory` khi mở tab; trả lời bình luận (`cmtId`); CI cho analyze/test/build.
4. Cập nhật `docs/POST_API.md` đánh dấu endpoint đã dùng bởi frontend.

### Ghi chú bàn giao
- Toàn bộ mã nguồn mới nằm trong `frontend/`, không sửa backend.
- Báo cáo này: `docs/FE_IMPLEMENTATION_REPORT.md`; hướng dẫn ngắn: `frontend/README.md`.
- Thư mục Android đã được cấu hình sẵn (Gradle wrapper 8.14.3, AGP 8.13.0, Kotlin 2.2.20) để build được ngay; `flutter run` lần đầu tự sinh `android/local.properties`.
