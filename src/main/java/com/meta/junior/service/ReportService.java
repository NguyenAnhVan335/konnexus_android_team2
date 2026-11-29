package com.meta.junior.service;

import com.meta.junior.common.ApiResponse;
import com.meta.junior.common.ReportStatus;
import com.meta.junior.common.ReportTargetType;
import com.meta.junior.dto.PageResponseDTO;
import com.meta.junior.dto.ReportRequestDTO;
import com.meta.junior.dto.ReportResponseDTO;
import com.meta.junior.entity.Post;
import com.meta.junior.entity.PostComment;
import com.meta.junior.entity.Report;
import com.meta.junior.entity.User;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.PostCommentRepo;
import com.meta.junior.repository.PostRepo;
import com.meta.junior.repository.ReportRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.admin.AdminAuditService;
import io.quarkus.hibernate.orm.panache.PanacheQuery;
import io.quarkus.panache.common.Page;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import jakarta.ws.rs.core.Response;

import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Báo cáo vi phạm: người dùng gửi báo cáo, quản trị viên xử lý.
 * Trạng thái: PENDING -> RESOLVED | DISMISSED; kèm hành động xóa đối tượng/khóa tài khoản.
 */
@ApplicationScoped
public class ReportService {

    /** Độ dài trích đoạn nội dung bị báo cáo. */
    private static final int EXCERPT_MAX_LENGTH = 160;

    /** Độ dài tối đa của lý do báo cáo. */
    private static final int REASON_MAX_LENGTH = 500;

    private static final String ACTION_DELETE_TARGET = "DELETE_TARGET";
    private static final String ACTION_BAN_USER = "BAN_USER";
    private static final String ACTION_NONE = "NONE";

    private static final Set<String> ALLOWED_ACTIONS =
            Set.of(ACTION_DELETE_TARGET, ACTION_BAN_USER, ACTION_NONE);

    @Inject
    ReportRepo reportRepo;

    @Inject
    PostRepo postRepo;

    @Inject
    PostCommentRepo commentRepo;

    @Inject
    UserRepo userRepo;

    @Inject
    NotificationService notificationService;

    @Inject
    HashtagService hashtagService;

    @Inject
    AdminAuditService adminAuditService;

    @Inject
    UserService userService;

    /** Thông tin mô tả đối tượng bị báo cáo (dùng cho danh sách admin). */
    private record TargetInfo(UUID ownerId, String ownerUsername, String excerpt, boolean active) {
    }

    /** Người dùng gửi báo cáo mới; chặn tự báo cáo mình và báo cáo trùng còn PENDING. */
    @Transactional
    public ReportResponseDTO createReport(UUID reporterId, ReportRequestDTO request) {
        if (reporterId == null) {
            throw new ApiException(401, "Bạn cần đăng nhập để gửi báo cáo");
        }
        if (request == null || request.target_type() == null || request.target_id() == null) {
            throw new ApiException(400, "Thiếu thông tin báo cáo");
        }
        String reason = normalizeReason(request.reason());
        TargetInfo target = resolveTarget(request.target_type(), request.target_id());
        if (target == null || !target.active()) {
            throw new ApiException(404, "Đối tượng bị báo cáo không tồn tại");
        }
        if (reporterId.equals(target.ownerId())) {
            throw new ApiException(400, "Bạn không thể báo cáo chính mình");
        }
        if (reportRepo.existsPending(reporterId, request.target_type(), request.target_id())) {
            throw new ApiException(409, "Bạn đã báo cáo đối tượng này và báo cáo đang chờ xử lý");
        }

        Report report = new Report();
        report.setReporter_id(reporterId);
        report.setTarget_type(request.target_type());
        report.setTarget_id(request.target_id());
        report.setReason(reason);
        report.setStatus(ReportStatus.PENDING);
        report.setCreated_at(LocalDateTime.now());
        reportRepo.persist(report);

        return toDto(report);
    }

