package com.meta.junior.dto.admin;

import java.time.LocalDateTime;
import java.util.UUID;

/** Một dòng nhật ký thao tác quản trị; admin_username tiện hiển thị trên FE. */
public record AdminAuditLogDTO(
        UUID id,
        UUID admin_id,
        String admin_username,
        String action,
        String target_type,
        String target_id,
        String detail,
        LocalDateTime created_at
) {
}
