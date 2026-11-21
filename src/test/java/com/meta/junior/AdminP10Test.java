package com.meta.junior;

import com.meta.junior.common.ActivityType;
import com.meta.junior.common.FriendRequestStatus;
import com.meta.junior.common.PostPrivacy;
import com.meta.junior.common.ReportStatus;
import com.meta.junior.common.ReportTargetType;
import com.meta.junior.common.SystemRole;
import com.meta.junior.entity.Friendship;
import com.meta.junior.entity.Post;
import com.meta.junior.entity.Report;
import com.meta.junior.entity.User;
import com.meta.junior.repository.FriendshipRepo;
import com.meta.junior.repository.PostRepo;
import com.meta.junior.repository.ReportRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.ActivityLogService;
import com.meta.junior.service.admin.AdminExportService;
import com.meta.junior.service.chatbot.BotRateLimiter;
import com.meta.junior.service.auth.JwtService;
import io.quarkus.narayana.jta.QuarkusTransaction;
import io.quarkus.test.junit.QuarkusTest;
import io.restassured.http.ContentType;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;
import java.util.Map;
import java.util.UUID;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.greaterThanOrEqualTo;
import static org.hamcrest.Matchers.is;
import static org.hamcrest.Matchers.notNullValue;
import static org.hamcrest.Matchers.nullValue;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Kiểm thử hồi quy P10 (admin) trên H2:
 * - chi tiết người dùng trả đủ số liệu + hoạt động gần nhất
 * - giới hạn tần suất hỏi Charles theo user (RAM)
 * - CSV có BOM, escape dấu phẩy/nháy kép và chặn CSV injection
 * - health không lộ bí mật; lọc nâng cao từ chối tham số sai
 */
@QuarkusTest
class AdminP10Test {

    @Inject
    UserRepo userRepo;

    @Inject
    PostRepo postRepo;

    @Inject
    ReportRepo reportRepo;

    @Inject
    FriendshipRepo friendshipRepo;

    @Inject
    ActivityLogService activityLogService;

    @Inject
    AdminExportService adminExportService;

    @Inject
    BotRateLimiter botRateLimiter;

    @Inject
    JwtService jwtService;

    private User createUser(String prefix, SystemRole role) {
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        User user = new User();
        user.setUsername(prefix + "_" + suffix);
        user.setEmail(prefix + "_" + suffix + "@test.local");
        user.setPassword("secret123");
        user.setRole(role);
        user.set_active(true);
        // Tài khoản tạo qua đăng ký luôn có created_at; test tạo trực tiếp nên gán tay.
        user.setCreated_at(java.time.LocalDateTime.now());
        QuarkusTransaction.requiringNew().run(() -> userRepo.persist(user));
        return user;
    }

    private String token(User user) {
        return jwtService.generateJwt(user.getId(), user.getRole().name());
    }

    @Test
    void userDetailReturnsStatsAndRecentActivities() {
        User admin = createUser("p10admin", SystemRole.ADMIN);
        User target = createUser("p10target", SystemRole.USER);
        User friend = createUser("p10friend", SystemRole.USER);

        QuarkusTransaction.requiringNew().run(() -> {
            Post post = Post.builder()
                    .author(target)
                    .content("Bài viết kiểm thử P10")
                    .privacy(PostPrivacy.PUBLIC)
                    .like_count(0)
                    .comment_count(0)
                    .is_edited(false)
                    .isDeleted(false)
                    .build();
            postRepo.persist(post);

            friendshipRepo.persist(Friendship.builder()
                    .sender(target)
                    .receiver(friend)
                    .status(FriendRequestStatus.ACCEPTED)
                    .build());

            Report report = new Report();
            report.setReporter_id(friend.getId());
            report.setTarget_type(ReportTargetType.USER);
            report.setTarget_id(target.getId());
            report.setReason("Tài khoản giả mạo");
            report.setStatus(ReportStatus.PENDING);
            reportRepo.persist(report);

            activityLogService.log(target.getId(), ActivityType.POST, post.getId(),
                    "Đăng bài kiểm thử");
        });

        given().auth().oauth2(token(admin))
                .when().get("/api/admin/users/" + target.getId() + "/detail")
                .then().statusCode(200)
                .body("success", is(true))
                .body("data.profile.username", is(target.getUsername()))
                .body("data.stats.posts", is(1))
                .body("data.stats.comments", is(0))
                .body("data.stats.messages", is(0))
                .body("data.stats.friends", greaterThanOrEqualTo(1))
                .body("data.stats.reports_received", greaterThanOrEqualTo(1))
                .body("data.stats.reports_sent", is(0))
                .body("data.stats.created_at", notNullValue())
                .body("data.recent_activities.size()", is(1))
                .body("data.recent_activities[0].action_type", is("POST"));
    }

