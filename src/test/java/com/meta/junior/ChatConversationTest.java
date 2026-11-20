package com.meta.junior;

import com.meta.junior.common.SystemRole;
import com.meta.junior.entity.User;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.MessageService;
import com.meta.junior.service.PresenceService;
import com.meta.junior.service.auth.JwtService;
import io.quarkus.narayana.jta.QuarkusTransaction;
import io.quarkus.test.TestTransaction;
import io.quarkus.test.junit.QuarkusTest;
import io.restassured.http.ContentType;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Map;
import java.util.UUID;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.is;
import static org.hamcrest.Matchers.notNullValue;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Kiểm thử hồi quy cho chat P2 trên H2:
 * - unread_count của chat DIRECT (A gửi 3 tin -> B chưa đọc 3, A chưa đọc 0)
 * - POST /read xóa số chưa đọc
 * - title chat DIRECT tính theo người xem
 * - người lạ xem thành viên bị 403
 * - PresenceService đặt offline user hết hạn heartbeat (> 90 giây)
 */
@QuarkusTest
class ChatConversationTest {

    @Inject
    UserRepo userRepo;

    @Inject
    JwtService jwtService;

    @Inject
    MessageService messageService;

    @Inject
    PresenceService presenceService;

    private User createUser(String prefix) {
        User user = new User();
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        user.setUsername(prefix + "_" + suffix);
        user.setEmail(prefix + "_" + suffix + "@test.local");
        user.setPassword("secret");
        user.set_active(true);
        // Dữ liệu test phải được commit để request REST (transaction riêng) nhìn thấy.
        QuarkusTransaction.requiringNew().run(() -> userRepo.persist(user));
        return user;
    }

    private String token(User user) {
        return jwtService.generateJwt(user.getId(), SystemRole.USER.name());
    }

    @Test
    void directChatTracksUnreadAndRead() {
        User alice = createUser("alice");
        User bob = createUser("bob");
        User stranger = createUser("stranger");
        String aliceToken = token(alice);
        String bobToken = token(bob);

        // A mở chat DIRECT với B: title tính theo người xem (với A là tên B).
        String convId = given().auth().oauth2(aliceToken).contentType(ContentType.JSON)
                .when().post("/api/conversations/direct/" + bob.getId())
                .then().statusCode(200)
                .body("conversation_type", is("DIRECT"))
                .body("title", is(bob.getUsername()))
                .body("unread_count", is(0))
                .extract().path("id");

        // A gửi 3 tin -> DTO trả về kèm username của A.
        for (int i = 1; i <= 3; i++) {
            given().auth().oauth2(aliceToken).contentType(ContentType.JSON)
                    .body(Map.of("conversation_id", convId, "content", "tin " + i))
                    .when().post("/api/messages")
                    .then().statusCode(201)
                    .body("username", is(alice.getUsername()))
                    .body("conversation_id", is(convId));
        }

        String convFilter = "find { it.id == '" + convId + "' }";
        given().auth().oauth2(bobToken)
                .when().get("/api/conversations")
                .then().statusCode(200)
                .body(convFilter + ".unread_count", is(3))
                .body(convFilter + ".title", is(alice.getUsername()))
                .body(convFilter + ".other_user_id", is(alice.getId().toString()))
                .body(convFilter + ".last_message", is("tin 3"))
                .body(convFilter + ".last_message_sender_id", is(alice.getId().toString()))
                .body(convFilter + ".member_count", is(2));

        // A đã gửi nên không có tin nào của người khác là chưa đọc.
        given().auth().oauth2(aliceToken)
                .when().get("/api/conversations")
                .then().statusCode(200)
                .body(convFilter + ".unread_count", is(0));

        // Lịch sử tin nhắn: mới nhất trước, có username người gửi.
        given().auth().oauth2(bobToken)
                .when().get("/api/messages/" + convId)
                .then().statusCode(200)
                .body("size()", is(3))
                .body("[0].content", is("tin 3"))
                .body("[0].username", is(alice.getUsername()));

        // B đánh dấu đã đọc -> số chưa đọc về 0.
        given().auth().oauth2(bobToken).contentType(ContentType.JSON)
                .when().post("/api/conversations/" + convId + "/read")
                .then().statusCode(200)
                .body("message", is("ok"));
        given().auth().oauth2(bobToken)
                .when().get("/api/conversations")
                .then().statusCode(200)
                .body(convFilter + ".unread_count", is(0));

        // Người lạ xem thành viên -> 403 JSON {"message": ...}.
        given().auth().oauth2(token(stranger))
                .when().get("/api/conversations/" + convId + "/members")
                .then().statusCode(403)
                .body("message", notNullValue());

        // Chat DIRECT không cho đổi tên/xóa nhóm (chỉ chat GROUP).
        given().auth().oauth2(aliceToken).contentType(ContentType.JSON)
                .body(Map.of("title", "đổi tên"))
                .when().put("/api/conversations/" + convId)
                .then().statusCode(403)
                .body("message", notNullValue());

        // Dashboard đếm tin theo ngày bằng GROUP BY ngay trong DB.
        Map<LocalDate, Long> byDay = QuarkusTransaction.requiringNew()
                .call(() -> messageService.countMessagesByDay(7));
        assertTrue(byDay.getOrDefault(LocalDate.now(), 0L) >= 3L);
    }

    @Test
    @TestTransaction
    void presenceServiceMarksStaleUsersOffline() {
        String suffix = UUID.randomUUID().toString().substring(0, 8);

        User stale = new User();
        stale.setUsername("stale_" + suffix);
        stale.setEmail("stale_" + suffix + "@test.local");
        stale.setPassword("secret");
        stale.set_active(true);
        stale.set_online(true);
        stale.setLast_seen(LocalDateTime.now().minusMinutes(5));
        userRepo.persist(stale);

        User fresh = new User();
        fresh.setUsername("fresh_" + suffix);
        fresh.setEmail("fresh_" + suffix + "@test.local");
        fresh.setPassword("secret");
        fresh.set_active(true);
        fresh.set_online(true);
        fresh.setLast_seen(LocalDateTime.now());
        userRepo.persist(fresh);

        userRepo.getEntityManager().flush();
        assertTrue(presenceService.expireStalePresence() >= 1);

        // Bulk update không đi qua persistence context -> clear rồi đọc lại.
        userRepo.getEntityManager().flush();
        userRepo.getEntityManager().clear();
        assertFalse(userRepo.findById(stale.getId()).is_online());
        assertTrue(userRepo.findById(fresh.getId()).is_online());
    }
}
