package com.meta.junior.service;
import com.meta.junior.entity.Message;
import com.meta.junior.entity.MessageRead;
import com.meta.junior.repository.MessageReadRepo;
import com.meta.junior.repository.MessageRepo;
import com.meta.junior.repository.ParticipantRepo;
import com.meta.junior.repository.UserRepo;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;

import java.time.LocalDateTime;
import java.util.UUID;

@ApplicationScoped
public class MessageReadService {

    @Inject
    MessageReadRepo messageReadRepo;

    @Inject
    MessageRepo messageRepo;

    @Inject
    ParticipantRepo participantRepo;

    @Inject
    UserRepo userRepo;

    /**
     * Đánh dấu một tin nhắn đã đọc.
     * - Không chèn trùng bản ghi (message_id, user_id) — trước đây mỗi lần READ
     *   lại insert thêm một dòng.
     * - Đồng thời dời last_read_at của thành viên để unread_count trong danh
     *   sách hội thoại chính xác.
     */
    @Transactional
    public void markAsRead(UUID messageId, UUID userId) {
        if (messageId == null || userId == null) {
            return;
        }
        Message message = messageRepo.findById(messageId);
        if (message == null || userRepo.findById(userId) == null) {
            return;
        }

        long existing = messageReadRepo.count("message_id = ?1 and user_id = ?2", messageId, userId);
        if (existing == 0) {
            MessageRead messageRead = new MessageRead();
            messageRead.setUser_id(userId);
            messageRead.setMessage_id(messageId);
            messageRead.setRead_at(LocalDateTime.now());
            messageReadRepo.persist(messageRead);
        }

        if (participantRepo.isMember(message.getConversation_id(), userId)) {
            participantRepo.touchLastRead(message.getConversation_id(), userId, LocalDateTime.now());
        }
    }
}

