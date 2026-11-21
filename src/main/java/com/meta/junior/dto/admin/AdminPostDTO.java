package com.meta.junior.dto.admin;

import java.time.LocalDateTime;
import java.util.UUID;

/** Bài viết trong bảng kiểm duyệt của quản trị viên (gồm cả bài đã xóa mềm). */
public record AdminPostDTO(
        UUID id,
        String content_excerpt,
        UUID author_id,
        String author_username,
        LocalDateTime created_at,
        int reaction_count,
        int comment_count,
        boolean is_deleted
) {
}
