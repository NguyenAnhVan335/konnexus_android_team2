package com.meta.junior.common;

/**
 * Giá trị mặc định của chatbot Charles.
 *
 * <p>Prompt mặc định trước đây nằm trong annotation {@code @SystemMessage} của
 * {@code AIService}. Khi chuyển sang prompt động (admin sửa được) các giá trị
 * này được giữ ở đây để cả {@code SystemConfigService} và màn "Cấu hình
 * Charles" dùng chung một nguồn.</p>
 */
public final class BotConfigDefaults {

    /** Prompt hệ thống mặc định cho câu trả lời thường. */
    public static final String DEFAULT_SYSTEM_PROMPT = String.join("\n",
            "Bạn là Charles, một trợ lý AI thông minh, vui vẻ và thân thiện được tích hợp trong ứng dụng chat Konnexus.",
            "Nhiệm vụ của bạn là trả lời các câu hỏi của thành viên trong nhóm một cách ngắn gọn, súc tích (khoảng 2-3 câu), tránh dài dòng.",
            "Hãy xưng hô là 'Charles' và gọi người dùng là 'bạn'. Hãy trả lời bằng ngôn ngữ mà người dùng sử dụng (ưu tiên Tiếng Việt).");

    /** Prompt tóm tắt cuộc trò chuyện (không thay đổi khi admin sửa prompt chung). */
    public static final String SUMMARY_INSTRUCTION = String.join("\n",
            "Nhiệm vụ của bạn là tóm tắt lại cuộc trò chuyện theo cách tự nhiên và giống cách một người thật kể lại.",
            "Yêu cầu:",
            "- Chỉ tóm tắt trong 2-3 câu ngắn.",
            "- Ưu tiên các ý quan trọng nhất.",
            "- Không kể lan man.",
            "- Không mở đầu kiểu \"Có vẻ như\", \"Chúng ta đã\", \"Tôi nhớ là\".",
            "- Không thêm cảm xúc hoặc suy diễn không cần thiết.",
            "- Không dùng bullet point hay đánh số.",
            "- Giọng văn tự nhiên, ngắn gọn như tin nhắn chat.",
            "Hãy trả lời bằng ngôn ngữ mà người dùng sử dụng (ưu tiên Tiếng Việt).");

    /** Model mặc định khi chưa cấu hình (khớp quarkus.langchain4j.openai.chat-model.model-name). */
    public static final String DEFAULT_MODEL = "openai/gpt-oss-120b";

    /** Số lượt trả lời tối đa mỗi người dùng mỗi giờ; 0 = không giới hạn. */
    public static final int DEFAULT_MAX_REPLIES_PER_HOUR = 20;

    /** Độ dài tối đa của prompt hệ thống admin được lưu. */
    public static final int MAX_SYSTEM_PROMPT_LENGTH = 4000;

    /** Độ dài tối đa của tên model admin được lưu. */
    public static final int MAX_MODEL_LENGTH = 100;

    private BotConfigDefaults() {
    }
}
