# Chạy Admin Dashboard (Task 5)

Admin Dashboard là màn hình quản trị chạy trên **desktop/web** (Flutter web hoặc
Windows), gọi các endpoint `/api/admin/*` của backend Quarkus.

## 1. Chuẩn bị tài khoản ADMIN

Các endpoint `/api/admin/*` đã bị chặn bởi `@RolesAllowed("ADMIN")` và JWT chỉ
cấp role ADMIN cho tài khoản có `role = 'ADMIN'` trong bảng `users`.

- Đăng ký tài khoản bình thường trên app, sau đó **xác thực email** (mở link
  verify trong log backend, hoặc đặt `is_active = true`).
- Nâng quyền bằng SQL (Neon/psql):

```sql
UPDATE users SET role = 'ADMIN', is_active = true WHERE username = '<username>';
```

- **Đăng nhập lại** sau khi nâng quyền để JWT chứa claim `admin: true`.

> Lưu ý: hiện backend chưa mã hoá mật khẩu (so sánh plaintext) — ngoài phạm vi
> Task 5, không sửa trong task này.

## 2. Chạy backend

```powershell
# Từ thư mục gốc repo
.\mvnw.cmd quarkus:dev
```

CORS đã mở sẵn trong `src/main/resources/application.properties`
(`quarkus.http.cors.origins=*`), nên web/windows gọi `localhost:8080` được.

## 3. Chạy Admin Dashboard trên Chrome (web)

```powershell
cd frontend
& "D:\General\UNI\7\Android\_ui_ref\flutter\bin\flutter.bat" run -d chrome --dart-define=KONNEXUS_API_BASE_URL=http://localhost:8080
```

Mở app → đăng nhập tài khoản ADMIN → **Cài đặt → Bảng điều khiển quản trị**.

## 4. Chạy trên Windows (desktop)

```powershell
cd D:\General\UNI\7\Android\konnexus_android_team2\frontend

& "D:\General\UNI\7\Android\_ui_ref\flutter\bin\flutter.bat" run -d chrome --dart-define=KONNEXUS_API_BASE_URL=http://localhost:8080
```

> Nếu `flutter create`/build báo *"Building with plugins requires symlink
> support. Please enable Developer Mode"*, hãy bật **Developer Mode** trong
> Windows Settings rồi chạy lại.

## 5. Các mục trong dashboard

| Mục | Mô tả |
|---|---|
| Tổng quan | 4 thẻ thống kê (tổng user, tổng bài viết, tổng tin nhắn, user online), thẻ "Số giờ sử dụng" hiển thị "Chưa có dữ liệu" (backend chưa lưu session), và switch bật/tắt bot Charles |
| Người dùng | DataTable phân trang + ô tìm kiếm theo tên/email |
| Phòng chat | DataTable danh sách phòng (1-1/Nhóm) + phân trang |

## 6. Kiểm tra nhanh API (tuỳ chọn)

```powershell
# Lấy token admin
$resp = Invoke-RestMethod -Uri http://localhost:8080/api/auth/login -Method Post `
  -ContentType 'application/json' -Body '{"username":"...","password":"..."}'
$token = $resp.token

Invoke-RestMethod -Uri http://localhost:8080/api/admin/dashboard `
  -Headers @{ Authorization = "Bearer $token" }
```
