package com.meta.junior.dto.admin;

import com.meta.junior.common.ReportStatus;

/**
 * Body cho PUT /api/admin/reports/{id}.
 * action chỉ nhận DELETE_TARGET, BAN_USER hoặc NONE (mặc định NONE).
 */
public record AdminReportUpdateDTO(
        ReportStatus status,
        String action
) {
}
