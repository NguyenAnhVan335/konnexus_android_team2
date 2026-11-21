package com.meta.junior.dto.admin;

import java.time.LocalDateTime;
import java.util.UUID;

/** Phòng chat kèm số liệu tổng hợp cho trang quản trị. */
public record AdminRoomDTO(
        UUID id,
        String type,
        String title,
        String avatar_url,
        UUID created_by,
        LocalDateTime created_at,
        long member_count,
        long message_count,
        LocalDateTime last_message_at
) {
}
