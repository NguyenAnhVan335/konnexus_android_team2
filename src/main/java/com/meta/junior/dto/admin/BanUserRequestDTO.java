package com.meta.junior.dto.admin;

/** Body cho PUT /api/admin/users/{id}/ban; bắt buộc có trường banned. */
public record BanUserRequestDTO(Boolean banned) {
}
