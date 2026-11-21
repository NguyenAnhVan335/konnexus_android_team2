package com.meta.junior;

import com.meta.junior.common.SystemRole;
import com.meta.junior.entity.User;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.auth.JwtService;
import io.quarkus.elytron.security.common.BcryptUtil;
import io.quarkus.narayana.jta.QuarkusTransaction;
import io.quarkus.test.junit.QuarkusTest;
import io.restassured.http.ContentType;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.emptyOrNullString;
import static org.hamcrest.Matchers.is;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.notNullValue;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Kiểm thử hồi quy P4 cho xác thực/bảo mật trên H2:
 * - đăng ký -> chưa xác thực email thì không đăng nhập được -> verify xong đăng nhập được
 * - đăng nhập tự nâng cấp mật khẩu plaintext cũ sang bcrypt
 * - user thường không được gọi POST /api/users (chỉ ADMIN)
 * - ẩn danh 2 tài khoản liên tiếp không vi phạm unique; admin không tự xoá mình
 * - giới hạn 5 lần nhập sai mật khẩu/15 phút (429)
 * - cập nhật hồ sơ lưu note/birthday/address/gender, sai quyền trả 403 JSON
 */
@QuarkusTest
class AuthSecurityTest {

    @Inject
    UserRepo userRepo;

    @Inject
    JwtService jwtService;

