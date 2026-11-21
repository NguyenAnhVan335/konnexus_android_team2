package com.meta.junior.dto;

import java.time.LocalDateTime;
import java.util.UUID;

/** Một người dùng nằm trong danh sách chặn của người xem (GET /api/blocks). */
public class BlockedUserDTO {
    public UUID id;
    public String username;
    public String avatar_url;
    public LocalDateTime created_at;

    public BlockedUserDTO(UUID id, String username, String avatarUrl, LocalDateTime createdAt) {
        this.id = id;
        this.username = username;
        this.avatar_url = avatarUrl;
        this.created_at = createdAt;
    }
}
