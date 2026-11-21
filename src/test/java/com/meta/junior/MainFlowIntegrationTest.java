package com.meta.junior;

import com.meta.junior.common.SystemRole;
import com.meta.junior.entity.User;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.auth.JwtService;
import io.quarkus.narayana.jta.QuarkusTransaction;
import io.quarkus.test.junit.QuarkusTest;
import io.restassured.http.ContentType;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.emptyOrNullString;
import static org.hamcrest.Matchers.greaterThanOrEqualTo;
import static org.hamcrest.Matchers.is;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.notNullValue;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Kiểm thử tích hợp luồng chính của Konnexus trên H2:
 * đăng ký -&gt; xác thực email -&gt; đăng nhập -&gt; đăng bài -&gt; bình luận -&gt;
 * cảm xúc -&gt; kết bạn -&gt; chat 1-1 -&gt; đếm tin chưa đọc -&gt; báo cáo -&gt;
 * admin gỡ bài. Không cần DB thật hay biến môi trường nào.
 */
@QuarkusTest
class MainFlowIntegrationTest {

    @Inject
    UserRepo userRepo;

    @Inject
    JwtService jwtService;

    private String unique(String prefix) {
        return prefix + "_" + UUID.randomUUID().toString().substring(0, 8);
    }

    /** Đăng ký tài khoản qua REST; trả về bộ username/email/password vừa tạo. */
    private Map<String, String> register(String prefix) {
        String username = unique(prefix);
        String email = username + "@test.local";
        String password = "matkhau123";
        given().contentType(ContentType.JSON)
                .body(Map.of("username", username, "email", email, "password", password))
                .when().post("/api/auth/register")
                .then().statusCode(200).body("message", notNullValue());
        return Map.of("username", username, "email", email, "password", password);
    }

    private User findUser(String username) {
        return QuarkusTransaction.requiringNew()
                .call(() -> userRepo.find("username", username).firstResult());
    }

    /** Xác thực email bằng token sinh lúc đăng ký rồi đăng nhập lấy JWT. */
    private String verifyThenLogin(Map<String, String> account) {
        User created = findUser(account.get("username"));
        assertNotNull(created);
        String verificationToken = created.getVerification_token();
        assertNotNull(verificationToken, "Đăng ký phải sinh verification_token");

        given().queryParam("token", verificationToken)
                .when().get("/api/auth/verify")
                .then().statusCode(200);

        return given().contentType(ContentType.JSON)
                .body(Map.of("username", account.get("username"),
                        "password", account.get("password")))
                .when().post("/api/auth/login")
                .then().statusCode(200)
                .body("token", not(emptyOrNullString()))
                .extract().path("token");
    }

    /** Tạo tài khoản ADMIN trực tiếp trong DB (không có endpoint tự nâng quyền). */
    private User createAdmin() {
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        User admin = new User();
        admin.setUsername("adm_" + suffix);
        admin.setEmail("adm_" + suffix + "@test.local");
        admin.setPassword("secret123");
        admin.setRole(SystemRole.ADMIN);
        admin.set_active(true);
        QuarkusTransaction.requiringNew().run(() -> userRepo.persist(admin));
        return admin;
    }

