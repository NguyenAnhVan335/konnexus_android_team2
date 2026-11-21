package com.meta.junior;

import com.meta.junior.common.FriendRequestStatus;
import com.meta.junior.common.SystemRole;
import com.meta.junior.entity.Friendship;
import com.meta.junior.entity.User;
import com.meta.junior.repository.FriendshipRepo;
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
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.greaterThanOrEqualTo;
import static org.hamcrest.Matchers.hasKey;
import static org.hamcrest.Matchers.is;
import static org.hamcrest.Matchers.notNullValue;
import static org.hamcrest.Matchers.nullValue;

/**
 * P11: kiểm thử quản lý nhóm ở backend — tin hệ thống cho từng thao tác,
 * chuyển quyền khi ADMIN cuối rời nhóm, không cho hạ quyền ADMIN cuối cùng,
 * xóa nhóm khi hết thành viên và vai trò/online trong danh sách thành viên.
 */
@QuarkusTest
class GroupManagementP11Test {

    @Inject
    UserRepo userRepo;

    @Inject
    FriendshipRepo friendshipRepo;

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

    private String createGroup(String adminToken, String title, List<String> memberIds) {
        return given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("title", title, "memberIds", memberIds))
                .when().post("/api/conversations")
                .then().statusCode(200)
                .body("conversation_type", is("GROUP"))
                .extract().path("id");
    }

    @Test
    void groupActionsCreateSystemMessagesAndKeepAtLeastOneAdmin() {
        User admin = createUser("p11admin");
        User member1 = createUser("p11m1");
        User member2 = createUser("p11m2");
        User newcomer = createUser("p11m3");
        String adminToken = token(admin);
        String memberToken = token(member1);

        makeFriends(admin, member1);
        makeFriends(admin, member2);
        makeFriends(admin, newcomer);
        String convId = createGroup(adminToken, "Nhóm P11",
                List.of(member1.getId().toString(), member2.getId().toString()));

        // Tạo nhóm -> 1 tin hệ thống.
        given().auth().oauth2(adminToken)
                .when().get("/api/messages/" + convId)
                .then().statusCode(200)
                .body("size()", is(1))
                .body("[0].message_type", is("SYSTEM"))
                .body("[0].content", containsString("đã tạo nhóm"));

        // Thêm thành viên -> tin hệ thống nêu tên người được thêm.
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("memberIds", List.of(newcomer.getId().toString())))
                .when().post("/api/conversations/" + convId + "/members")
                .then().statusCode(200).body("added", is(1));
        given().auth().oauth2(adminToken)
                .when().get("/api/messages/" + convId)
                .then().statusCode(200)
                .body("[0].message_type", is("SYSTEM"))
                .body("[0].content", containsString(newcomer.getUsername()));

        // Đổi tên -> tin hệ thống.
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("title", "Nhóm P11 đổi tên"))
                .when().put("/api/conversations/" + convId)
                .then().statusCode(200).body("message", is("ok"));
        given().auth().oauth2(adminToken)
                .when().get("/api/messages/" + convId)
                .then().statusCode(200)
                .body("[0].content", containsString("đổi tên nhóm"));

        // Đổi ảnh -> tin hệ thống.
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("avatar_url", "https://example.com/p11.png"))
                .when().put("/api/conversations/" + convId)
                .then().statusCode(200);
        given().auth().oauth2(adminToken)
                .when().get("/api/messages/" + convId)
                .then().statusCode(200)
                .body("[0].content", containsString("đổi ảnh nhóm"));

        // Thăng member1 làm ADMIN rồi hạ xuống thành viên: hợp lệ vì còn admin.
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("role", "ADMIN"))
                .when().put("/api/conversations/" + convId
                        + "/members/" + member1.getId() + "/role")
                .then().statusCode(200).body("updated_row", is(1));
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("role", "MEMBER"))
                .when().put("/api/conversations/" + convId
                        + "/members/" + member1.getId() + "/role")
                .then().statusCode(200).body("updated_row", is(1));

        // Hạ quyền ADMIN cuối cùng -> 400 kèm JSON message.
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("role", "MEMBER"))
                .when().put("/api/conversations/" + convId
                        + "/members/" + admin.getId() + "/role")
                .then().statusCode(400).body("message", notNullValue());

        // ADMIN rời nhóm -> phải còn ít nhất 1 ADMIN và có tin hệ thống.
        given().auth().oauth2(adminToken)
                .when().delete("/api/conversations/" + convId
                        + "/members/" + admin.getId())
                .then().statusCode(200).body("deleted_row", is(1));
        given().auth().oauth2(memberToken)
                .when().get("/api/conversations/" + convId + "/members")
                .then().statusCode(200)
                .body("size()", is(3))
                .body("findAll { it.group_role == 'ADMIN' }.size()", is(1))
                .body("[0].group_role", is("ADMIN"))
                .body("[0]", hasKey("is_online"));
        given().auth().oauth2(memberToken)
                .when().get("/api/messages/" + convId)
                .then().statusCode(200)
                .body("[0].message_type", is("SYSTEM"))
                .body("[0].content", containsString("đã rời nhóm"));
    }


    @Test
    void systemMessageIsNotUnreadForTheActor() {
        User admin = createUser("p11unreadA");
        User member = createUser("p11unreadB");
        String adminToken = token(admin);
        String memberToken = token(member);
        makeFriends(admin, member);
        String convId = createGroup(adminToken, "Nhóm đọc",
                List.of(member.getId().toString()));

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("title", "Nhóm đọc 2"))
                .when().put("/api/conversations/" + convId)
                .then().statusCode(200);

        String filter = "find { it.id == '" + convId + "' }";
        given().auth().oauth2(adminToken)
                .when().get("/api/conversations")
                .then().statusCode(200)
                .body(filter + ".last_message_type", is("SYSTEM"))
                .body(filter + ".unread_count", is(0));
        given().auth().oauth2(memberToken)
                .when().get("/api/conversations")
                .then().statusCode(200)
                .body(filter + ".unread_count", greaterThanOrEqualTo(1));
    }

    @Test
    void leavingLastMemberDeletesGroup() {
        User admin = createUser("p11solo");
        String adminToken = token(admin);
        String convId = createGroup(adminToken, "Nhóm một người", List.of());

        given().auth().oauth2(adminToken)
                .when().delete("/api/conversations/" + convId
                        + "/members/" + admin.getId())
                .then().statusCode(200).body("deleted_row", is(1));

        given().auth().oauth2(adminToken)
                .when().get("/api/conversations")
                .then().statusCode(200)
                .body("find { it.id == '" + convId + "' }", nullValue());
        given().auth().oauth2(adminToken)
                .when().get("/api/messages/" + convId)
                .then().statusCode(403).body("message", notNullValue());
    }
}