    /** Danh sách báo cáo cho admin; status null/blank = tất cả. */
    @Transactional
    public PageResponseDTO<ReportResponseDTO> getReports(String status, int page, int size) {
        return getReports(status, null, page, size);
    }

    /**
     * Danh sách báo cáo cho admin có lọc thêm loại đối tượng bị báo cáo
     * (P10). {@code targetType} null/blank/"all" = không lọc.
     */
    @Transactional
    public PageResponseDTO<ReportResponseDTO> getReports(String status, String targetType, int page, int size) {
        int safePage = Math.max(0, page);
        int safeSize = size <= 0 ? 20 : Math.min(size, 100);
        ReportStatus filter = parseStatusFilter(status);
        ReportTargetType targetFilter = parseTargetTypeFilter(targetType);

        PanacheQuery<Report> query = reportRepo.findForAdmin(
                filter, targetFilter, Page.of(safePage, safeSize));
        long total = query.count();
        List<Report> reports = query.list();

        // Nạp tên người báo cáo + người xử lý theo lô để tránh N+1.
        Set<UUID> userIds = new HashSet<>();
        for (Report report : reports) {
            if (report.getReporter_id() != null) {
                userIds.add(report.getReporter_id());
            }
            if (report.getHandled_by() != null) {
                userIds.add(report.getHandled_by());
            }
        }
        Map<UUID, String> usernames = new HashMap<>();
        if (!userIds.isEmpty()) {
            for (User user : userRepo.find("id in ?1", userIds).list()) {
                usernames.put(user.getId(), user.getUsername());
            }
        }

        List<ReportResponseDTO> items = reports.stream()
                .map(report -> toDto(report, usernames))
                .toList();
        int totalPages = total == 0 ? 0 : (int) ((total + safeSize - 1) / safeSize);
        return PageResponseDTO.of(items, safePage, safeSize, total, totalPages);
    }

    /**
     * Admin xử lý báo cáo: cập nhật trạng thái và (tùy chọn) xóa đối tượng/khóa tài khoản.
     * Ghi audit cho mọi lần xử lý.
     */
    @Transactional
    public ReportResponseDTO handleReport(UUID adminId, UUID reportId, ReportStatus status, String action) {
        Report report = reportRepo.findByIdOptional(reportId)
                .orElseThrow(() -> new ApiException(404, "Không tìm thấy báo cáo"));
        if (status == null || status == ReportStatus.PENDING) {
            throw new ApiException(400, "Trạng thái xử lý phải là RESOLVED hoặc DISMISSED");
        }
        String normalizedAction = normalizeAction(action);
        if (!ACTION_NONE.equals(normalizedAction) && status != ReportStatus.RESOLVED) {
            throw new ApiException(400, "Chỉ áp dụng hành động khi trạng thái là RESOLVED");
        }

        if (ACTION_DELETE_TARGET.equals(normalizedAction)) {
            applyDeleteTarget(adminId, report);
        } else if (ACTION_BAN_USER.equals(normalizedAction)) {
            applyBanUser(adminId, report);
        }

        report.setStatus(status);
        report.setHandled_by(adminId);
        report.setHandled_at(LocalDateTime.now());
        adminAuditService.log(adminId,
                status == ReportStatus.RESOLVED ? "RESOLVE_REPORT" : "DISMISS_REPORT",
                "REPORT",
                report.getId().toString(),
                "Xử lý báo cáo " + report.getTarget_type() + " " + report.getTarget_id()
                        + " - hành động " + normalizedAction);
        return toDto(report);
    }

