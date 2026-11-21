package com.meta.junior.dto;

import com.meta.junior.common.ReportStatus;
import com.meta.junior.common.ReportTargetType;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Báo cáo vi phạm trả về cho người dùng và trang quản trị.
 * Kèm trích đoạn nội dung/đối tượng bị báo cáo và tên người báo cáo để admin xử lý nhanh.
 */
public record ReportResponseDTO(
        UUID id,
        UUID reporter_id,
        String reporter_username,
        ReportTargetType target_type,
        UUID target_id,
        String target_excerpt,
        String target_owner,
        String reason,
        ReportStatus status,
        UUID handled_by,
        String handled_by_username,
        LocalDateTime handled_at,
        LocalDateTime created_at
) {
}
