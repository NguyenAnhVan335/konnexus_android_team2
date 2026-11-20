package com.meta.junior.service;


import com.meta.junior.common.BotConstants;
import com.meta.junior.dto.chat.message.MessageResponseDTO;
import com.meta.junior.dto.chat.message.MessageViewDTO;
import com.meta.junior.entity.Message;
import com.meta.junior.entity.User;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.MessageRepo;
import com.meta.junior.repository.ParticipantRepo;
import com.meta.junior.repository.UserRepo;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;


@ApplicationScoped
public class MessageService {

    /** ID cố định của chatbot "Charles" trong bảng users (dùng để gửi tin nhắn thay bot). */
    public static final UUID CHARLES_BOT_ID = BotConstants.CHARLES_BOT_ID;

    @Inject
    ParticipantRepo participantRepo;

    @Inject
    MessageRepo messageRepo;

    @Inject
    UserRepo userRepo;

    //Get all messages in group
    public List<MessageViewDTO> getMessages(UUID conversation_id, UUID user_id, int page, int size){

        //Check: user is a member in this conversation?
        requireMember(conversation_id, user_id);

        // Giữ thứ tự cũ: tin mới nhất trước (FE tự đảo lại khi hiển thị).
        List<Message> messages = messageRepo.find(
                        "conversation_id = ?1 order by created_at desc",
                        conversation_id
                )
                .page(page, size)
                .list();

        return toViews(messages);
    }

    /**
     * Lưu tin nhắn mới và trả DTO kèm tên/ảnh người gửi.
     * Người gửi (trừ bot) được cập nhật last_read_at = thời điểm gửi.
     */
    @Transactional
    public MessageViewDTO sendMessage(UUID user_id, UUID conversation_id, String content, String attachment_url){
        if (conversation_id == null) {
            throw new ApiException(400, "Thiếu conversation_id");
        }
        boolean isBot = CHARLES_BOT_ID.equals(user_id);
        if (!isBot && !participantRepo.isMember(conversation_id, user_id)) {
            throw new ApiException(403, "Bạn không thể gửi tin nhắn vào phòng này");
        }

        Message msg = new Message();
        msg.setConversation_id(conversation_id);
        msg.setUser_id(user_id);
        msg.setContent(content);
        msg.setAttachment_url(attachment_url);
        msg.setCreated_at(LocalDateTime.now());

        messageRepo.persist(msg);

        // Tin nhắn của chính mình không tính là chưa đọc -> dời mốc đã đọc.
        if (!isBot) {
            participantRepo.touchLastRead(conversation_id, user_id, msg.getCreated_at());
        }

        User sender = isBot ? null : userRepo.findById(user_id);
        return MessageViewDTO.from(msg, sender);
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

    /** Bản có kiểm tra quyền cho endpoint GET /api/messages/recent/{id}. */
    @Transactional
    public List<MessageResponseDTO> getRecentMessages(UUID conversationId, UUID viewerId) {
        requireMember(conversationId, viewerId);
        return getRecentMessages(conversationId);
    }

    /** Ném 403 nếu người dùng không phải thành viên hội thoại. */
    public void requireMember(UUID conversationId, UUID userId) {
        if (!participantRepo.isMember(conversationId, userId)) {
            throw new ApiException(403, "Bạn không có quyền xem tin nhắn của phòng này");
        }
    }

    /** Nạp tên/ảnh người gửi bằng MỘT query theo danh sách user_id (tránh N+1). */
    private List<MessageViewDTO> toViews(List<Message> messages) {
        if (messages == null || messages.isEmpty()) {
            return List.of();
        }
        Set<UUID> senderIds = messages.stream()
                .map(Message::getUser_id)
                .filter(Objects::nonNull)
                .collect(Collectors.toSet());
        Map<UUID, User> users = loadUsers(senderIds);
        List<MessageViewDTO> views = new ArrayList<>(messages.size());
        for (Message message : messages) {
            views.add(MessageViewDTO.from(message, users.get(message.getUser_id())));
        }
        return views;
    }

    private Map<UUID, User> loadUsers(Collection<UUID> ids) {
        if (ids == null || ids.isEmpty()) {
            return Map.of();
        }
        return userRepo.find("id in ?1", ids)
                .list()
                .stream()
                .collect(Collectors.toMap(User::getId, user -> user));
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
     * Dùng GROUP BY ngay trong DB để không kéo toàn bộ tin nhắn về RAM.
     */
    public Map<LocalDate, Long> countMessagesByDay(int days) {
        LocalDate firstDay = LocalDate.now().minusDays(days - 1L);
        List<Object[]> rows = messageRepo.getEntityManager()
                .createQuery(
                        "select cast(m.created_at as date), count(m) from Message m "
                                + "where m.created_at >= :since "
                                + "group by cast(m.created_at as date)",
                        Object[].class)
                .setParameter("since", firstDay.atStartOfDay())
                .getResultList();

        Map<LocalDate, Long> byDay = new HashMap<>();
        for (Object[] row : rows) {
            LocalDate day = toLocalDate(row[0]);
            if (day != null) {
                byDay.put(day, ((Number) row[1]).longValue());
            }
        }
        return byDay;
    }

    /** H2 có thể trả java.sql.Date, PostgreSQL trả LocalDate -> chuyển đổi an toàn. */
    private LocalDate toLocalDate(Object value) {
        if (value instanceof LocalDate localDate) {
            return localDate;
        }
        if (value instanceof java.sql.Date sqlDate) {
            return sqlDate.toLocalDate();
        }
        if (value instanceof java.util.Date date) {
            return date.toInstant().atZone(ZoneId.systemDefault()).toLocalDate();
        }
        return null;
    }
}
