package com.meta.junior.dto.admin;

import java.time.LocalDateTime;

/**
 * Trạng thái chatbot từ {@code GET /api/admin/bot/health}.
 * {@code api_key_configured} chỉ cho biết đã có key, không bao giờ trả giá trị key.
 */
public record BotHealthDTO(
        boolean enabled,
        String model,
        boolean api_key_configured,
        String status,
        String message,
        LocalDateTime checked_at
) {
}
