package com.meta.junior.dto.chat.message;

import com.meta.junior.common.BotConstants;
import com.meta.junior.entity.Message;
import com.meta.junior.entity.User;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Tin nhắn trả về cho FE (REST + WebSocket).
 *
 * Kèm tên/ảnh người gửi để client không phải gọi thêm API; tin của chatbot
 * (hoặc user không còn tồn tại) hiển thị tên "Charles".
 */
public class MessageViewDTO {

    public UUID id;
    public UUID conversation_id;
    public UUID user_id;
    public String username;
    public String avatar_url;
    public String content;
    public String attachment_url;
    public LocalDateTime created_at;

    public static MessageViewDTO from(Message message, User sender) {
        MessageViewDTO dto = new MessageViewDTO();
        dto.id = message.getId();
        dto.conversation_id = message.getConversation_id();
        dto.user_id = message.getUser_id();
        dto.content = message.getContent();
        dto.attachment_url = message.getAttachment_url();
        dto.created_at = message.getCreated_at();

        boolean isBot = BotConstants.CHARLES_BOT_ID.equals(message.getUser_id());
        if (sender == null || isBot) {
            dto.username = BotConstants.CHARLES_BOT_NAME;
        } else {
            dto.username = sender.getUsername();
            dto.avatar_url = sender.getAvatar_url();
        }
        return dto;
    }
}
