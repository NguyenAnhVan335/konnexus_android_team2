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
import static org.hamcrest.Matchers.hasItems;
import static org.hamcrest.Matchers.is;
import static org.hamcrest.Matchers.notNullValue;
import static org.hamcrest.Matchers.nullValue;

/**
 * Kiểm thử các endpoint mà màn "Thông tin nhóm" (P1) sử dụng:
 * - xem thành viên + vai trò
 * - ADMIN đổi tên/ảnh mà không ghi đè field còn lại
 * - thêm thành viên, đổi quyền, kick, tự rời nhóm
 * - thành viên thường bị 403 khi quản lý nhóm
 */
@QuarkusTest
class GroupChatInfoTest {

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

    /** Tạo quan hệ bạn bè ACCEPTED để nhóm chat cho phép thêm thành viên. */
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
                .body("title", is(title))
                .extract().path("id");
    }

    @Test
    void membersExposeRolesAndAdminCanRenameWithoutLosingAvatar() {
        User admin = createUser("gadmin");
        User member = createUser("gmember");
        String adminToken = token(admin);
        String memberToken = token(member);

        makeFriends(admin, member);
        String convId = createGroup(adminToken, "Nhóm A",
                List.of(member.getId().toString()));

        given().auth().oauth2(memberToken)
                .when().get("/api/conversations/" + convId + "/members")
                .then().statusCode(200)
                .body("size()", is(2))
                .body("username", hasItems(admin.getUsername(), member.getUsername()))
                .body("find { it.username == '" + admin.getUsername() + "' }.group_role",
                        is("ADMIN"))
                .body("find { it.username == '" + member.getUsername() + "' }.group_role",
                        is("MEMBER"));

        // Thành viên thường không được đổi tên nhóm.
        given().auth().oauth2(memberToken).contentType(ContentType.JSON)
                .body(Map.of("title", "Không được đổi"))
                .when().put("/api/conversations/" + convId)
                .then().statusCode(403)
                .body("message", notNullValue());

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("title", "Nhóm B"))
                .when().put("/api/conversations/" + convId)
                .then().statusCode(200).body("message", is("ok"));

        // Chỉ gửi avatar: tên vừa đổi phải được giữ nguyên (không bị null).
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("avatar_url", "https://example.com/group.png"))
                .when().put("/api/conversations/" + convId)
                .then().statusCode(200).body("message", is("ok"));

        String filter = "find { it.id == '" + convId + "' }";
        given().auth().oauth2(memberToken)
                .when().get("/api/conversations")
                .then().statusCode(200)
                .body(filter + ".title", is("Nhóm B"))
                .body(filter + ".avatar_url", is("https://example.com/group.png"));
    }

    @Test
    void adminCanAddPromoteKickAndMemberCanLeave() {
        User admin = createUser("gadmin2");
        User member = createUser("gmember2");
        User newcomer = createUser("gnew");
        User outsider = createUser("gout");
        String adminToken = token(admin);
        String memberToken = token(member);
        String newcomerToken = token(newcomer);

        makeFriends(admin, member);
        makeFriends(admin, newcomer);
        String convId = createGroup(adminToken, "Nhóm quản trị",
                List.of(member.getId().toString()));

        // Thêm thành viên mới từ endpoint của màn thông tin nhóm.
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("memberIds", List.of(newcomer.getId().toString())))
                .when().post("/api/conversations/" + convId + "/members")
                .then().statusCode(200)
                .body("message", is("ok"))
                .body("added", is(1));

        // Đổi quyền newcomer -> ADMIN.
        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("role", "ADMIN"))
                .when().put("/api/conversations/" + convId
                        + "/members/" + newcomer.getId() + "/role")
                .then().statusCode(200).body("updated_row", is(1));
        given().auth().oauth2(memberToken)
                .when().get("/api/conversations/" + convId + "/members")
                .then().statusCode(200)
                .body("find { it.username == '" + newcomer.getUsername() + "' }.group_role",
                        is("ADMIN"));

        // Thành viên thường không được kick người khác.
        given().auth().oauth2(memberToken)
                .when().delete("/api/conversations/" + convId
                        + "/members/" + outsider.getId())
                .then().statusCode(403)
                .body("message", notNullValue());

        // ADMIN kick member cũ.
        given().auth().oauth2(adminToken)
                .when().delete("/api/conversations/" + convId
                        + "/members/" + member.getId())
                .then().statusCode(200).body("deleted_row", is(1));
        given().auth().oauth2(memberToken)
                .when().get("/api/conversations")
                .then().statusCode(200)
                .body("find { it.id == '" + convId + "' }", nullValue());

        // Tự rời nhóm (newcomer lúc này là ADMIN nhưng vẫn được rời).
        given().auth().oauth2(newcomerToken)
                .when().delete("/api/conversations/" + convId
                        + "/members/" + newcomer.getId())
                .then().statusCode(200).body("deleted_row", is(1));
    }
}
