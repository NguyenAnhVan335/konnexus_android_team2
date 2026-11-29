package com.meta.junior;

import com.meta.junior.common.NortificationType;
import com.meta.junior.common.PostPrivacy;
import com.meta.junior.common.SystemRole;
import com.meta.junior.entity.Post;
import com.meta.junior.entity.PostComment;
import com.meta.junior.entity.User;
import com.meta.junior.repository.AdminAuditLogRepo;
import com.meta.junior.repository.NotificationRepo;
import com.meta.junior.repository.PostCommentRepo;
import com.meta.junior.repository.PostRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.auth.JwtService;
import io.quarkus.narayana.jta.QuarkusTransaction;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.time.LocalDateTime;
import java.util.UUID;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.is;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Kiểm thử HTTP cho luồng kiểm duyệt nội dung của quản trị viên (H2):
 * - ADMIN gỡ được bình luận của người khác; bình luận biến mất khỏi danh sách
 *   và số đếm bình luận của bài viết giảm (hồi quy lỗi chỉ đổi nội dung).
 * - Người không có quyền (không phải tác giả/chủ bài/ADMIN) nhận 403.
 * - ADMIN gỡ bài qua /api/admin/posts/{id}, khôi phục lại được; tác giả nhận
 *   thông báo SYSTEM và có bản ghi audit DELETE_POST.
 * - ADMIN gỡ bài của người khác qua /api/v1/posts/{id} cũng được audit + báo.
 */
@QuarkusTest
class AdminModerationHttpTest {

    @Inject
    UserRepo userRepo;

    @Inject
    PostRepo postRepo;

    @Inject
    PostCommentRepo commentRepo;

    @Inject
    NotificationRepo notificationRepo;

    @Inject
    AdminAuditLogRepo adminAuditLogRepo;

    @Inject
    JwtService jwtService;

    /** Id của bài viết + bình luận vừa tạo trong một transaction đã commit. */
    private record PostAndComment(UUID postId, UUID commentId) {
    }

    private User createUser(String prefix, SystemRole role) {
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        User user = new User();
        user.setUsername(prefix + "_" + suffix);
        user.setEmail(prefix + "_" + suffix + "@test.local");
        user.setPassword("secret123");
        user.setRole(role);
        user.set_active(true);
        user.setCreated_at(LocalDateTime.now());
        // Commit ngay để request REST (transaction riêng) nhìn thấy dữ liệu.
        QuarkusTransaction.requiringNew().run(() -> userRepo.persist(user));
        return user;
    }

    private String token(User user) {
        return jwtService.generateJwt(user.getId(), user.getRole().name());
    }

    private UUID createPost(User author, String content) {
        return QuarkusTransaction.requiringNew().call(() -> {
            Post post = Post.builder()
                    .author(author)
                    .content(content)
                    .privacy(PostPrivacy.PUBLIC)
                    .like_count(0)
                    .comment_count(0)
                    .is_edited(false)
                    .isDeleted(false)
                    .build();
            postRepo.persist(post);
            return post.getId();
        });
    }

    private PostAndComment createPostWithComment(User author, User commenter) {
        return QuarkusTransaction.requiringNew().call(() -> {
            Post post = Post.builder()
                    .author(author)
                    .content("Bài viết kiểm thử kiểm duyệt")
                    .privacy(PostPrivacy.PUBLIC)
                    .like_count(0)
                    .comment_count(1)
                    .is_edited(false)
                    .isDeleted(false)
                    .build();
            postRepo.persist(post);
            PostComment comment = PostComment.builder()
                    .post(post)
                    .author(commenter)
                    .content("Nội dung bình luận vi phạm")
                    .build();
            commentRepo.persist(comment);
            return new PostAndComment(post.getId(), comment.getId());
        });
    }

    private Post reloadPost(UUID postId) {
        return QuarkusTransaction.requiringNew().call(() -> postRepo.findById(postId));
    }

    private PostComment reloadComment(UUID commentId) {
        return QuarkusTransaction.requiringNew().call(() -> commentRepo.findById(commentId));
    }

    private long countSystemNotifications(UUID receiverId) {
        return QuarkusTransaction.requiringNew().call(() -> notificationRepo.count(
                "receiver_id = ?1 and type = ?2", receiverId, NortificationType.SYSTEM));
    }