    @Test
    void botRateLimiterBlocksAfterLimit() {
        botRateLimiter.clear();
        UUID userId = UUID.randomUUID();

        assertTrue(botRateLimiter.tryAcquire(userId, 3));
        assertTrue(botRateLimiter.tryAcquire(userId, 3));
        assertTrue(botRateLimiter.tryAcquire(userId, 3));
        assertFalse(botRateLimiter.tryAcquire(userId, 3),
                "Lượt thứ 4 trong cùng giờ phải bị chặn");
        // Người dùng khác không bị ảnh hưởng.
        assertTrue(botRateLimiter.tryAcquire(UUID.randomUUID(), 3));
        // 0 = không giới hạn.
        assertTrue(botRateLimiter.tryAcquire(userId, 0));
        botRateLimiter.clear();
        assertTrue(botRateLimiter.tryAcquire(userId, 1));
        botRateLimiter.clear();
    }

    @Test
    void chatAndSummaryUseDynamicSystemPrompt() {
        String chat = com.meta.junior.service.chatbot.ChatbotService
                .buildChatPrompt("Prompt quản trị riêng", "Xin chào Charles");
        assertTrue(chat.contains("Prompt quản trị riêng"));
        assertTrue(chat.contains("Xin chào Charles"));

        String summary = com.meta.junior.service.chatbot.ChatbotService
                .buildSummaryPrompt("Prompt quản trị riêng", "A: chào\nB: hi");
        assertTrue(summary.contains("Prompt quản trị riêng"));
        assertTrue(summary.contains(
                com.meta.junior.common.BotConfigDefaults.SUMMARY_INSTRUCTION));
    }

    @Test
    void botConfigCanBeReadAndSaved() {
        User admin = createUser("p10botadmin", SystemRole.ADMIN);
        String adminToken = token(admin);

        given().auth().oauth2(adminToken)
                .when().get("/api/admin/bot/config")
                .then().statusCode(200)
                .body("data.system_prompt", notNullValue())
                .body("data.default_system_prompt", notNullValue())
                .body("data.default_max_replies_per_user_per_hour", is(20))
                .body("data.max_replies_per_user_per_hour", greaterThanOrEqualTo(0));

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of(
                        "system_prompt", "Bạn là Charles phiên bản kiểm thử P10.",
                        "model", "openai/gpt-oss-120b",
                        "max_replies_per_user_per_hour", 5))
                .when().put("/api/admin/bot/config")
                .then().statusCode(200)
                .body("data.system_prompt", is("Bạn là Charles phiên bản kiểm thử P10."))
                .body("data.max_replies_per_user_per_hour", is(5));

