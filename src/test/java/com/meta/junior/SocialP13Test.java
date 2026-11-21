package com.meta.junior;

import com.meta.junior.common.FriendRequestStatus;
import com.meta.junior.common.SystemRole;
import com.meta.junior.entity.Friendship;
import com.meta.junior.entity.Message;
import com.meta.junior.entity.User;
import com.meta.junior.repository.FriendshipRepo;
import com.meta.junior.repository.MessageRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.auth.JwtService;
import io.quarkus.narayana.jta.QuarkusTransaction;
import io.quarkus.test.junit.QuarkusTest;
import io.restassured.http.ContentType;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.empty;
import static org.hamcrest.Matchers.is;
import static org.hamcrest.Matchers.notNullValue;
import static org.hamcrest.Matchers.nullValue;

/**
 * P13: sửa/thu hồi tin nhắn, tắt thông báo/ghim hội thoại, chặn người dùng và
 * lưu bài viết. Chạy trên H2 (schema drop-and-create) nên không cần DB thật.
 */
@QuarkusTest
class SocialP13Test {

    @Inject
    UserRepo userRepo;

    @Inject
    FriendshipRepo friendshipRepo;

    @Inject
    MessageRepo messageRepo;

    @Inject
    JwtService jwtService;

    private User createUser(String prefix) {
        User user = new User();
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        user.setUsername(prefix + "_" + suffix);
        user.setEmail(prefix + "_" + suffix + "@test.local");
        user.setPassword("secret");
        user.set_active(true);
        QuarkusTransaction.requiringNew().run(() -> userRepo.persist(user));
        return user;
    }

    private String token(User user) {
        return jwtService.generateJwt(user.getId(), SystemRole.USER.name());
    }

    private void makeFriends(User a, User b) {
        Friendship friendship = new Friendship();
        friendship.setSender(a);
        friendship.setReceiver(b);
        friendship.setStatus(FriendRequestStatus.ACCEPTED);
        QuarkusTransaction.requiringNew().run(() -> friendshipRepo.persist(friendship));
    }

    private String directConversation(String token, UUID otherUserId) {
        return given().auth().oauth2(token).contentType(ContentType.JSON)
                .when().post("/api/conversations/direct/" + otherUserId)
                .then().statusCode(200)
                .extract().path("id");
    }

    private String sendMessage(String token, String conversationId, String content) {
        return given().auth().oauth2(token).contentType(ContentType.JSON)
                .body(Map.of("conversation_id", conversationId, "content", content))
                .when().post("/api/messages")
                .then().statusCode(201)
                .extract().path("id");
    }

    @Test
    void editAndRecallRespectPermissionsAndTimeWindow() {
        User alice = createUser("p13a");
        User bob = createUser("p13b");
        String aliceToken = token(alice);
        String bobToken = token(bob);
        String convId = directConversation(aliceToken, bob.getId());

        String messageId = sendMessage(aliceToken, convId, "xin chào");

        // Người khác không được sửa.
        given().auth().oauth2(bobToken).contentType(ContentType.JSON)
                .body(Map.of("content", "sửa trộm"))
                .when().put("/api/messages/" + messageId)
                .then().statusCode(403).body("message", notNullValue());

        // Người gửi sửa được và có edited_at.
        given().auth().oauth2(aliceToken).contentType(ContentType.JSON)
                .body(Map.of("content", "xin chào (đã sửa)"))
                .when().put("/api/messages/" + messageId)
                .then().statusCode(200)
                .body("content", is("xin chào (đã sửa)"))
                .body("edited_at", notNullValue())
                .body("is_recalled", is(false));

        // Quá 15 phút thì không sửa được.
        String oldMessageId = sendMessage(aliceToken, convId, "tin cũ");
        QuarkusTransaction.requiringNew().run(() -> {
            Message message = messageRepo.findById(UUID.fromString(oldMessageId));
            message.setCreated_at(LocalDateTime.now().minusMinutes(16));
        });
        given().auth().oauth2(aliceToken).contentType(ContentType.JSON)
                .body(Map.of("content", "sửa muộn"))
                .when().put("/api/messages/" + oldMessageId)
                .then().statusCode(400).body("message", notNullValue());

        // Người khác không thu hồi được; người gửi thu hồi được bất kỳ lúc nào.
        given().auth().oauth2(bobToken)
                .when().delete("/api/messages/" + messageId)
                .then().statusCode(403).body("message", notNullValue());
        given().auth().oauth2(aliceToken)
                .when().delete("/api/messages/" + messageId)
                .then().statusCode(200)
                .body("is_recalled", is(true))
                .body("content", nullValue())
                .body("attachment_url", nullValue());
        given().auth().oauth2(aliceToken)
                .when().delete("/api/messages/" + oldMessageId)
                .then().statusCode(200).body("is_recalled", is(true));

        // Tin thu hồi không lộ nội dung ở danh sách hội thoại.
        String filter = "find { it.id == '" + convId + "' }";
        given().auth().oauth2(aliceToken)
                .when().get("/api/conversations")
                .then().statusCode(200)
                .body(filter + ".last_message", is("Tin nhắn đã thu hồi"));
    }

