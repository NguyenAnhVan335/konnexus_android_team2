package com.meta.junior;

import com.meta.junior.common.SystemRole;
import com.meta.junior.entity.User;
import com.meta.junior.repository.UserRepo;
import io.quarkus.elytron.security.common.BcryptUtil;
import io.quarkus.narayana.jta.QuarkusTransaction;
import io.quarkus.test.junit.QuarkusTest;
import io.restassured.http.ContentType;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.time.LocalDateTime;
import java.util.Map;
import java.util.UUID;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.notNullValue;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Kiểm thử luồng quên/đặt lại mật khẩu trên H2:
 * - email không tồn tại vẫn trả 200 với CÙNG thông báo (không lộ tài khoản)
 * - token hết hạn / mật khẩu ngắn bị từ chối
 * - đặt lại thành công thì token bị xoá, mật khẩu mới dùng đăng nhập được
 */
@QuarkusTest
class PasswordResetTest {

    @Inject
    UserRepo userRepo;

    private User createUser(String prefix, String rawPassword) {
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        User user = new User();
        user.setUsername(prefix + "_" + suffix);
        user.setEmail(prefix + "_" + suffix + "@test.local");
        user.setPassword(BcryptUtil.bcryptHash(rawPassword));
        user.setRole(SystemRole.USER);
        user.set_active(true);
        QuarkusTransaction.requiringNew().run(() -> userRepo.persist(user));
        return user;
    }

    private User reload(User user) {
        return QuarkusTransaction.requiringNew().call(() -> userRepo.findById(user.getId()));
    }

    private String forgotPassword(String email) {
        return given().contentType(ContentType.JSON)
                .body(Map.of("email", email))
                .when().post("/api/auth/forgot-password")
                .then().statusCode(200)
                .body("message", notNullValue())
                .extract().path("message");
    }

    @Test
    void forgotPasswordReturnsSameMessageForKnownAndUnknownEmail() {
        User user = createUser("reset", "oldpass1");

        // Email hợp lệ (khác hoa/thường) -> tạo token có hạn.
        String knownMessage = forgotPassword(user.getEmail().toUpperCase());
        User updated = reload(user);
        assertNotNull(updated.getReset_token());
        assertNotNull(updated.getReset_token_expiry());
        assertTrue(updated.getReset_token_expiry().isAfter(LocalDateTime.now()));

        // Email không tồn tại -> vẫn cùng thông báo.
        String unknownMessage =
                forgotPassword("khong_ton_tai_" + UUID.randomUUID() + "@test.local");
        assertEquals(knownMessage, unknownMessage);
    }

    @Test
    void resetPasswordRejectsShortPasswordAndExpiredToken() {
        User user = createUser("expired", "oldpass1");
        forgotPassword(user.getEmail());
        String token = reload(user).getReset_token();
        assertNotNull(token);

        // Mật khẩu mới < 6 ký tự -> 400 JSON.
        given().contentType(ContentType.JSON)
                .body(Map.of("token", token, "new_password", "123"))
                .when().post("/api/auth/reset-password")
                .then().statusCode(400)
                .body("message", notNullValue());

        // Token hết hạn -> 400 JSON.
        QuarkusTransaction.requiringNew().run(() -> {
            User managed = userRepo.findById(user.getId());
            managed.setReset_token_expiry(LocalDateTime.now().minusMinutes(1));
        });
        given().contentType(ContentType.JSON)
                .body(Map.of("token", token, "new_password", "newpass123"))
                .when().post("/api/auth/reset-password")
                .then().statusCode(400)
                .body("message", notNullValue());
    }

    @Test
    void resetPasswordUpdatesHashAndConsumesToken() {
        User user = createUser("resetok", "oldpass1");
        forgotPassword(user.getEmail());
        String token = reload(user).getReset_token();
        assertNotNull(token);

        given().contentType(ContentType.JSON)
                .body(Map.of("token", token, "new_password", "newpass123"))
                .when().post("/api/auth/reset-password")
                .then().statusCode(200)
                .body("message", notNullValue());

        User updated = reload(user);
        assertNull(updated.getReset_token());
        assertNull(updated.getReset_token_expiry());
        assertTrue(updated.getPassword().startsWith("$2"));
        assertTrue(BcryptUtil.matches("newpass123", updated.getPassword()));

        // Token dùng một lần: gọi lại bị từ chối.
        given().contentType(ContentType.JSON)
                .body(Map.of("token", token, "new_password", "another123"))
                .when().post("/api/auth/reset-password")
                .then().statusCode(400)
                .body("message", notNullValue());

        // Mật khẩu mới đăng nhập được.
        given().contentType(ContentType.JSON)
                .body(Map.of("username", user.getUsername(), "password", "newpass123"))
                .when().post("/api/auth/login")
                .then().statusCode(200)
                .body("token", notNullValue());
    }
}
