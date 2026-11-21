package com.meta.junior;

import com.meta.junior.common.SystemRole;
import com.meta.junior.entity.User;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.admin.SystemConfigService;
import com.meta.junior.service.auth.JwtService;
import io.quarkus.narayana.jta.QuarkusTransaction;
import io.quarkus.test.junit.QuarkusTest;
import io.restassured.http.ContentType;
import io.restassured.response.ValidatableResponse;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.greaterThanOrEqualTo;
import static org.hamcrest.Matchers.is;
import static org.hamcrest.Matchers.notNullValue;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Kiểm thử hồi quy P5 (admin) trên H2:
 * - /stats trả chuỗi đủ N ngày kể cả ngày không có dữ liệu
 * - ban/unban chặn đăng nhập và token cũ, mở khóa đăng nhập lại được
 * - admin không tự khóa/không đổi role chính mình, không khóa ADMIN khác
 * - mọi thao tác ghi đều có nhật ký trong /audit
 * - bộ đếm bot lấy từ SystemConfig thay cho hằng số giả
 */
@QuarkusTest
class AdminP5Test {

    @Inject
    UserRepo userRepo;

    @Inject
    JwtService jwtService;

    @Inject
    SystemConfigService systemConfigService;

    private User createUser(String prefix, SystemRole role) {
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        User user = new User();
        user.setUsername(prefix + "_" + suffix);
        user.setEmail(prefix + "_" + suffix + "@test.local");
        user.setPassword("secret123");
        user.setRole(role);
        user.set_active(true);
        // Commit ngay để request REST (transaction riêng) nhìn thấy dữ liệu.
        QuarkusTransaction.requiringNew().run(() -> userRepo.persist(user));
        return user;
    }

    private User reload(User user) {
        return QuarkusTransaction.requiringNew().call(() -> userRepo.findById(user.getId()));
    }

    private String token(User user) {
        return jwtService.generateJwt(user.getId(), user.getRole().name());
    }

    private ValidatableResponse login(String username, String password) {
        return given().contentType(ContentType.JSON)
                .body(Map.of("username", username, "password", password))
                .when().post("/api/auth/login")
                .then();
    }

    @Test
    void statsSeriesCoversRequestedDays() {
        User admin = createUser("statsadmin", SystemRole.ADMIN);
        String adminToken = token(admin);
        String today = LocalDate.now().format(DateTimeFormatter.ofPattern("dd/MM"));

        given().auth().oauth2(adminToken)
                .when().get("/api/admin/stats?days=7")
                .then().statusCode(200)
                .body("success", is(true))
                .body("data.series.newUsers.size()", is(7))
                .body("data.series.posts.size()", is(7))
                .body("data.series.messages.size()", is(7))
                .body("data.series.messages[6].date", is(today))
                .body("data.series.messages[0].count", notNullValue())
                .body("data.summary.totalUsers", greaterThanOrEqualTo(1))
                .body("data.summary.totalMessages", notNullValue())
                .body("data.bot.repliesTotal", notNullValue());

        given().auth().oauth2(adminToken)
                .when().get("/api/admin/stats?days=30")
                .then().statusCode(200)
                .body("data.series.newUsers.size()", is(30))
                .body("data.series.posts.size()", is(30))
                .body("data.series.messages.size()", is(30));
    }

    @Test
    void banBlocksLoginAndOldTokenUntilUnban() {
        User admin = createUser("banadmin", SystemRole.ADMIN);
        User victim = createUser("victim", SystemRole.USER);
        String adminToken = token(admin);
        String victimToken = token(victim);

        login(victim.getUsername(), "secret123").statusCode(200);

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("banned", true))
                .when().put("/api/admin/users/" + victim.getId() + "/ban")
                .then().statusCode(200)
                .body("success", is(true))
                .body("data.is_banned", is(true));

        User banned = reload(victim);
        assertTrue(Boolean.TRUE.equals(banned.getIs_banned()));
        assertFalse(banned.is_online());

        // Đăng nhập bị chặn với đúng thông báo.
        login(victim.getUsername(), "secret123")
                .statusCode(403)
                .body("message", is("Tài khoản đã bị khóa"));

