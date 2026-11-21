package com.meta.junior.dto.chat.conversation;

/**
 * Cài đặt riêng của người dùng cho một hội thoại (tắt thông báo / ghim).
 * Field null nghĩa là giữ nguyên giá trị hiện tại.
 */
public class ConversationSettingsDTO {
    public Boolean muted;
    public Boolean pinned;
}
