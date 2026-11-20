package com.meta.junior.service;


import com.meta.junior.common.BotConstants;
import com.meta.junior.dto.chat.message.MessageResponseDTO;
import com.meta.junior.entity.Message;
import com.meta.junior.repository.MessageRepo;
import com.meta.junior.repository.ParticipantRepo;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import jakarta.ws.rs.WebApplicationException;
import jakarta.ws.rs.core.Response;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;


@ApplicationScoped
public class MessageService {

    /** ID cố định của chatbot "Charles" trong bảng users (dùng để gửi tin nhắn thay bot). */
    public static final UUID CHARLES_BOT_ID = BotConstants.CHARLES_BOT_ID;

    @Inject
    ParticipantRepo paticipantRepo;

    @Inject
    MessageRepo messageRepo;

    //Get all messages in group
    public List<Message> getMessages(UUID conversation_id, UUID user_id, int page, int size){

        //Check: user is a member in this conversation?
        long count = paticipantRepo.count("conversation_id = ?1 and user_id = ?2", conversation_id, user_id);

        if(count==0)
            throw new WebApplicationException("Bạn không có quyền xem tin nhắn của phòng này", Response.Status.FORBIDDEN);

        return messageRepo.find(
                        "conversation_id = ?1 order by created_at desc",
                        conversation_id
                )
                .page(page, size)
                .list();
    }

    @Transactional
    public Message sendMessage(UUID user_id, UUID conversation_id, String content, String attachment_url){
        if(!user_id.equals(CHARLES_BOT_ID)){
            long count = paticipantRepo.count("conversation_id = ?1 and user_id = ?2", conversation_id, user_id);
            if (count == 0) {
                throw new WebApplicationException("Bạn không thể gửi tin nhắn vào phòng này", Response.Status.FORBIDDEN);
            }
        }
        Message msg = new Message();
        msg.setConversation_id(conversation_id);
        msg.setUser_id(user_id);
        msg.setContent(content);
        msg.setAttachment_url(attachment_url);
        msg.setCreated_at(LocalDateTime.now());

        messageRepo.persist(msg);

        return msg;
    }

    // Lấy 20 tin nhắn MỚI nhất trong phòng, rồi đảo lại để trả về theo thứ tự thời gian.
    @Transactional
    public List<MessageResponseDTO> getRecentMessages(UUID conversationId) {
        // Constructor MessageResponseDTO(username, content): thứ tự select phải là
        // tên người gửi TRƯỚC rồi mới tới nội dung.
        // LEFT JOIN + CASE: user không tồn tại (hoặc chính bot) hiển thị tên "Charles"
        // thay vì bị loại khỏi kết quả như INNER JOIN trước đây.
        String query = "SELECT new com.meta.junior.dto.chat.message.MessageResponseDTO("
                + "CASE WHEN u.id = :botId OR u.id IS NULL THEN :botName ELSE u.username END, "
                + "m.content) "
                + "FROM Message m "
                + "LEFT JOIN User u ON m.user_id = u.id "
                + "WHERE m.conversation_id = ?1 AND m.attachment_url IS NULL "
                + "ORDER BY m.created_at DESC";

        List<MessageResponseDTO> latest = messageRepo.getEntityManager()
                .createQuery(query, MessageResponseDTO.class)
                .setParameter(1, conversationId)
                .setParameter("botId", BotConstants.CHARLES_BOT_ID)
                .setParameter("botName", BotConstants.CHARLES_BOT_NAME)
                .setMaxResults(20)
                .getResultList();

        Collections.reverse(latest);
        return latest;
    }

    public long countMessagesToday() {
        LocalDate today = LocalDate.now();

        LocalDateTime start = today.atStartOfDay();
        LocalDateTime end = today.atTime(LocalTime.MAX);
        return messageRepo.count("created_at BETWEEN ?1 AND ?2", start, end);
    }

    /** Tổng số tin nhắn đã gửi (mọi thời điểm). */
    public long countAllMessages() {
        return messageRepo.count();
    }

    /**
     * Đếm số tin nhắn theo từng ngày trong {@code days} ngày gần nhất (bao gồm hôm nay).
     * Dữ liệu thật từ bảng messages, KHÔNG dùng số giả lập cho biểu đồ dashboard.
     */
    public Map<LocalDate, Long> countMessagesByDay(int days) {
        LocalDate firstDay = LocalDate.now().minusDays(days - 1L);
        List<LocalDateTime> createdAtList = messageRepo.getEntityManager()
                .createQuery(
                        "select m.created_at from Message m where m.created_at >= :since",
                        LocalDateTime.class)
                .setParameter("since", firstDay.atStartOfDay())
                .getResultList();

        return createdAtList.stream()
                .collect(Collectors.groupingBy(
                        LocalDateTime::toLocalDate,
                        Collectors.counting()));
    }
}