        given().auth().oauth2(adminToken)
                .when().get("/api/admin/bot/config")
                .then().statusCode(200)
                .body("data.system_prompt", is("Bạn là Charles phiên bản kiểm thử P10."));

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("max_replies_per_user_per_hour", -1))
                .when().put("/api/admin/bot/config")
                .then().statusCode(400)
                .body("message", notNullValue());
    }

    @Test
    void csvEscapeAndInjectionProtection() {
        org.junit.jupiter.api.Assertions.assertEquals("\"a,b\"",
                AdminExportService.escapeCell("a,b"));
        org.junit.jupiter.api.Assertions.assertEquals("\"he said \"\"hi\"\"\"",
                AdminExportService.escapeCell("he said \"hi\""));
        org.junit.jupiter.api.Assertions.assertEquals("\"dòng 1\ndòng 2\"",
                AdminExportService.escapeCell("dòng 1\ndòng 2"));
        org.junit.jupiter.api.Assertions.assertEquals("'=1+1",
                AdminExportService.escapeCell("=1+1"));
        org.junit.jupiter.api.Assertions.assertEquals("'+84",
                AdminExportService.escapeCell("+84"));
        org.junit.jupiter.api.Assertions.assertEquals("'-2",
                AdminExportService.escapeCell("-2"));
        org.junit.jupiter.api.Assertions.assertEquals("'@SUM(A1)",
                AdminExportService.escapeCell("@SUM(A1)"));
        org.junit.jupiter.api.Assertions.assertEquals("' =1",
                AdminExportService.escapeCell(" =1"));
        org.junit.jupiter.api.Assertions.assertEquals("",
                AdminExportService.escapeCell(null));

        String suffix = UUID.randomUUID().toString().substring(0, 8);
        User sneaky = new User();
        sneaky.setUsername("=HYPERLINK(\"x\")_" + suffix);
        sneaky.setEmail("sneaky_" + suffix + "@test.local");
        sneaky.setPassword("secret123");
        sneaky.set_active(true);
        QuarkusTransaction.requiringNew().run(() -> userRepo.persist(sneaky));

        byte[] csv = adminExportService.usersCsv();
        assertTrue(csv.length > 3);
        // BOM UTF-8 để Excel nhận đúng tiếng Việt.
        assertTrue((csv[0] & 0xFF) == 0xEF && (csv[1] & 0xFF) == 0xBB
                && (csv[2] & 0xFF) == 0xBF);
        String text = new String(csv, StandardCharsets.UTF_8);
        assertTrue(text.contains("Tên đăng nhập"));
        assertTrue(text.contains("'=HYPERLINK"));
        assertTrue(text.contains("\"\"x\"\""));
        assertFalse(text.contains("\r=HYPERLINK"),
                "Không được để ô bắt đầu bằng dấu = trong CSV");

        // Endpoint thật cũng phải trả BOM + nội dung CSV (không bị @Produces JSON chặn).
        User admin = createUser("p10csvadmin", SystemRole.ADMIN);
        byte[] fromApi = given().auth().oauth2(token(admin))
                .when().get("/api/admin/export/users.csv")
                .then().statusCode(200)
                .extract().asByteArray();
        assertTrue((fromApi[0] & 0xFF) == 0xEF && (fromApi[1] & 0xFF) == 0xBB
                && (fromApi[2] & 0xFF) == 0xBF);

        byte[] statsCsv = given().auth().oauth2(token(admin))
                .when().get("/api/admin/export/stats.csv")
                .then().statusCode(200)
                .extract().asByteArray();
        assertTrue((statsCsv[0] & 0xFF) == 0xEF && (statsCsv[1] & 0xFF) == 0xBB
                && (statsCsv[2] & 0xFF) == 0xBF);
    }

    @Test
    void systemHealthDoesNotLeakSecrets() {
        User admin = createUser("p10healthadmin", SystemRole.ADMIN);

        String body = given().auth().oauth2(token(admin))
                .when().get("/api/admin/system/health")
                .then().statusCode(200)
                .body("data.api_level", is(2))
                .body("data.db.up", is(true))
                .body("data.db.latency_ms", greaterThanOrEqualTo(0))
                .body("data.websocket_connections", greaterThanOrEqualTo(0))
                .body("data.messages_last_hour", greaterThanOrEqualTo(0))
                .body("data.jvm_used_mb", greaterThanOrEqualTo(0))
                .body("data.jvm_max_mb", greaterThanOrEqualTo(1))
                .body("data.uptime_seconds", greaterThanOrEqualTo(0))
                .body("data.bot.status", notNullValue())
                .body("data.bot.api_key_configured", is(true))
                .body("data.bot.api_key", nullValue())
                .extract().asString();

        assertFalse(body.contains("test-key"), "Không được trả API key");
        assertFalse(body.contains("GROQ"), "Không được trả tên biến môi trường");

        given().auth().oauth2(token(admin))
                .when().get("/api/admin/bot/health")
                .then().statusCode(200)
                .body("data.status", notNullValue())
                .body("data.api_key", nullValue());
    }

    @Test
    void advancedFiltersValidateParameters() {
        User admin = createUser("p10filteradmin", SystemRole.ADMIN);
        String adminToken = token(admin);

        given().auth().oauth2(adminToken)
                .queryParam("from", "khong-hop-le")
                .when().get("/api/admin/posts")
                .then().statusCode(400).body("message", notNullValue());

        given().auth().oauth2(adminToken)
                .queryParam("from", "2026-11-21").queryParam("to", "2026-11-01")
                .when().get("/api/admin/posts")
                .then().statusCode(400).body("message", notNullValue());

        given().auth().oauth2(adminToken)
                .queryParam("target_type", "KHONG_TON_TAI")
                .when().get("/api/admin/reports")
                .then().statusCode(400).body("message", notNullValue());

        given().auth().oauth2(adminToken)
                .queryParam("sort", "khong-ton-tai")
                .when().get("/api/admin/users")
                .then().statusCode(400).body("message", notNullValue());

        given().auth().oauth2(adminToken)
                .queryParam("from", "2026-01-01").queryParam("to", "2026-12-31")
                .queryParam("author", "p10").queryParam("size", "5")
                .when().get("/api/admin/posts")
                .then().statusCode(200).body("data.size", is(5));

        given().auth().oauth2(adminToken)
                .queryParam("sort", "name")
                .when().get("/api/admin/users")
                .then().statusCode(200);

        given().auth().oauth2(adminToken)
                .queryParam("sort", "active")
                .when().get("/api/admin/users")
                .then().statusCode(200);

        given().auth().oauth2(adminToken)
                .queryParam("target_type", "USER")
                .when().get("/api/admin/reports")
                .then().statusCode(200);
    }

    @Test
    void announcementHistoryIsPersisted() {
        User admin = createUser("p10annadmin", SystemRole.ADMIN);
        String adminToken = token(admin);
        String message = "Thông báo P10 " + UUID.randomUUID();

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("message", message))
                .when().post("/api/admin/announcements")
                .then().statusCode(201)
                .body("data.created", greaterThanOrEqualTo(1));

        given().auth().oauth2(adminToken)
                .queryParam("size", "20")
                .when().get("/api/admin/announcements")
                .then().statusCode(200)
                .body("data.items.message", org.hamcrest.Matchers.hasItem(message))
                .body("data.items[0].recipients", greaterThanOrEqualTo(1));
    }
}
