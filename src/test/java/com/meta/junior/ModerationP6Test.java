package com.meta.junior;

import com.meta.junior.common.NortificationType;
import com.meta.junior.common.PostPrivacy;
import com.meta.junior.common.ReportStatus;
import com.meta.junior.common.ReportTargetType;
import com.meta.junior.dto.PageResponseDTO;
import com.meta.junior.dto.ReportRequestDTO;
import com.meta.junior.dto.ReportResponseDTO;
import com.meta.junior.dto.admin.AdminPostDTO;
import com.meta.junior.dto.social_media.post.PostResponseDTO;
import com.meta.junior.entity.Post;
import com.meta.junior.entity.User;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.NotificationRepo;
import com.meta.junior.repository.PostRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.NotificationService;
import com.meta.junior.service.PostSearchService;
import com.meta.junior.service.PostService;
import com.meta.junior.service.ReportService;
import com.meta.junior.service.admin.AdminPostService;
import io.quarkus.test.TestTransaction;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Kiểm thử hồi quy P6 (service-level, H2):
 * - tạo báo cáo rồi báo cáo trùng khi còn PENDING bị chặn 409
 * - RESOLVED + DELETE_TARGET xóa mềm bài viết và gửi thông báo SYSTEM
 * - announcement tạo đúng số notification cho user active
 * - bài bị xóa mềm không còn trong feed/search; khôi phục thì hiện lại
 */
@QuarkusTest
@TestTransaction
class ModerationP6Test {

    @Inject
    UserRepo userRepo;

    @Inject
    PostRepo postRepo;

    @Inject
    NotificationRepo notificationRepo;

    @Inject
    ReportService reportService;

    @Inject
    NotificationService notificationService;

    @Inject
    AdminPostService adminPostService;

    @Inject
    PostSearchService postSearchService;

    @Inject
    PostService postService;

    private User newUser(String prefix) {
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        User user = new User();
        user.setUsername(prefix + "_" + suffix);
        user.setEmail(prefix + "_" + suffix + "@test.local");
        user.setPassword("secret123");
        user.set_active(true);
        userRepo.persist(user);
        return user;
    }

    private Post newPost(User author, String content) {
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
        return post;
    }

    @Test
    void duplicatePendingReportIsRejected() {
        User reporter = newUser("p6_reporter");
        User author = newUser("p6_author");
        Post post = newPost(author, "Nội dung cần báo cáo");
        ReportRequestDTO request = new ReportRequestDTO(
                ReportTargetType.POST, post.getId(), "Spam quảng cáo");

        ReportResponseDTO created = reportService.createReport(reporter.getId(), request);
        assertEquals(ReportStatus.PENDING, created.status());
        assertNotNull(created.id());
        assertEquals(reporter.getUsername(), created.reporter_username());

        ApiException error = assertThrows(ApiException.class,
                () -> reportService.createReport(reporter.getId(), request));
        assertEquals(409, error.getStatusCode());
    }

    @Test
    void resolveWithDeleteTargetSoftDeletesPost() {
        User admin = newUser("p6_admin");
        User author = newUser("p6_bad_author");
        User reporter = newUser("p6_watcher");
        String keyword = "vipham_" + UUID.randomUUID().toString().substring(0, 6);
        Post post = newPost(author, "Nội dung " + keyword + " vi phạm quy định");

        ReportResponseDTO created = reportService.createReport(reporter.getId(),
                new ReportRequestDTO(ReportTargetType.POST, post.getId(), "Nội dung không phù hợp"));

        ReportResponseDTO handled = reportService.handleReport(admin.getId(), created.id(),
                ReportStatus.RESOLVED, "DELETE_TARGET");

        assertEquals(ReportStatus.RESOLVED, handled.status());
        assertEquals(admin.getId(), handled.handled_by());
        assertNotNull(handled.handled_at());

        Post reloaded = postRepo.findByIdOptional(post.getId()).orElseThrow();
        assertTrue(reloaded.is_deleted());

        assertFalse(searchContains(keyword, reporter.getId(), post.getId()),
                "Bài đã xóa mềm không được còn trong tìm kiếm");
        assertFalse(feedContains(reporter.getId(), post.getId()),
                "Bài đã xóa mềm không được còn trong feed");

        long systemNotifications = notificationRepo.count(
                "receiver_id = ?1 and type = ?2", author.getId(), NortificationType.SYSTEM);
        assertEquals(1L, systemNotifications);
    }

    @Test
    void announcementCreatesNotificationForEveryActiveUser() {
        User admin = newUser("p6_ann_admin");
        long activeUsers = userRepo.count("is_active = true");
        String message = "Thông báo kiểm thử " + UUID.randomUUID();

        int created = notificationService.announceToActiveUsers(admin.getId(), message);

        assertEquals(activeUsers, (long) created);
        assertEquals((long) created, notificationRepo.count("message = ?1", message));
        assertEquals((long) created, notificationRepo.count(
                "type = ?1 and message = ?2", NortificationType.SYSTEM, message));
    }

    @Test
    void adminSoftDeleteAndRestoreToggleVisibility() {
        User admin = newUser("p6_mod_admin");
        User author = newUser("p6_mod_author");
        String keyword = "kiemduyet_" + UUID.randomUUID().toString().substring(0, 6);
        Post post = newPost(author, "Bài viết " + keyword);

        AdminPostDTO deleted = adminPostService.softDelete(admin.getId(), post.getId());
        assertTrue(deleted.is_deleted());

        PageResponseDTO<AdminPostDTO> deletedList =
                adminPostService.getPosts(keyword, "true", 0, 10);
        assertEquals(1L, deletedList.total_elements());
        assertFalse(searchContains(keyword, author.getId(), post.getId()));

        AdminPostDTO restored = adminPostService.restore(admin.getId(), post.getId());
        assertFalse(restored.is_deleted());
        assertTrue(searchContains(keyword, author.getId(), post.getId()));
    }

    /** Kiểm tra bài viết còn xuất hiện trong kết quả tìm kiếm hay không. */
    private boolean searchContains(String keyword, UUID viewerId, UUID postId) {
        return postSearchService.searchByKeyword(viewerId, keyword, 0, 20).items().stream()
                .map(PostResponseDTO::getId)
                .anyMatch(postId::equals);
    }

    /** Kiểm tra bài viết còn xuất hiện trong bảng tin hay không. */
    private boolean feedContains(UUID viewerId, UUID postId) {
        return postService.getNewsfeed(viewerId, 0, 50).items().stream()
                .map(PostResponseDTO::getId)
                .anyMatch(postId::equals);
    }
}