    @Test
    void groupAdminCanRecallOthersMessages() {
        User admin = createUser("p13admin");
        User member = createUser("p13member");
        String adminToken = token(admin);
        String memberToken = token(member);
        makeFriends(admin, member);

        String convId = given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("title", "Nhóm P13",
                        "memberIds", List.of(member.getId().toString())))
                .when().post("/api/conversations")
                .then().statusCode(200)
                .extract().path("id");

        String messageId = sendMessage(memberToken, convId, "tin của thành viên");

        given().auth().oauth2(adminToken)
                .when().delete("/api/messages/" + messageId)
                .then().statusCode(200).body("is_recalled", is(true));
    }


    @Test
    void blockPreventsDirectMessagesFriendRequestsAndSearch() {
        User alice = createUser("p13blockA");
        User bob = createUser("p13blockB");
        String aliceToken = token(alice);
        String bobToken = token(bob);
        String convId = directConversation(aliceToken, bob.getId());

        given().auth().oauth2(aliceToken).contentType(ContentType.JSON)
                .when().post("/api/blocks/" + bob.getId())
                .then().statusCode(200).body("blocked", is(true));

        given().auth().oauth2(aliceToken)
                .when().get("/api/blocks")
                .then().statusCode(200)
                .body("size()", is(1))
                .body("[0].id", is(bob.getId().toString()));

        // Người bị chặn không gửi được tin vào chat 1-1.
        given().auth().oauth2(bobToken).contentType(ContentType.JSON)
                .body(Map.of("conversation_id", convId, "content", "hello"))
                .when().post("/api/messages")
                .then().statusCode(403)
                .body("message", is("Bạn không thể nhắn tin cho người này"));

        // Người bị chặn không gửi được lời mời kết bạn.
        given().auth().oauth2(bobToken).contentType(ContentType.JSON)
                .body(Map.of("receiverId", alice.getId().toString()))
                .when().post("/api/friends/requests")
                .then().statusCode(403).body("message", notNullValue());

        // Không hiện trong tìm kiếm người dùng của nhau.
        given().auth().oauth2(aliceToken)
                .when().get("/api/users/search?keyword=" + bob.getUsername())
                .then().statusCode(200)
                .body("data", empty());

        // Bỏ chặn thì gửi tin lại được.
        given().auth().oauth2(aliceToken)
                .when().delete("/api/blocks/" + bob.getId())
                .then().statusCode(200).body("blocked", is(false));
        given().auth().oauth2(bobToken).contentType(ContentType.JSON)
                .body(Map.of("conversation_id", convId, "content", "hello lại"))
                .when().post("/api/messages")
                .then().statusCode(201).body("content", is("hello lại"));
    }

    @Test
    void mutePinAndBookmarksWorkAsExpected() {
        User alice = createUser("p13setA");
        User bob = createUser("p13setB");
        User carol = createUser("p13setC");
        String aliceToken = token(alice);
        String convWithBob = directConversation(aliceToken, bob.getId());
        String convWithCarol = directConversation(aliceToken, carol.getId());

        given().auth().oauth2(aliceToken).contentType(ContentType.JSON)
                .body(Map.of("muted", true))
                .when().put("/api/conversations/" + convWithBob + "/settings")
                .then().statusCode(200)
                .body("muted", is(true));
        given().auth().oauth2(aliceToken).contentType(ContentType.JSON)
                .body(Map.of("pinned", true))
                .when().put("/api/conversations/" + convWithCarol + "/settings")
                .then().statusCode(200)
                .body("pinned", is(true));

        String pinnedFilter = "find { it.id == '" + convWithCarol + "' }";
        String mutedFilter = "find { it.id == '" + convWithBob + "' }";
        given().auth().oauth2(aliceToken)
                .when().get("/api/conversations")
                .then().statusCode(200)
                .body("[0].id", is(convWithCarol))
                .body(pinnedFilter + ".pinned", is(true))
                .body(mutedFilter + ".muted", is(true));

        // Lưu bài viết -> xuất hiện trong danh sách đã lưu với bookmarked=true.
        String postId = given().auth().oauth2(aliceToken).contentType(ContentType.JSON)
                .body(Map.of("content", "Bài viết P13", "privacy", "PUBLIC"))
                .when().post("/api/v1/posts")
                .then().statusCode(201)
                .extract().path("data.id");

        given().auth().oauth2(aliceToken)
                .contentType(ContentType.JSON)
                .when().post("/api/v1/posts/" + postId + "/bookmark")
                .then().statusCode(200);
        given().auth().oauth2(aliceToken)
                .when().get("/api/v1/posts/bookmarks")
                .then().statusCode(200)
                .body("data.items.size()", is(1))
                .body("data.items[0].id", is(postId))
                .body("data.items[0].bookmarked", is(true));

        // Bài bị xóa mềm không còn trong danh sách đã lưu.
        given().auth().oauth2(aliceToken)
                .when().delete("/api/v1/posts/" + postId)
                .then().statusCode(200);
        given().auth().oauth2(aliceToken)
                .when().get("/api/v1/posts/bookmarks")
                .then().statusCode(200)
                .body("data.items", empty());
    }
}