        // Token phát hành trước khi khóa cũng không dùng được.
        given().auth().oauth2(victimToken)
                .when().get("/api/users")
                .then().statusCode(403)
                .body("message", is("Tài khoản đã bị khóa"));

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("banned", false))
                .when().put("/api/admin/users/" + victim.getId() + "/ban")
                .then().statusCode(200)
                .body("data.is_banned", is(false));

        assertFalse(Boolean.TRUE.equals(reload(victim).getIs_banned()));
        login(victim.getUsername(), "secret123").statusCode(200);
        given().auth().oauth2(victimToken)
                .when().get("/api/users")
                .then().statusCode(200);
    }

    @Test
    void adminCannotBanOrChangeRoleOfSelf() {
        User admin = createUser("selfadmin", SystemRole.ADMIN);
        User otherAdmin = createUser("otheradmin", SystemRole.ADMIN);
        String adminToken = token(admin);

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("banned", true))
                .when().put("/api/admin/users/" + admin.getId() + "/ban")
                .then().statusCode(400)
                .body("message", notNullValue());

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("role", "USER"))
                .when().put("/api/admin/users/" + admin.getId() + "/role")
                .then().statusCode(400)
                .body("message", notNullValue());

        // Không được khóa ADMIN khác.
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("banned", true))
                .when().put("/api/admin/users/" + otherAdmin.getId() + "/ban")
                .then().statusCode(400)
                .body("message", notNullValue());
    }

    @Test
    void auditLogRecordsAdminWrites() {
        User admin = createUser("auditadmin", SystemRole.ADMIN);
        User victim = createUser("auditvictim", SystemRole.USER);
        String adminToken = token(admin);

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("banned", true))
                .when().put("/api/admin/users/" + victim.getId() + "/ban")
                .then().statusCode(200);

        String entry = "find { it.action == 'BAN_USER' && it.target_id == '" + victim.getId() + "' }";
        given().auth().oauth2(adminToken)
                .when().get("/api/admin/audit?page=0&size=50")
                .then().statusCode(200)
                .body("data.items.size()", greaterThanOrEqualTo(1))
                .body("data.items." + entry + ".admin_username", is(admin.getUsername()))
                .body("data.items." + entry + ".target_type", is("USER"));
    }

    @Test
    void adminUserListFiltersByKeywordAndStatus() {
        User admin = createUser("listadmin", SystemRole.ADMIN);
        User victim = createUser("listtarget", SystemRole.USER);
        String adminToken = token(admin);

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("banned", true))
                .when().put("/api/admin/users/" + victim.getId() + "/ban")
                .then().statusCode(200);

        given().auth().oauth2(adminToken)
                .when().get("/api/admin/users?keyword=" + victim.getUsername() + "&status=banned&page=0&size=10")
                .then().statusCode(200)
                .body("data.total_elements", is(1))
                .body("data.items[0].id", is(victim.getId().toString()))
                .body("data.items[0].is_banned", is(true))
                .body("data.items[0].role", is("USER"));
    }

    @Test
    void adminRoomListShowsCountsAndDeleteCleansUp() {
        User admin = createUser("roomadmin", SystemRole.ADMIN);
        User member = createUser("roommember", SystemRole.USER);
        String adminToken = token(admin);
        String title = "Phòng kiểm thử " + UUID.randomUUID().toString().substring(0, 6);

        String conversationId = given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("title", title, "memberIds", List.of(member.getId().toString())))
                .when().post("/api/conversations")
                .then().statusCode(200)
                .extract().path("id");

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("conversation_id", conversationId, "content", "xin chào"))
                .when().post("/api/messages")
                .then().statusCode(201);

        given().auth().oauth2(adminToken).queryParam("keyword", title)
                .when().get("/api/admin/rooms")
                .then().statusCode(200)
                .body("data.total_elements", is(1))
                .body("data.items[0].id", is(conversationId))
                .body("data.items[0].member_count", is(2))
                // Tin hệ thống "đã tạo nhóm" + tin nhắn người dùng gửi.
                .body("data.items[0].message_count", is(2))
                .body("data.items[0].last_message_at", notNullValue());

        given().auth().oauth2(adminToken)
                .when().delete("/api/admin/rooms/" + conversationId)
                .then().statusCode(200)
                .body("success", is(true));

        given().auth().oauth2(adminToken).queryParam("keyword", title)
                .when().get("/api/admin/rooms")
                .then().statusCode(200)
                .body("data.total_elements", is(0));
    }

    @Test
    void botCountersAndToggleUseSystemConfig() {
        User admin = createUser("botadmin", SystemRole.ADMIN);
        String adminToken = token(admin);

        long beforeReplies = QuarkusTransaction.requiringNew()
                .call(() -> systemConfigService.getLong(SystemConfigService.KEY_BOT_REPLIES));
        long beforeTokens = QuarkusTransaction.requiringNew()
                .call(() -> systemConfigService.getLong(SystemConfigService.KEY_BOT_ESTIMATED_TOKENS));

        // BotReplyService gọi đúng method này sau mỗi câu trả lời thật.
        QuarkusTransaction.requiringNew().run(() -> systemConfigService.recordBotReply(100L));

        given().auth().oauth2(adminToken)
                .when().get("/api/admin/stats?days=7")
                .then().statusCode(200)
                .body("data.bot.repliesTotal", greaterThanOrEqualTo((int) beforeReplies + 1))
                .body("data.bot.estimatedTokens", greaterThanOrEqualTo((int) beforeTokens + 100));

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("enabled", false))
                .when().post("/api/admin/bot/toggle")
                .then().statusCode(200)
                .body("data.enabled", is(false));

        given().auth().oauth2(adminToken)
                .when().get("/api/admin/dashboard")
                .then().statusCode(200)
                .body("isBotEnabled", is(false));

        // Trả lại trạng thái bật để không ảnh hưởng test khác.
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("enabled", true))
                .when().post("/api/admin/bot/toggle")
                .then().statusCode(200)
                .body("data.enabled", is(true));
    }
}
