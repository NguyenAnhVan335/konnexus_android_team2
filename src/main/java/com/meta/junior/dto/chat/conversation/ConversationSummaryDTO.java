package com.meta.junior.dto.chat.conversation;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Một dòng trong danh sách hội thoại của người dùng.
 *
 * Với chat DIRECT, {@code title}/{@code avatar_url} được tính theo NGƯỜI KIA
 * (phụ thuộc người xem) và {@code other_user_*} chỉ có giá trị ở chat DIRECT.
 */
public class ConversationSummaryDTO {

    public UUID id;
    public String conversation_type;
    public String title;
    public String avatar_url;
    public LocalDateTime created_at;

    /** Chỉ chat DIRECT: thông tin người còn lại trong cuộc trò chuyện. */
    public UUID other_user_id;
    public Boolean other_user_online;
    public LocalDateTime other_user_last_seen;

    public String last_message;
    public LocalDateTime last_message_at;
    public UUID last_message_sender_id;

    /** Số tin nhắn của người khác chưa đọc (theo last_read_at của người xem). */
    public long unread_count;

    public long member_count;
}
