package com.meta.junior.dto.admin;

import java.time.LocalDateTime;
import java.util.List;

/**
 * Chi tiết một người dùng cho trang quản trị:
 * hồ sơ + số liệu tổng hợp + hoạt động gần nhất.
 */
public record AdminUserDetailDTO(
        AdminUserDTO profile,
        Stats stats,
        List<ActivityItem> recent_activities
) {

    /** Số liệu tổng hợp của người dùng; ngày tạo/lần online lấy từ hồ sơ. */
    public record Stats(
            long posts,
            long comments,
            long messages,
            long friends,
            long reports_received,
            long reports_sent,
            LocalDateTime last_seen,
            LocalDateTime created_at
    ) {
    }

    /** Một hoạt động gần nhất (rút gọn từ ActivityLogResponseDTO). */
    public record ActivityItem(
            String action_type,
            String target_preview,
            LocalDateTime created_at
    ) {
    }
}
