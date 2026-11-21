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

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.is;

/**
 * Nhóm chat chỉ được thêm bạn bè đã ACCEPTED:
 * - tạo nhóm với người không phải bạn -> 400 kèm {"message": ...}
 * - tạo nhóm với bạn -> 200 (loại trùng id và chính người tạo)
 * - thêm thành viên không phải bạn -> 400; là bạn -> 200
 * - tối đa 50 thành viên; ADMIN hệ thống không bị giới hạn
 */
@QuarkusTest
class GroupFriendsOnlyTest {

    private static final String FRIENDS_ONLY = "Chỉ có thể thêm bạn bè vào nhóm.";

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
        // Dữ liệu test phải được commit để request REST (transaction riêng) nhìn thấy.
        QuarkusTransaction.requiringNew().run(() -> userRepo.persist(user));
        return user;
    }

    private String token(User user) {
        return token(user, SystemRole.USER);
    }

    private String token(User user, SystemRole role) {
        return jwtService.generateJwt(user.getId(), role.name());
    }

    /** Tạo quan hệ bạn bè ACCEPTED giữa 2 user. */
    private void makeFriends(User a, User b) {
        Friendship friendship = new Friendship();
        friendship.setSender(a);
        friendship.setReceiver(b);
        friendship.setStatus(FriendRequestStatus.ACCEPTED);
        QuarkusTransaction.requiringNew().run(() -> friendshipRepo.persist(friendship));
    }

    @Test
    void createGroupWithNonFriendIsRejected() {
        User owner = createUser("gfowner");
        User stranger = createUser("gfstranger");

        given().auth().oauth2(token(owner)).contentType(ContentType.JSON)
                .body(Map.of("title", "Nhóm người lạ",
                        "memberIds", List.of(stranger.getId().toString())))
                .when().post("/api/conversations")
                .then().statusCode(400)
                .body("message", is(FRIENDS_ONLY));
    }

    @Test
    void createGroupWithFriendSucceeds() {
        User owner = createUser("gfowner2");
        User friend = createUser("gffriend");
        makeFriends(owner, friend);

        // Gửi trùng id và chính mình: backend phải loại bỏ, chỉ còn 2 thành viên.
        given().auth().oauth2(token(owner)).contentType(ContentType.JSON)
                .body(Map.of("title", "Nhóm bạn bè", "memberIds", List.of(
                        friend.getId().toString(),
                        friend.getId().toString(),
                        owner.getId().toString())))
                .when().post("/api/conversations")
                .then().statusCode(200)
                .body("conversation_type", is("GROUP"))
                .body("member_count", is(2));
    }

    @Test
    void addMemberRequiresAcceptedFriendship() {
        User owner = createUser("gfadmin");
        User friend = createUser("gffriend2");
        User friend2 = createUser("gffriend3");
        User stranger = createUser("gfstranger2");
        makeFriends(owner, friend);
        makeFriends(owner, friend2);

        String convId = given().auth().oauth2(token(owner)).contentType(ContentType.JSON)
                .body(Map.of("title", "Nhóm thêm thành viên",
                        "memberIds", List.of(friend.getId().toString())))
                .when().post("/api/conversations")
                .then().statusCode(200)
                .extract().path("id");

        // Người lạ: bị từ chối và không thêm vào nhóm.
        given().auth().oauth2(token(owner)).contentType(ContentType.JSON)
                .body(Map.of("memberIds", List.of(stranger.getId().toString())))
                .when().post("/api/conversations/" + convId + "/members")
                .then().statusCode(400)
                .body("message", is(FRIENDS_ONLY));

        // Bạn bè đã ACCEPTED: thêm thành công.
        given().auth().oauth2(token(owner)).contentType(ContentType.JSON)
                .body(Map.of("memberIds", List.of(friend2.getId().toString())))
                .when().post("/api/conversations/" + convId + "/members")
                .then().statusCode(200)
                .body("message", is("ok"))
                .body("added", is(1));

        // Thêm lại người đã ở trong nhóm: không tạo bản ghi trùng.
        given().auth().oauth2(token(owner)).contentType(ContentType.JSON)
                .body(Map.of("memberIds", List.of(friend2.getId().toString())))
                .when().post("/api/conversations/" + convId + "/members")
                .then().statusCode(200)
                .body("added", is(0));
    }

    @Test
    void systemAdminBypassesFriendshipRequirement() {
        User admin = createUser("gfsysadmin");
        User stranger = createUser("gfstranger3");
        User stranger2 = createUser("gfstranger4");
        String adminToken = token(admin, SystemRole.ADMIN);

        String convId = given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("title", "Nhóm của ADMIN",
                        "memberIds", List.of(stranger.getId().toString())))
                .when().post("/api/conversations")
                .then().statusCode(200)
                .body("member_count", is(2))
                .extract().path("id");

        given().auth().oauth2(adminToken).contentType(ContentType.JSON)
                .body(Map.of("memberIds", List.of(stranger2.getId().toString())))
                .when().post("/api/conversations/" + convId + "/members")
                .then().statusCode(200)
                .body("added", is(1));
    }

    @Test
    void groupIsLimitedToFiftyMembers() {
        User admin = createUser("gflimitadmin");
        List<String> memberIds = new ArrayList<>();
        for (int i = 0; i < 50; i++) {
            memberIds.add(UUID.randomUUID().toString());
        }

        // 50 người được mời + người tạo = 51 -> vượt giới hạn.
        given().auth().oauth2(token(admin, SystemRole.ADMIN)).contentType(ContentType.JSON)
                .body(Map.of("title", "Nhóm quá đông", "memberIds", memberIds))
                .when().post("/api/conversations")
                .then().statusCode(400)
                .body("message", is("Nhóm chỉ được tối đa 50 thành viên"));
    }
}
