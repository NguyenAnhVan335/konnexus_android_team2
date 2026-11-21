package com.meta.junior.service;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.meta.junior.dto.chat.message.MessageViewDTO;
import com.meta.junior.entity.Message;
import com.meta.junior.entity.User;
import com.meta.junior.repository.MessageRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.websocket.ChatBroadcaster;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import org.jboss.logging.Logger;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Ghi "tin nhắn hệ thống" của nhóm (thêm/xóa/rời/đổi tên/đổi ảnh) rồi broadcast
 * qua WebSocket với {@code type = "CHAT"} để mọi thành viên thấy ngay.
 *
 * Tin hệ thống có {@code message_type = "SYSTEM"} và {@code user_id} là người
 * thực hiện, nhờ đó không bị tính vào số chưa đọc của chính người đó.
 */
@ApplicationScoped
public class SystemMessageService {

    public static final String TYPE_SYSTEM = "SYSTEM";

    private static final Logger LOG = Logger.getLogger(SystemMessageService.class);

    @Inject
    MessageRepo messageRepo;

    @Inject
    UserRepo userRepo;

    @Inject
    ChatBroadcaster chatBroadcaster;

    @Inject
    ObjectMapper objectMapper;

    /** Lưu tin hệ thống trong transaction hiện tại và gửi realtime tới phòng. */
    @Transactional
    public MessageViewDTO post(UUID conversationId, UUID actorId, String content) {
        if (conversationId == null || content == null || content.isBlank()) {
            return null;
        }
        Message message = new Message();
        message.setConversation_id(conversationId);
        message.setUser_id(actorId);
        message.setContent(content.trim());
        message.setCreated_at(LocalDateTime.now());
        message.setMessage_type(TYPE_SYSTEM);
        messageRepo.persist(message);

        User actor = actorId == null ? null : userRepo.findById(actorId);
        MessageViewDTO dto = new MessageViewDTO();
        dto.id = message.getId();
        dto.conversation_id = conversationId;
        dto.user_id = actorId;
        dto.username = actor == null ? "Hệ thống" : actor.getUsername();
        dto.avatar_url = actor == null ? null : actor.getAvatar_url();
        dto.content = message.getContent();
        dto.created_at = message.getCreated_at();
        dto.message_type = TYPE_SYSTEM;

        broadcast(conversationId, dto);
        return dto;
    }

    private void broadcast(UUID conversationId, MessageViewDTO dto) {
        try {
            ObjectNode node = objectMapper.valueToTree(dto);
            node.put("type", "CHAT");
            chatBroadcaster.broadcast(conversationId,
                    objectMapper.writeValueAsString(node));
        } catch (JsonProcessingException e) {
            LOG.warnf("Không broadcast được tin hệ thống của phòng %s: %s",
                    conversationId, e.getMessage());
        }
    }
}
