package com.meta.junior.service.auth;

import com.meta.junior.common.SystemRole;
import com.meta.junior.dto.LoginRequestDTO;
import com.meta.junior.entity.User;
import com.meta.junior.service.UserService;
import io.smallrye.jwt.build.Jwt;
import jakarta.inject.Inject;
import jakarta.inject.Singleton;
import jakarta.ws.rs.core.Response;
import org.eclipse.microprofile.config.inject.ConfigProperty;

import java.time.Duration;
import java.time.Instant;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

@Singleton
public class JwtService {

    /** Số lần nhập sai tối đa trong một cửa sổ 15 phút, tính theo username. */
    private static final int MAX_FAILED_ATTEMPTS = 5;
    private static final Duration ATTEMPT_WINDOW = Duration.ofMinutes(15);
    private static final long DEFAULT_TTL_SECONDS = 604800L;

    /** Bộ đếm trong bộ nhớ (một instance BE); key là username đã chuẩn hoá. */
    private final Map<String, LoginAttempt> loginAttempts = new ConcurrentHashMap<>();

    @Inject
    UserService userService;

    /** Thời hạn token (giây); mặc định 7 ngày. */
    @ConfigProperty(name = "app.jwt.ttl-seconds", defaultValue = "604800")
    long ttlSeconds;

    /** Issuer lấy từ cấu hình để khớp `mp.jwt.verify.issuer` khi xác thực. */
    @ConfigProperty(name = "mp.jwt.verify.issuer", defaultValue = "konnexus-jwt")
    String issuer;

    /** Đặt false để bỏ qua bước xác thực email (tiện demo khi chưa có SMTP). */
    @ConfigProperty(name = "app.auth.require-email-verification", defaultValue = "true")
    boolean requireEmailVerification;

    public String generateJwt(UUID id,String role){

        // Trước đây truyền `System.currentTimeMillis() + 3600` (millis) vào
        // `expiresAt(long)` vốn nhận epoch seconds khiến token gần như không hết hạn.
        // Nay dùng Instant và thời hạn cấu hình được (mặc định 7 ngày).
        long ttl = ttlSeconds > 0 ? ttlSeconds : DEFAULT_TTL_SECONDS;
        Instant expiresAt = Instant.now().plusSeconds(ttl);
        return Jwt.issuer(issuer)
                .subject(id.toString())
                .groups(role)
                .claim("admin", SystemRole.ADMIN.name().equals(role))
                .expiresAt(expiresAt)
                .sign();
    }

    public Response getToken(LoginRequestDTO dto) {
        if (dto == null || dto.username == null || dto.username.isBlank() || dto.password == null) {
            return Response.status(400)
                    .entity(Map.of("message", "Vui lòng nhập tên đăng nhập và mật khẩu"))
                    .build();
        }

        String attemptKey = dto.username.trim().toLowerCase(Locale.ROOT);
        if (isRateLimited(attemptKey)) {
            return tooManyAttemptsResponse();
        }

        User existing_user = userService.login(dto.username, dto.password);
        if(existing_user==null) {
            recordFailedAttempt(attemptKey);
            if (isRateLimited(attemptKey)) {
                return tooManyAttemptsResponse();
            }
            return Response.status(404)
                    .entity(
                            Map.of("message", "Username or password is incorrect.")
                    )
                    .build();
        }
        // Đăng nhập đúng -> xoá bộ đếm sai của username này.
        loginAttempts.remove(attemptKey);

        // Tài khoản bị quản trị viên khóa: chặn ngay cả khi mật khẩu đúng.
        if (Boolean.TRUE.equals(existing_user.getIs_banned())) {
            return Response.status(Response.Status.FORBIDDEN)
                    .entity(Map.of("message", "Tài khoản đã bị khóa"))
                    .build();
        }

        if (requireEmailVerification && !existing_user.is_active()) {
            return Response.status(Response.Status.FORBIDDEN)
                    .entity(
                            Map.of("message", "Tài khoản chưa xác thực email. Vui lòng kiểm tra email và mở link xác thực.")
                    )
                    .build();
        }
        UUID myId = existing_user.getId();
        String role = existing_user.getRole() == null
                ? SystemRole.USER.name()
                : existing_user.getRole().toString();

        userService.updateUserStatus(myId, true);

        String token = generateJwt(myId, role);
        return Response.ok(
                Map.of("token", token)
                )
                .build();
    }

    /** Còn trong thời gian khoá vì nhập sai quá số lần cho phép hay không. */
    private boolean isRateLimited(String attemptKey) {
        if (attemptKey == null || attemptKey.isEmpty()) {
            return false;
        }
        LoginAttempt attempt = loginAttempts.get(attemptKey);
        if (attempt == null) {
            return false;
        }
        synchronized (attempt) {
            if (attempt.isExpired(Instant.now())) {
                loginAttempts.remove(attemptKey, attempt);
                return false;
            }
            return attempt.failures >= MAX_FAILED_ATTEMPTS;
        }
    }

    private void recordFailedAttempt(String attemptKey) {
        if (attemptKey == null || attemptKey.isEmpty()) {
            return;
        }
        if (loginAttempts.size() > 1000) {
            // Dọn bớt bản ghi hết hạn để map không phình mãi.
            Instant now = Instant.now();
            loginAttempts.entrySet().removeIf(entry -> entry.getValue().isExpired(now));
        }
        loginAttempts.compute(attemptKey, (key, existing) -> {
            Instant now = Instant.now();
            if (existing == null || existing.isExpired(now)) {
                LoginAttempt fresh = new LoginAttempt(now);
                fresh.failures = 1;
                return fresh;
            }
            synchronized (existing) {
                existing.failures++;
            }
            return existing;
        });
    }

    private Response tooManyAttemptsResponse() {
        return Response.status(429)
                .header("Retry-After", ATTEMPT_WINDOW.toSeconds())
                .entity(Map.of(
                        "message",
                        "Bạn đã nhập sai mật khẩu quá " + MAX_FAILED_ATTEMPTS
                                + " lần. Vui lòng thử lại sau 15 phút."))
                .build();
    }

    /** Cửa sổ đếm lần đăng nhập sai của một username. */
    private static final class LoginAttempt {
        private final Instant windowStartedAt;
        private int failures;

        private LoginAttempt(Instant windowStartedAt) {
            this.windowStartedAt = windowStartedAt;
        }

        private boolean isExpired(Instant now) {
            return Duration.between(windowStartedAt, now).compareTo(ATTEMPT_WINDOW) >= 0;
        }
    }

}
