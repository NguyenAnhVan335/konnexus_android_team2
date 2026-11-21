package com.meta.junior.dto;

import com.meta.junior.common.ReportTargetType;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.UUID;

/**
 * Body cho POST /api/v1/reports.
 * reason bị giới hạn 500 ký tự và service kiểm tra lại để test gọi thẳng vẫn an toàn.
 */
public record ReportRequestDTO(
        @NotNull(message = "Thiếu loại đối tượng bị báo cáo")
        ReportTargetType target_type,

        @NotNull(message = "Thiếu ID đối tượng bị báo cáo")
        UUID target_id,

        @NotBlank(message = "Lý do báo cáo không được để trống")
        @Size(max = 500, message = "Lý do báo cáo tối đa 500 ký tự")
        String reason
) {
}
