package com.meta.junior.dto.admin;

/** Body cho PUT /api/admin/users/{id}/role; giá trị hợp lệ: USER hoặc ADMIN. */
public record UpdateRoleRequestDTO(String role) {
}