    /** Xóa mềm bài viết/bình luận bị báo cáo và thông báo cho tác giả. */
    private void applyDeleteTarget(UUID adminId, Report report) {
        switch (report.getTarget_type()) {
            case POST -> {
                Post post = postRepo.findByIdIncludingDeleted(report.getTarget_id())
                        .orElseThrow(() -> new ApiException(404, "Bài viết bị báo cáo không tồn tại"));
                if (!post.is_deleted()) {
                    post.set_deleted(true);
                    // Đồng bộ với xóa mềm ở AdminPostService: gỡ liên kết hashtag.
                    hashtagService.removePostHashtags(post.getId());
                    User author = post.getAuthor();
                    if (author != null) {
                        notificationService.notifySystem(author.getId(), adminId,
                                "Bài viết của bạn đã bị gỡ do vi phạm quy định cộng đồng.",
                                post.getId(), null);
                    }
                }
            }
            case COMMENT -> {
                PostComment comment = commentRepo.findByIdIncludingDeleted(report.getTarget_id())
                        .orElseThrow(() -> new ApiException(404, "Bình luận bị báo cáo không tồn tại"));
                if (!comment.isDeleted()) {
                    comment.setDeleted(true);
                    comment.setContent("Bình luận đã bị xóa do vi phạm quy định.");
                    // Giữ số đếm bình luận của bài viết khớp dữ liệu thực tế.
                    Post parentPost = comment.getPost();
                    if (parentPost != null) {
                        parentPost.setComment_count(Math.max(0, parentPost.getComment_count() - 1));
                    }
                    User author = comment.getAuthor();
                    if (author != null) {
                        UUID postId = comment.getPost() == null ? null : comment.getPost().getId();
                        notificationService.notifySystem(author.getId(), adminId,
                                "Bình luận của bạn đã bị gỡ do vi phạm quy định cộng đồng.",
                                postId, comment.getId());
                    }
                }
            }
            case USER -> throw new ApiException(400, "Chỉ có thể xóa bài viết hoặc bình luận");
        }
    }

    /** Khóa tài khoản bị báo cáo (hoặc tác giả nội dung bị báo cáo) qua service của P5. */
    private void applyBanUser(UUID adminId, Report report) {
        UUID targetUserId = resolveTargetUserId(report);
        if (targetUserId == null) {
            throw new ApiException(404, "Không xác định được tài khoản cần khóa");
        }
        Response response = userService.setUserBanned(targetUserId, true, adminId);
        if (response.getStatus() >= 400) {
            throw new ApiException(response.getStatus(), extractMessage(response));
        }
        notificationService.notifySystem(targetUserId, adminId,
                "Tài khoản của bạn đã bị khóa do vi phạm quy định cộng đồng.", null, null);
    }

    private UUID resolveTargetUserId(Report report) {
        if (report.getTarget_type() == null) {
            return null;
        }
        return switch (report.getTarget_type()) {
            case USER -> report.getTarget_id();
            case POST -> postRepo.findByIdIncludingDeleted(report.getTarget_id())
                    .map(post -> post.getAuthor() == null ? null : post.getAuthor().getId())
                    .orElse(null);
            case COMMENT -> commentRepo.findByIdIncludingDeleted(report.getTarget_id())
                    .map(comment -> comment.getAuthor() == null ? null : comment.getAuthor().getId())
                    .orElse(null);
        };
    }

    private String extractMessage(Response response) {
        Object entity = response.getEntity();
        if (entity instanceof ApiResponse<?> apiResponse && apiResponse.message() != null) {
            return apiResponse.message();
        }
        return "Không thể khóa tài khoản";
    }

    /** Mô tả đối tượng bị báo cáo; null nếu không tồn tại. */
    private TargetInfo resolveTarget(ReportTargetType type, UUID targetId) {
        if (type == null || targetId == null) {
            return null;
        }
        return switch (type) {
            case POST -> {
                Post post = postRepo.findByIdIncludingDeleted(targetId).orElse(null);
                if (post == null) {
                    yield null;
                }
                User author = post.getAuthor();
                yield new TargetInfo(
                        author == null ? null : author.getId(),
                        author == null ? null : author.getUsername(),
                        excerpt(post.getContent()),
                        !post.is_deleted());
            }
            case COMMENT -> {
                PostComment comment = commentRepo.findByIdIncludingDeleted(targetId).orElse(null);
                if (comment == null) {
                    yield null;
                }
                User author = comment.getAuthor();
                yield new TargetInfo(
                        author == null ? null : author.getId(),
                        author == null ? null : author.getUsername(),
                        excerpt(comment.getContent()),
                        !comment.isDeleted());
            }
            case USER -> {
                User user = userRepo.findById(targetId);
                if (user == null) {
                    yield null;
                }
                yield new TargetInfo(
                        user.getId(),
                        user.getUsername(),
                        "Tài khoản: " + user.getUsername(),
                        true);
            }
        };
    }

