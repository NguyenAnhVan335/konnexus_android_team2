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

    /** Độ dài tối đa của phần trích dẫn tin được trả lời. */
    public static final int REPLY_SNIPPET_LENGTH = 80;

    public UUID id;
    public UUID conversation_id;
    public UUID user_id;
    public String username;
    public String avatar_url;
    public String content;
    public String attachment_url;
    public LocalDateTime created_at;

    /** null/"TEXT" = tin thường, "SYSTEM" = thông báo hệ thống của nhóm. */
    public String message_type;

    /** Thời điểm sửa gần nhất; null nếu chưa sửa. */
    public LocalDateTime edited_at;

    /** true khi tin đã bị thu hồi (nội dung/ảnh đã xoá). */
    public Boolean is_recalled;

    /** Bản trích dẫn của tin được trả lời; null nếu không phải tin trả lời. */
    public ReplyReference reply_to;

    /** Thông tin tối thiểu để hiện khung trích dẫn. */
    public static class ReplyReference {
        public UUID id;
        public String username;
        public String snippet;

        public ReplyReference(UUID id, String username, String snippet) {
            this.id = id;
            this.username = username;
            this.snippet = snippet;
        }
    }

    public static MessageViewDTO from(Message message, User sender) {
        return from(message, sender, null, null);
    }

    /**
     * Dựng DTO kèm thông tin người gửi và tin được trả lời (nếu có).
     * {@code reply}/{@code replySender} có thể null.
     */
    public static MessageViewDTO from(Message message, User sender, Message reply, User replySender) {
        MessageViewDTO dto = new MessageViewDTO();
        dto.id = message.getId();
        dto.conversation_id = message.getConversation_id();
        dto.user_id = message.getUser_id();
        dto.content = message.getContent();
        dto.attachment_url = message.getAttachment_url();
        dto.created_at = message.getCreated_at();
        dto.message_type = message.getMessage_type();
        dto.edited_at = message.getEdited_at();
        dto.is_recalled = Boolean.TRUE.equals(message.getIs_recalled());

        boolean isBot = BotConstants.CHARLES_BOT_ID.equals(message.getUser_id());
        if (sender == null || isBot) {
            dto.username = BotConstants.CHARLES_BOT_NAME;
        } else {
            dto.username = sender.getUsername();
            dto.avatar_url = sender.getAvatar_url();
        }

        if (reply != null) {
            dto.reply_to = new ReplyReference(
                    reply.getId(),
                    replyUsername(reply, replySender),
                    replySnippet(reply));
        }
        return dto;
    }

    private static String replyUsername(Message reply, User replySender) {
        if (BotConstants.CHARLES_BOT_ID.equals(reply.getUser_id())) {
            return BotConstants.CHARLES_BOT_NAME;
        }
        if (replySender == null || replySender.getUsername() == null) {
            return "Thành viên";
        }
        return replySender.getUsername();
    }

    /** Nội dung trích dẫn tối đa 80 ký tự, thay thế ảnh/tin thu hồi bằng nhãn. */
    private static String replySnippet(Message reply) {
        if (Boolean.TRUE.equals(reply.getIs_recalled())) {
            return "Tin nhắn đã thu hồi";
        }
        String content = reply.getContent();
        if (content == null || content.isBlank()) {
            if (reply.getAttachment_url() != null && !reply.getAttachment_url().isBlank()) {
                return "[Hình ảnh]";
            }
            return "";
        }
        String trimmed = content.trim();
        if (trimmed.length() <= REPLY_SNIPPET_LENGTH) {
            return trimmed;
        }
        return trimmed.substring(0, REPLY_SNIPPET_LENGTH) + "…";
    }
}

