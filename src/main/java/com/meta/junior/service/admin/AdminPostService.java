package com.meta.junior.service.admin;

import com.meta.junior.dto.PageResponseDTO;
import com.meta.junior.dto.admin.AdminPostDTO;
import com.meta.junior.entity.Post;
import com.meta.junior.entity.User;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.PostRepo;
import com.meta.junior.service.HashtagService;
import com.meta.junior.service.NotificationService;
import io.quarkus.hibernate.orm.panache.PanacheQuery;
import io.quarkus.panache.common.Page;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeParseException;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

/**
 * Kiểm duyệt bài viết cho quản trị viên: danh sách (gồm cả bài đã xóa mềm),
 * xóa mềm và khôi phục. Mọi thao tác ghi đều ghi nhật ký và gửi thông báo SYSTEM
 * cho tác giả qua {@link NotificationService#notifySystem}.
 */
@ApplicationScoped
public class AdminPostService {

    /** Độ dài nội dung rút gọn trả cho bảng quản trị. */
    private static final int EXCERPT_MAX_LENGTH = 160;

    @Inject
    PostRepo postRepo;

    @Inject
    HashtagService hashtagService;

    @Inject
    NotificationService notificationService;

    @Inject
    AdminAuditService adminAuditService;

    /** Danh sách bài viết theo từ khóa + trạng thái xóa, phân trang ở server. */
    @Transactional
    public PageResponseDTO<AdminPostDTO> getPosts(String keyword, String deleted, int page, int size) {
        return getPosts(keyword, deleted, null, null, null, page, size);
    }

    /**
     * Danh sách bài viết cho kiểm duyệt với bộ lọc nâng cao (P10):
     * từ khóa nội dung, trạng thái xóa, tên tác giả và khoảng ngày tạo.
     * Ngày nhận {@code yyyy-MM-dd} hoặc ISO-8601 {@code yyyy-MM-ddTHH:mm:ss}.
     */
    @Transactional
    public PageResponseDTO<AdminPostDTO> getPosts(String keyword, String deleted, String author,
                                                  String from, String to, int page, int size) {
        int safePage = Math.max(0, page);
        int safeSize = size <= 0 ? 20 : Math.min(size, 100);
        Boolean deletedFilter = parseDeletedFilter(deleted);
        LocalDateTime fromTime = parseDateTime(from, false, "from");
        LocalDateTime toTime = parseDateTime(to, true, "to");
        if (fromTime != null && toTime != null && fromTime.isAfter(toTime)) {
            throw new ApiException(400, "Khoảng thời gian không hợp lệ: 'from' phải trước 'to'");
        }

        PanacheQuery<Post> query = postRepo.findForAdmin(
                keyword, deletedFilter, author, fromTime, toTime, Page.of(safePage, safeSize));
        long total = query.count();
        List<AdminPostDTO> items = query.list().stream().map(this::toDto).toList();
        int totalPages = total == 0 ? 0 : (int) ((total + safeSize - 1) / safeSize);
        return PageResponseDTO.of(items, safePage, safeSize, total, totalPages);
    }

    /** Xóa mềm bài viết, gỡ hashtag, thông báo tác giả và ghi audit. */
    @Transactional
    public AdminPostDTO softDelete(UUID adminId, UUID postId) {
        Post post = requirePost(postId);
        if (post.isDeleted()) {
            throw new ApiException(409, "Bài viết đã bị xóa trước đó");
        }
        post.set_deleted(true);
        hashtagService.removePostHashtags(post.getId());

        User author = post.getAuthor();
        if (author != null) {
            notificationService.notifySystem(author.getId(), adminId,
                    "Bài viết của bạn đã bị gỡ do vi phạm quy định cộng đồng.",
                    post.getId(), null);
        }
        adminAuditService.log(adminId, "DELETE_POST", "POST", post.getId().toString(),
                "Xóa mềm bài viết của " + (author == null ? "không xác định" : author.getUsername()));
        return toDto(post);
    }

    /** Khôi phục bài viết đã xóa mềm, đồng bộ lại hashtag và ghi audit. */
    @Transactional
    public AdminPostDTO restore(UUID adminId, UUID postId) {
        Post post = requirePost(postId);
        if (!post.isDeleted()) {
            throw new ApiException(409, "Bài viết chưa bị xóa");
        }
        post.set_deleted(false);
        hashtagService.syncPostHashtags(post, post.getContent());

        User author = post.getAuthor();
        if (author != null) {
            notificationService.notifySystem(author.getId(), adminId,
                    "Bài viết của bạn đã được phục hồi.",
                    post.getId(), null);
        }
        adminAuditService.log(adminId, "RESTORE_POST", "POST", post.getId().toString(),
                "Khôi phục bài viết của " + (author == null ? "không xác định" : author.getUsername()));
        return toDto(post);
    }

    private Post requirePost(UUID postId) {
        return postRepo.findByIdIncludingDeleted(postId)
                .orElseThrow(() -> new ApiException(404, "Bài viết không tồn tại"));
    }

    /** Chuyển "false|true|all" sang bộ lọc; null nghĩa là lấy tất cả. */
    private Boolean parseDeletedFilter(String deleted) {
        if (deleted == null || deleted.isBlank() || "all".equalsIgnoreCase(deleted.trim())) {
            return null;
        }
        String normalized = deleted.trim().toLowerCase(Locale.ROOT);
        if ("true".equals(normalized)) {
            return Boolean.TRUE;
        }
        if ("false".equals(normalized)) {
            return Boolean.FALSE;
        }
        throw new ApiException(400, "Giá trị deleted không hợp lệ (false|true|all)");
    }

    /**
     * Đọc tham số ngày của bộ lọc. Chuỗi rỗng/null = không lọc.
     * Hỗ trợ {@code yyyy-MM-dd} (from = đầu ngày, to = cuối ngày) và ISO-8601.
     */
    private LocalDateTime parseDateTime(String raw, boolean endOfDay, String name) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String value = raw.trim();
        try {
            if (value.length() == 10) {
                LocalDate date = LocalDate.parse(value);
                return endOfDay ? date.atTime(23, 59, 59) : date.atStartOfDay();
            }
            return LocalDateTime.parse(value);
        } catch (DateTimeParseException e) {
            throw new ApiException(400,
                    "Tham số '" + name + "' không hợp lệ. Dùng yyyy-MM-dd, ví dụ 2026-11-21");
        }
    }

    private AdminPostDTO toDto(Post post) {
        User author = post.getAuthor();
        return new AdminPostDTO(
                post.getId(),
                excerpt(post.getContent()),
                author == null ? null : author.getId(),
                author == null ? null : author.getUsername(),
                post.getCreated_at(),
                post.getLike_count(),
                post.getComment_count(),
                post.is_deleted());
    }

    private String excerpt(String content) {
        String normalized = content == null ? "" : content.trim().replaceAll("\\s+", " ");
        if (normalized.length() <= EXCERPT_MAX_LENGTH) {
            return normalized;
        }
        return normalized.substring(0, EXCERPT_MAX_LENGTH) + "…";
    }
}