    private String unique(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    /** Tạo user trực tiếp trong DB (commit ngay để request REST khác nhìn thấy). */
    private User createUser(String prefix, String rawPassword, SystemRole role, boolean active) {
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        User user = new User();
        user.setUsername(prefix + "_" + suffix);
        user.setEmail(prefix + "_" + suffix + "@test.local");
        user.setPassword(rawPassword);
        user.setRole(role);
        user.set_active(active);
        QuarkusTransaction.requiringNew().run(() -> userRepo.persist(user));
        return user;
    }

    private User reload(User user) {
        return QuarkusTransaction.requiringNew().call(() -> userRepo.findById(user.getId()));
    }

    private String token(User user) {
        return jwtService.generateJwt(user.getId(), user.getRole().name());
    }

    private io.restassured.response.ValidatableResponse login(String username, String password) {
        return given().contentType(ContentType.JSON)
                .body(Map.of("username", username, "password", password))
                .when().post("/api/auth/login")
                .then();
    }

    @Test
    void registerBlocksLoginUntilEmailVerified() {
        String username = unique("verify");
        String email = username + "@test.local";
        String password = "matkhau123";

        given().contentType(ContentType.JSON)
                .body(Map.of("username", username, "email", email, "password", password))
                .when().post("/api/auth/register")
                .then().statusCode(200)
                .body("message", notNullValue());

        // Chưa xác thực email -> 403 JSON.
        login(username, password)
                .statusCode(403)
                .body("message", notNullValue());

        User created = QuarkusTransaction.requiringNew()
                .call(() -> userRepo.find("username", username).firstResult());
        assertNotNull(created);
        assertFalse(created.is_active());
        assertTrue(created.getPassword().startsWith("$2"), "Mật khẩu đăng ký phải được băm bằng bcrypt");
        String verificationToken = created.getVerification_token();
        assertNotNull(verificationToken);

        given().queryParam("token", verificationToken)
                .when().get("/api/auth/verify")
                .then().statusCode(200);

        login(username, password)
                .statusCode(200)
                .body("token", not(emptyOrNullString()));
    }

    @Test
    void loginUpgradesPlaintextPasswordToBcrypt() {
        User legacy = createUser("legacy", "plain123", SystemRole.USER, true);

        login(legacy.getUsername(), "plain123")
                .statusCode(200)
                .body("token", not(emptyOrNullString()));

        User upgraded = reload(legacy);
        assertNotNull(upgraded);
        assertTrue(upgraded.getPassword().startsWith("$2"), "Mật khẩu plaintext phải được băm lại");
        assertTrue(BcryptUtil.matches("plain123", upgraded.getPassword()));

        // Hash mới vẫn đăng nhập được.
        login(legacy.getUsername(), "plain123").statusCode(200);
    }

    @Test
    void normalUserCannotCreateUser() {
        User normal = createUser("normal", "secret123", SystemRole.USER, true);
        String username = unique("evil");

        given().auth().oauth2(token(normal)).contentType(ContentType.JSON)
                .body(Map.of(
                        "username", username,
                        "email", username + "@test.local",
                        "password", "secret123",
                        "role", "ADMIN"))
                .when().post("/api/users")
                .then().statusCode(403);

        // Không có tài khoản nào được tạo (đặc biệt là ADMIN).
        User created = QuarkusTransaction.requiringNew()
                .call(() -> userRepo.find("username", username).firstResult());
        assertNull(created);
    }

    @Test
    void anonymizeTwiceDoesNotViolateUniqueUsername() {
        User admin = createUser("admin", "secret123", SystemRole.ADMIN, true);
        User victim1 = createUser("victim1", "secret123", SystemRole.USER, true);
        User victim2 = createUser("victim2", "secret123", SystemRole.USER, true);
        User otherAdmin = createUser("admin2", "secret123", SystemRole.ADMIN, true);
        String adminToken = token(admin);

        given().auth().oauth2(adminToken)
                .when().delete("/api/admin/users/" + victim1.getId())
                .then().statusCode(200)
                .body("message", notNullValue());
        // Lần xoá thứ hai từng lỗi 500 do username cố định trùng unique.
        given().auth().oauth2(adminToken)
                .when().delete("/api/admin/users/" + victim2.getId())
                .then().statusCode(200)
                .body("message", notNullValue());

        User deleted1 = reload(victim1);
        User deleted2 = reload(victim2);
        assertNotNull(deleted1);
        assertNotNull(deleted2);
        assertTrue(deleted1.getUsername().startsWith("deleted_"));
        assertTrue(deleted2.getUsername().startsWith("deleted_"));
        assertNotEquals(deleted1.getUsername(), deleted2.getUsername());
        assertFalse(deleted1.is_active());
        assertFalse(deleted1.is_online());

        // Endpoint cũ `DELETE /api/users/{id}` phải dùng chung luồng ẩn danh
        // (không xoá cứng) và áp dụng cùng quy tắc chặn tự xoá.
        User victim3 = createUser("victim3", "secret123", SystemRole.USER, true);
        given().auth().oauth2(adminToken)
                .when().delete("/api/users/" + victim3.getId())
                .then().statusCode(200)
                .body("message", notNullValue());
        User deleted3 = reload(victim3);
        assertNotNull(deleted3);
        assertTrue(deleted3.getUsername().startsWith("deleted_"));
        assertFalse(deleted3.is_active());
        assertFalse(deleted3.is_online());

        // Admin tự xoá mình qua endpoint người dùng -> 400 JSON.
        given().auth().oauth2(adminToken)
                .when().delete("/api/users/" + admin.getId())
                .then().statusCode(400)
                .body("message", notNullValue());

        // Admin tự xoá mình -> 400 JSON.
        given().auth().oauth2(adminToken)
                .when().delete("/api/admin/users/" + admin.getId())
                .then().statusCode(400)
                .body("message", notNullValue());
        // Xoá tài khoản ADMIN khác -> 400 JSON.
        given().auth().oauth2(adminToken)
                .when().delete("/api/admin/users/" + otherAdmin.getId())
                .then().statusCode(400)
                .body("message", notNullValue());
    }

    @Test
    void loginRateLimitedAfterFiveWrongPasswords() {
        User user = createUser("brute", "secret123", SystemRole.USER, true);

        for (int attempt = 1; attempt <= 4; attempt++) {
            login(user.getUsername(), "sai-mat-khau").statusCode(404);
        }
        // Lần sai thứ 5 bị chặn bằng 429 JSON.
        login(user.getUsername(), "sai-mat-khau")
                .statusCode(429)
                .body("message", notNullValue());
        // Trong 15 phút, kể cả mật khẩu đúng vẫn bị chặn.
        login(user.getUsername(), "secret123").statusCode(429);
    }

    @Test
    void profileUpdatePersistsExtendedFieldsAndRejectsOtherUsers() {
        User owner = createUser("owner", "secret123", SystemRole.USER, true);
        User other = createUser("other", "secret123", SystemRole.USER, true);
        String ownerToken = token(owner);

        Map<String, Object> profile = Map.of(
                "username", owner.getUsername(),
                "email", owner.getEmail(),
                "avatar_url", "https://example.com/avatar.png",
                "note", "Xin chào",
                "birthday", "1998-04-12",
                "address", "Quận 1, TP.HCM",
                "gender", "female");

        given().auth().oauth2(ownerToken).contentType(ContentType.JSON)
                .body(profile)
                .when().put("/api/users/" + owner.getId())
                .then().statusCode(200)
                .body("message", is("Updating successfully"));

        User updated = reload(owner);
        assertNotNull(updated);
        assertEquals("Xin chào", updated.getNote());
        assertEquals(LocalDate.of(1998, 4, 12), updated.getBirthday());
        assertEquals("Quận 1, TP.HCM", updated.getAddress());
        assertEquals("female", updated.getGender());

        // Sửa hồ sơ người khác -> 403 JSON (trước đây là 500 "unauthenticate").
        given().auth().oauth2(ownerToken).contentType(ContentType.JSON)
                .body(profile)
                .when().put("/api/users/" + other.getId())
                .then().statusCode(403)
                .body("message", notNullValue());

        // Email không hợp lệ -> 400 JSON.
        given().auth().oauth2(ownerToken).contentType(ContentType.JSON)
                .body(Map.of("username", owner.getUsername(), "email", "khong-phai-email"))
                .when().put("/api/users/" + owner.getId())
                .then().statusCode(400)
                .body("message", notNullValue());
    }
}