    @Test
    void mainSocialFlowWorksEndToEnd() {
        Map<String, String> aliceAccount = register("flowa");
        Map<String, String> bobAccount = register("flowb");
        String aliceToken = verifyThenLogin(aliceAccount);
        String bobToken = verifyThenLogin(bobAccount);
        UUID aliceId = findUser(aliceAccount.get("username")).getId();
        UUID bobId = findUser(bobAccount.get("username")).getId();

        // 1. Alice đăng bài.
        String postId = given().auth().oauth2(aliceToken).contentType(ContentType.JSON)
                .body(Map.of("content", "Bài viết kiểm thử luồng chính #konnexus"))
                .when().post("/api/v1/posts")
                .then().statusCode(201)
                .body("data.id", notNullValue())
                .extract().path("data.id");

        // 2. Bob bình luận và thả cảm xúc.
        given().auth().oauth2(bobToken).contentType(ContentType.JSON)
                .body(Map.of("content", "Bình luận đầu tiên"))
                .when().post("/api/v1/posts/" + postId + "/comments")
                .then().statusCode(201)
                .body("data.id", notNullValue());
        given().auth().oauth2(bobToken).contentType(ContentType.JSON)
                .body(Map.of("type", "LIKE"))
                .when().post("/api/v1/posts/" + postId + "/reactions")
                .then().statusCode(200).body("data", is(true));

        // 3. Kết bạn: Bob gửi lời mời, Alice chấp nhận.
        String requestId = given().auth().oauth2(bobToken).contentType(ContentType.JSON)
                .body(Map.of("receiverId", aliceId.toString()))
                .when().post("/api/friends/requests")
                .then().statusCode(201)
                .extract().path("data.id");
        given().auth().oauth2(aliceToken)
                .when().put("/api/friends/requests/" + requestId + "/accept")
                .then().statusCode(200);
        given().auth().oauth2(aliceToken)
                .when().get("/api/friends")
                .then().statusCode(200).body("data.size()", greaterThanOrEqualTo(1));

        // 4. Chat 1-1 + đếm tin chưa đọc của Alice.
        String conversationId = given().auth().oauth2(aliceToken)
                .contentType(ContentType.JSON)
                .when().post("/api/conversations/direct/" + bobId)
                .then().statusCode(200)
                .extract().path("id");
        given().auth().oauth2(bobToken).contentType(ContentType.JSON)
                .body(Map.of("conversation_id", conversationId, "content", "Chào Alice"))
                .when().post("/api/messages")
                .then().statusCode(201).body("id", notNullValue());

        int unreadBefore = unreadCount(aliceToken, conversationId);
        assertTrue(unreadBefore >= 1, "Alice phải có ít nhất 1 tin chưa đọc");

        given().auth().oauth2(aliceToken)
                .contentType(ContentType.JSON)
                .when().post("/api/conversations/" + conversationId + "/read")
                .then().statusCode(200);
        assertTrue(unreadCount(aliceToken, conversationId) == 0,
                "Sau khi đọc, unread_count phải về 0");

        // 5. Bob báo cáo bài viết, admin xem danh sách và gỡ bài.
        String reportId = given().auth().oauth2(bobToken).contentType(ContentType.JSON)
                .body(Map.of("target_type", "POST", "target_id", postId,
                        "reason", "Nội dung không phù hợp"))
                .when().post("/api/v1/reports")
                .then().statusCode(201)
                .body("data.status", is("PENDING"))
                .extract().path("data.id");
        String adminToken = adminToken();
        given().auth().oauth2(adminToken)
                .queryParam("status", "PENDING")
                .when().get("/api/admin/reports")
                .then().statusCode(200)
                .body("data.items.find { it.id == '" + reportId + "' }", notNullValue());

        given().auth().oauth2(adminToken)
                .when().delete("/api/admin/posts/" + postId)
                .then().statusCode(200).body("message", notNullValue());

        // Bài bị gỡ không còn xem được qua API công khai (JAX-RS NotFound -> 404).
        given().auth().oauth2(aliceToken)
                .when().get("/api/v1/posts/" + postId)
                .then().statusCode(404);

        // Admin đóng báo cáo (không cần hành động thêm).
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("status", "RESOLVED", "action", "NONE"))
                .when().put("/api/admin/reports/" + reportId)
                .then().statusCode(200).body("data.status", is("RESOLVED"));
    }

    /** Số tin chưa đọc của hội thoại theo góc nhìn người dùng hiện tại. */
    private int unreadCount(String token, String conversationId) {
        List<Map<String, Object>> conversations = given().auth().oauth2(token)
                .when().get("/api/conversations")
                .then().statusCode(200)
                .extract().jsonPath().getList("$");
        for (Map<String, Object> conversation : conversations) {
            if (conversationId.equals(String.valueOf(conversation.get("id")))) {
                Object unread = conversation.get("unread_count");
                return unread instanceof Number ? ((Number) unread).intValue() : 0;
            }
        }
        return -1;
    }

    /** JWT của ADMIN tạo trực tiếp trong DB. */
    private String adminToken() {
        User admin = createAdmin();
        return jwtService.generateJwt(admin.getId(), SystemRole.ADMIN.name());
    }
}