    private ReportResponseDTO toDto(Report report) {
        Map<UUID, String> usernames = new HashMap<>();
        if (report.getReporter_id() != null) {
            userRepo.findByIdOptional(report.getReporter_id())
                    .ifPresent(user -> usernames.put(user.getId(), user.getUsername()));
        }
        if (report.getHandled_by() != null) {
            userRepo.findByIdOptional(report.getHandled_by())
                    .ifPresent(user -> usernames.put(user.getId(), user.getUsername()));
        }
        return toDto(report, usernames);
    }

    private ReportResponseDTO toDto(Report report, Map<UUID, String> usernames) {
        TargetInfo target = resolveTarget(report.getTarget_type(), report.getTarget_id());
        return new ReportResponseDTO(
                report.getId(),
                report.getReporter_id(),
                usernames.get(report.getReporter_id()),
                report.getTarget_type(),
                report.getTarget_id(),
                target == null ? "Đối tượng không còn tồn tại" : target.excerpt(),
                target == null ? null : target.ownerUsername(),
                report.getReason(),
                report.getStatus(),
                report.getHandled_by(),
                usernames.get(report.getHandled_by()),
                report.getHandled_at(),
                report.getCreated_at());
    }

    private ReportStatus parseStatusFilter(String status) {
        if (status == null || status.isBlank() || "all".equalsIgnoreCase(status.trim())) {
            return null;
        }
        try {
            return ReportStatus.valueOf(status.trim().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException e) {
            throw new ApiException(400, "Trạng thái báo cáo không hợp lệ (PENDING|RESOLVED|DISMISSED)");
        }
    }

    /** Đọc bộ lọc loại đối tượng (POST|COMMENT|USER); rỗng/all = tất cả. */
    private ReportTargetType parseTargetTypeFilter(String targetType) {
        if (targetType == null || targetType.isBlank() || "all".equalsIgnoreCase(targetType.trim())) {
            return null;
        }
        try {
            return ReportTargetType.valueOf(targetType.trim().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException e) {
            throw new ApiException(400, "Loại đối tượng không hợp lệ (POST|COMMENT|USER)");
        }
    }

    private String normalizeAction(String action) {
        if (action == null || action.isBlank()) {
            return ACTION_NONE;
        }
        String normalized = action.trim().toUpperCase(Locale.ROOT);
        if (!ALLOWED_ACTIONS.contains(normalized)) {
            throw new ApiException(400, "Hành động không hợp lệ (DELETE_TARGET|BAN_USER|NONE)");
        }
        return normalized;
    }

    private String normalizeReason(String reason) {
        String normalized = reason == null ? "" : reason.trim();
        if (normalized.isEmpty()) {
            throw new ApiException(400, "Lý do báo cáo không được để trống");
        }
        if (normalized.length() > REASON_MAX_LENGTH) {
            throw new ApiException(400, "Lý do báo cáo tối đa 500 ký tự");
        }
        return normalized;
    }

    private String excerpt(String content) {
        String normalized = content == null ? "" : content.trim().replaceAll("\\s+", " ");
        if (normalized.length() <= EXCERPT_MAX_LENGTH) {
            return normalized;
        }
        return normalized.substring(0, EXCERPT_MAX_LENGTH) + "…";
    }
}
