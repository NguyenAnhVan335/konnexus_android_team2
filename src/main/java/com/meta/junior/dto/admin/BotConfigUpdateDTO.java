package com.meta.junior.dto.admin;

/**
 * Body cho PUT /api/admin/bot/config.
 *
 * <p>Cho phép null để giữ nguyên từng trường; giá trị không hợp lệ trả 400.</p>
 */
public record BotConfigUpdateDTO(
        String system_prompt,
        String model,
        Integer max_replies_per_user_per_hour
) {
}
