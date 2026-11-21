package com.meta.junior.dto.admin;

import com.meta.junior.entity.User;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Thông tin người dùng cho bảng quản trị.
 * is_banned dùng boolean thay vì Boolean để FE không phải xử lý null.
 */
public record AdminUserDTO(
        UUID id,
        String username,
        String email,
        String avatar_url,
        String role,
        boolean is_online,
        boolean is_active,
        boolean is_banned,
        LocalDateTime created_at,
        LocalDateTime last_seen
) {

    /** Chuyển entity sang DTO; bản ghi cũ chưa có is_banned được coi là chưa bị khóa. */
    public static AdminUserDTO from(User user) {
        if (user == null) {
            return null;
        }
        return new AdminUserDTO(
                user.getId(),
                user.getUsername(),
                user.getEmail(),
                user.getAvatar_url(),
                user.getRole() == null ? null : user.getRole().name(),
                user.is_online(),
                user.is_active(),
                Boolean.TRUE.equals(user.getIs_banned()),
                user.getCreated_at(),
                user.getLast_seen());
    }
}
