package com.meta.junior.dto.admin;

/**
 * Cấu hình chatbot Charles trả cho admin.
 *
 * <p>Các trường {@code default_*} giúp màn hình "Khôi phục mặc định" không phải
 * hard-code prompt/model ở phía client. {@code model_restart_required} = true
 * vì provider LangChain4j đọc model lúc khởi động, đổi model cần restart BE.</p>
 */
public record BotConfigDTO(
        String system_prompt,
        String model,
        int max_replies_per_user_per_hour,
        boolean enabled,
        String default_system_prompt,
        String default_model,
        int default_max_replies_per_user_per_hour,
        boolean model_restart_required
) {
}
