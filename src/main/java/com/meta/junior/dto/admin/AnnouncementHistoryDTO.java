package com.meta.junior.dto.admin;

import java.time.LocalDateTime;

/** Một dòng lịch sử thông báo hệ thống (kèm username admin gửi). */
public record AnnouncementHistoryDTO(
        java.util.UUID id,
        java.util.UUID admin_id,
        String admin_username,
        String message,
        int recipients,
        LocalDateTime created_at
) {
}
