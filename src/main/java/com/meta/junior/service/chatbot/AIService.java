package com.meta.junior.service.chatbot;

import io.quarkiverse.langchain4j.RegisterAiService;

/**
 * Lời gọi AI thô tới provider (Groq).
 *
 * <p>Prompt hệ thống không còn gắn cứng bằng {@code @SystemMessage} nữa: admin
 * sửa được prompt trong bảng {@code system_configs} nên {@link ChatbotService}
 * ghép prompt động vào nội dung gửi đi. Cách này đơn giản, không cần chat
 * memory/provider riêng và test được phần ghép prompt.</p>
 */
@RegisterAiService
public interface AIService {

    /** Gửi nội dung (đã gồm prompt hệ thống) và nhận câu trả lời. */
    String chat(String prompt);

    /** Gửi nội dung tóm tắt (đã gồm prompt hệ thống) và nhận câu trả lời. */
    String summarize(String prompt);
}
