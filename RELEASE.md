# Quy trình phát hành Konnexus

> Tài liệu ngắn cho việc đóng gói backend (jar) và frontend (APK) sau khi hoàn
> thành một đợt tính năng. Chạy trên Windows PowerShell; Linux/macOS thay
> `.\mvnw.cmd` bằng `./mvnw`.

## 1. Kiểm tra trước khi phát hành

```powershell
# Backend: test dùng H2 nên không cần DB thật / biến môi trường
.\mvnw.cmd -q test

# Frontend
cd frontend
flutter pub get
flutter analyze
flutter test
dart format --output=none --set-exit-if-changed lib test
```

Chỉ phát hành khi cả 4 lệnh frontend và `mvnw test` đều sạch (CI trong
`.github/workflows/ci.yml` chạy đúng các bước này khi push/PR vào `main`/`vanna`).

## 2. Build và kiểm tra backend (jar)

```powershell
# 1) Build jar (fast-jar của Quarkus)
.\mvnw.cmd -q clean package -DskipTests
# Kết quả: target\quarkus-app\quarkus-run.jar

# 2) Nạp biến môi trường (DB, JWT key, Cloudinary, Groq) theo docs\note.txt
#    rồi chạy thử
java -jar target\quarkus-app\quarkus-run.jar

# 3) Kiểm tra OpenAPI: phải thấy đủ endpoint mới
#    http://localhost:8080/q/openapi   (giao diện: /q/swagger-ui)
```

Đối chiếu nhanh trước khi triển khai:

| Kiểm tra | Kỳ vọng |
|---|---|
| `GET /q/openapi` | Trả JSON, có `/api/admin/bot/health`, `/api/admin/reports`, `/api/v1/reports` |
| `GET /api/admin/system/health` (token ADMIN) | `api_level` khớp `ApiVersion.API_LEVEL` |
| `GET /api/admin/bot/health` (token ADMIN) | JSON trạng thái bot, **không** chứa API key |
| Vào màn Admin trên app | Không 404 (nếu 404: đang chạy jar cũ, xem mục 5) |

## 3. Build APK với đúng địa chỉ backend

```powershell
cd frontend
flutter build apk --release --dart-define=KONNEXUS_API_BASE_URL=https://api.example.com
# Debug (dùng khi cần log):
flutter build apk --debug  --dart-define=KONNEXUS_API_BASE_URL=http://192.168.1.20:8080
```

- `KONNEXUS_API_BASE_URL` phải là địa chỉ **thiết bị truy cập được**: điện thoại
  thật dùng IP LAN/domain, emulator Android dùng `http://10.0.2.2:8080`.
- WebSocket tự suy ra từ URL (`http` → `ws`, `https` → `wss`), không cần define riêng.
- APK nằm tại `frontend\build\app\outputs\flutter-apk\app-release.apk` (hoặc
  `app-debug.apk`).

## 4. Cài và kiểm tra sau phát hành

```powershell
adb install -r -d frontend\build\app\outputs\flutter-apk\app-release.apk
```

Kiểm tra nhanh trên app: đăng nhập → bảng tin tải được → chat 1-1 gửi/nhận →
mở màn Admin (tài khoản `ADMIN`) → thông báo hệ thống.

## 5. Xử lý sự cố khi phát hành

| Triệu chứng | Nguyên nhân | Cách xử lý |
|---|---|---|
| 404 khi vào màn Admin | BE đang chạy jar bản cũ (chưa có `/api/admin/*` mới) | Build lại jar (mục 2) rồi tắt hẳn tiến trình Java cũ và chạy lại |
| `mvnw package` báo không ghi được jar | Tiến trình `java -jar` cũ đang khóa file trong `target` | Tắt backend đang chạy rồi build lại |
| App báo lỗi mạng dù BE chạy | APK build với sai `KONNEXUS_API_BASE_URL` | Build lại APK với IP/domain đúng (mục 3) |
| Charles không trả lời | Thiếu `GROQ_API_KEY`, bot bị tắt hoặc model không còn hỗ trợ | Gọi `GET /api/admin/bot/health` để xem lý do, bật bot trong Admin, đặt `GROQ_MODEL=openai/gpt-oss-120b` |
