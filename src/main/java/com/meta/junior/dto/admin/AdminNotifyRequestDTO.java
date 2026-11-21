package com.meta.junior.dto.admin;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** Body cho POST /api/admin/users/{id}/notify — gửi thông báo riêng cho một người dùng. */
public record AdminNotifyRequestDTO(
        @NotBlank(message = "Nội dung thông báo không được để trống")
        @Size(max = 500, message = "Nội dung thông báo tối đa 500 ký tự")
        String message
) {
}
