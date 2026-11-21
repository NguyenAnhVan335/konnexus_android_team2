package com.meta.junior.service.admin;

import com.meta.junior.dto.admin.AdminUserDTO;
import com.meta.junior.dto.admin.AdminUserDetailDTO;
import com.meta.junior.dto.social_media.activity.ActivityLogResponseDTO;
import com.meta.junior.entity.User;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.FriendshipRepo;
import com.meta.junior.repository.MessageRepo;
import com.meta.junior.repository.PostCommentRepo;
import com.meta.junior.repository.PostRepo;
import com.meta.junior.repository.ReportRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.ActivityLogService;
import com.meta.junior.service.NotificationService;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;

import java.util.List;
import java.util.UUID;

/**
 * Chi tiết người dùng cho trang quản trị (P10).
 *
 * <p>Mọi số liệu đếm trực tiếp trong DB bằng COUNT nên màn hình nhẹ kể cả khi
 * người dùng có nhiều bài viết/tin nhắn. Hoạt động gần nhất lấy từ
 * {@link ActivityLogService} (tối đa 5 dòng).</p>
 */
@ApplicationScoped
public class AdminUserDetailService {

    /** Số hoạt động gần nhất hiển thị trên trang chi tiết. */
    private static final int RECENT_ACTIVITY_LIMIT = 5;

    @Inject
    UserRepo userRepo;

    @Inject
    PostRepo postRepo;

    @Inject
    PostCommentRepo postCommentRepo;

    @Inject
    MessageRepo messageRepo;

    @Inject
    FriendshipRepo friendshipRepo;

    @Inject
    ReportRepo reportRepo;

    @Inject
    ActivityLogService activityLogService;

    @Inject
    NotificationService notificationService;

    @Inject
    AdminAuditService adminAuditService;

    /** Hồ sơ + thống kê + 5 hoạt động gần nhất của một người dùng. */
    @Transactional
    public AdminUserDetailDTO getDetail(UUID userId) {
        User user = requireUser(userId);

        AdminUserDetailDTO.Stats stats = new AdminUserDetailDTO.Stats(
                postRepo.count("author.id = ?1 and isDeleted = false", userId),
                postCommentRepo.count("author.id = ?1 and isDeleted = false", userId),
                messageRepo.count("user_id = ?1", userId),
                friendshipRepo.countFriends(userId),
                reportRepo.countReportsAgainstUser(userId)
                        + reportRepo.countReportsOnUserPosts(userId)
                        + reportRepo.countReportsOnUserComments(userId),
                reportRepo.countReportsByReporter(userId),
                user.getLast_seen(),
                user.getCreated_at());

        List<ActivityLogResponseDTO> logs =
                activityLogService.getRecentActivities(userId, RECENT_ACTIVITY_LIMIT);
        List<AdminUserDetailDTO.ActivityItem> activities = logs.stream()
                .map(log -> new AdminUserDetailDTO.ActivityItem(
                        log.getAction_type() == null ? null : log.getAction_type().name(),
                        log.getTarget_preview(),
                        log.getCreated_at()))
                .toList();

        return new AdminUserDetailDTO(AdminUserDTO.from(user), stats, activities);
    }

    /** Gửi thông báo SYSTEM riêng cho một người dùng và ghi audit. */
    @Transactional
    public void notifyUser(UUID adminId, UUID userId, String message) {
        User user = requireUser(userId);
        notificationService.notifySystem(userId, adminId, message, null, null);
        adminAuditService.log(adminId, "NOTIFY_USER", "USER", userId.toString(),
                "Gửi thông báo riêng tới " + user.getUsername() + ": " + message);
    }

    private User requireUser(UUID userId) {
        if (userId == null) {
            throw new ApiException(400, "Thiếu id người dùng");
        }
        User user = userRepo.findById(userId);
        if (user == null) {
            throw new ApiException(404, "Không tìm thấy người dùng");
        }
        return user;
    }
}