    private long countAuditActions(String action, UUID postId) {
        return QuarkusTransaction.requiringNew().call(() -> adminAuditLogRepo.count(
                "action = ?1 and target_id = ?2", action, postId.toString()));
    }

    @Test
    void adminRemovesOtherUsersCommentAndItDisappearsFromList() {
        User admin = createUser("mod_admin", SystemRole.ADMIN);
        User author = createUser("mod_author", SystemRole.USER);
        User commenter = createUser("mod_commenter", SystemRole.USER);
        PostAndComment ids = createPostWithComment(author, commenter);

        given().auth().oauth2(token(admin))
                .when().delete("/api/v1/posts/comments/" + ids.commentId())
                .then().statusCode(200)
                .body("success", is(true));

        assertTrue(reloadComment(ids.commentId()).isDeleted(),
                "Bình luận phải được đánh dấu xóa mềm");
        assertEquals(0, reloadPost(ids.postId()).getComment_count(),
                "Số đếm bình luận của bài viết phải giảm");

        given().auth().oauth2(token(admin))
                .when().get("/api/v1/posts/" + ids.postId() + "/comments")
                .then().statusCode(200)
                .body("data.items.size()", is(0));
    }

    @Test
    void commentAuthorRemovesOwnComment() {
        User author = createUser("mod_own_author", SystemRole.USER);
        User commenter = createUser("mod_own_commenter", SystemRole.USER);
        PostAndComment ids = createPostWithComment(author, commenter);

        given().auth().oauth2(token(commenter))
                .when().delete("/api/v1/posts/comments/" + ids.commentId())
                .then().statusCode(200);

        assertTrue(reloadComment(ids.commentId()).isDeleted());
        assertEquals(0, reloadPost(ids.postId()).getComment_count());
    }

    @Test
    void strangerCannotRemoveComment() {
        User author = createUser("mod_stranger_author", SystemRole.USER);
        User commenter = createUser("mod_stranger_commenter", SystemRole.USER);
        User stranger = createUser("mod_stranger", SystemRole.USER);
        PostAndComment ids = createPostWithComment(author, commenter);

        given().auth().oauth2(token(stranger))
                .when().delete("/api/v1/posts/comments/" + ids.commentId())
                .then().statusCode(403);

        assertFalse(reloadComment(ids.commentId()).isDeleted(),
                "Người không có quyền không được làm thay đổi bình luận");
    }

    @Test
    void adminRemovesAndRestoresPostFromDashboard() {
        User admin = createUser("mod_post_admin", SystemRole.ADMIN);
        User author = createUser("mod_post_author", SystemRole.USER);
        UUID postId = createPost(author, "Bài viết bị gỡ bởi quản trị viên");

        given().auth().oauth2(token(admin))
                .when().delete("/api/admin/posts/" + postId)
                .then().statusCode(200)
                .body("data.is_deleted", is(true));

        assertTrue(reloadPost(postId).is_deleted());
        assertEquals(1L, countSystemNotifications(author.getId()),
                "Tác giả phải nhận thông báo SYSTEM");
        assertEquals(1L, countAuditActions("DELETE_POST", postId),
                "Thao tác gỡ bài phải được ghi audit");

        given().auth().oauth2(token(admin))
                .when().post("/api/admin/posts/" + postId + "/restore")
                .then().statusCode(200)
                .body("data.is_deleted", is(false));

        assertFalse(reloadPost(postId).is_deleted());
    }

    @Test
    void adminRemovesPostViaUserApiWithAuditAndNotification() {
        User admin = createUser("mod_v1_admin", SystemRole.ADMIN);
        User author = createUser("mod_v1_author", SystemRole.USER);
        UUID postId = createPost(author, "Bài viết bị gỡ từ bảng tin");

        given().auth().oauth2(token(admin))
                .when().delete("/api/v1/posts/" + postId)
                .then().statusCode(200);

        assertTrue(reloadPost(postId).is_deleted());
        assertEquals(1L, countSystemNotifications(author.getId()));
        assertEquals(1L, countAuditActions("DELETE_POST", postId));
    }
}
