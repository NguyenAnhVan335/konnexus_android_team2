package com.meta.junior.service;


import com.meta.junior.common.BotConstants;
import com.meta.junior.common.GroupRole;
import com.meta.junior.dto.chat.message.MessageResponseDTO;
import com.meta.junior.dto.chat.message.MessageViewDTO;
import com.meta.junior.entity.Conversation;
import com.meta.junior.entity.Message;
import com.meta.junior.entity.User;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.ConversationRepo;
import com.meta.junior.repository.MessageRepo;
import com.meta.junior.repository.ParticipantRepo;
import com.meta.junior.repository.UserBlockRepo;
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
import java.util.LinkedHashMap;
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

    @Inject
    ConversationRepo conversationRepo;

    @Inject
    UserBlockRepo userBlockRepo;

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
        return sendMessage(user_id, conversation_id, content, attachment_url, null);
    }

    /**
     * Gửi tin nhắn kèm trả lời (reply_to_id phải thuộc cùng hội thoại).
     */
    @Transactional
    public MessageViewDTO sendMessage(UUID user_id, UUID conversation_id, String content,
                                      String attachment_url, UUID reply_to_id){
        if (conversation_id == null) {
            throw new ApiException(400, "Thiếu conversation_id");
        }
        boolean isBot = CHARLES_BOT_ID.equals(user_id);
        if (!isBot && !participantRepo.isMember(conversation_id, user_id)) {
            throw new ApiException(403, "Bạn không thể gửi tin nhắn vào phòng này");
        }
        if (!isBot) {
            assertDirectNotBlocked(conversation_id, user_id);
        }

        Message reply = null;
        if (reply_to_id != null) {
            reply = messageRepo.findById(reply_to_id);
            if (reply == null || !conversation_id.equals(reply.getConversation_id())) {
                throw new ApiException(400, "Tin nhắn được trả lời phải cùng hội thoại");
            }
        }

        Message msg = new Message();
        msg.setConversation_id(conversation_id);
        msg.setUser_id(user_id);
        msg.setContent(content);
        msg.setAttachment_url(attachment_url);
        msg.setCreated_at(LocalDateTime.now());
        msg.setMessage_type("TEXT");
        msg.setReply_to_id(reply_to_id);

        messageRepo.persist(msg);

        // Tin nhắn của chính mình không tính là chưa đọc -> dời mốc đã đọc.
        if (!isBot) {
            participantRepo.touchLastRead(conversation_id, user_id, msg.getCreated_at());
        }

        User sender = isBot ? null : userRepo.findById(user_id);
        User replySender = reply == null ? null : userRepo.findById(reply.getUser_id());
        return MessageViewDTO.from(msg, sender, reply, replySender);
    }

    /** Chat 1-1: chặn theo bất kỳ chiều nào cũng không gửi được tin. */
    private void assertDirectNotBlocked(UUID conversationId, UUID senderId) {
        Conversation conversation = conversationRepo.findByIdOptional(conversationId).orElse(null);
        if (conversation == null || !"DIRECT".equalsIgnoreCase(conversation.getConversation_type())) {
            return;
        }
        UUID otherId = participantRepo.findOtherUserId(conversationId, senderId);
        if (otherId != null && userBlockRepo.existsEither(senderId, otherId)) {
            throw new ApiException(403, "Bạn không thể nhắn tin cho người này");
        }
    }

    /**
     * Chỉnh sửa nội dung tin nhắn trong 15 phút, chỉ người gửi, không áp dụng
     * cho tin ảnh/hệ thống/đã thu hồi.
     */
    @Transactional
    public MessageViewDTO updateMessage(UUID userId, UUID messageId, String content) {
        Message message = messageRepo.findByIdOptional(messageId)
                .orElseThrow(() -> new ApiException(404, "Không tìm thấy tin nhắn"));
        if (!userId.equals(message.getUser_id())) {
            throw new ApiException(403, "Bạn chỉ có thể sửa tin nhắn của mình");
        }
        if (Boolean.TRUE.equals(message.getIs_recalled())) {
            throw new ApiException(400, "Tin nhắn đã được thu hồi");
        }
        if ("SYSTEM".equalsIgnoreCase(message.getMessage_type())) {
            throw new ApiException(400, "Không thể sửa tin nhắn hệ thống");
        }
        if (message.getAttachment_url() != null && !message.getAttachment_url().isBlank()) {
            throw new ApiException(400, "Không thể sửa tin nhắn ảnh");
        }
        LocalDateTime createdAt = message.getCreated_at();
        if (createdAt != null && createdAt.isBefore(LocalDateTime.now().minusMinutes(15))) {
            throw new ApiException(400, "Chỉ có thể sửa tin nhắn trong 15 phút");
        }
        String trimmed = content == null ? "" : content.trim();
        if (trimmed.isEmpty()) {
            throw new ApiException(400, "Nội dung tin nhắn không được để trống");
        }
        message.setContent(trimmed);
        message.setEdited_at(LocalDateTime.now());
        return toView(message);
    }

    /**
     * Thu hồi tin nhắn: người gửi bất kỳ lúc nào; quản trị viên nhóm (hoặc
     * ADMIN hệ thống) thu hồi được tin của người khác trong nhóm.
     */
    @Transactional
    public MessageViewDTO recallMessage(UUID userId, UUID messageId, boolean systemAdmin) {
        Message message = messageRepo.findByIdOptional(messageId)
                .orElseThrow(() -> new ApiException(404, "Không tìm thấy tin nhắn"));
        if (!Boolean.TRUE.equals(message.getIs_recalled())) {
            boolean isSender = userId.equals(message.getUser_id());
            boolean isGroupAdmin = false;
            if (!isSender) {
                Conversation conversation = conversationRepo.findByIdOptional(message.getConversation_id())
                        .orElse(null);
                isGroupAdmin = conversation != null
                        && "GROUP".equalsIgnoreCase(conversation.getConversation_type())
                        && participantRepo.getRole(conversation.getId(), userId) == GroupRole.ADMIN;
            }
            if (!isSender && !isGroupAdmin && !systemAdmin) {
                throw new ApiException(403, "Bạn không có quyền thu hồi tin nhắn này");
            }
            message.setContent(null);
            message.setAttachment_url(null);
            message.setIs_recalled(true);
            message.setEdited_at(null);
        }
        return toView(message);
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

    /** Nạp tên/ảnh người gửi + tin được trả lời bằng query theo lô (tránh N+1). */
    private List<MessageViewDTO> toViews(List<Message> messages) {
        if (messages == null || messages.isEmpty()) {
            return List.of();
        }
        Set<UUID> replyIds = messages.stream()
                .map(Message::getReply_to_id)
                .filter(Objects::nonNull)
                .collect(Collectors.toSet());
        Map<UUID, Message> replies = replyIds.isEmpty()
                ? Map.of()
                : messageRepo.find("id in ?1", replyIds)
                        .list()
                        .stream()
                        .collect(Collectors.toMap(Message::getId, message -> message));

        Set<UUID> senderIds = messages.stream()
                .map(Message::getUser_id)
                .filter(Objects::nonNull)
                .collect(Collectors.toSet());
        replies.values().stream()
                .map(Message::getUser_id)
                .filter(Objects::nonNull)
                .forEach(senderIds::add);

        Map<UUID, User> users = loadUsers(senderIds);
        List<MessageViewDTO> views = new ArrayList<>(messages.size());
        for (Message message : messages) {
            Message reply = message.getReply_to_id() == null
                    ? null
                    : replies.get(message.getReply_to_id());
            User replySender = reply == null ? null : users.get(reply.getUser_id());
            views.add(MessageViewDTO.from(message, users.get(message.getUser_id()), reply, replySender));
        }
        return views;
    }

    /** Dựng DTO cho một tin nhắn (dùng sau khi sửa/thu hồi). */
    private MessageViewDTO toView(Message message) {
        return toViews(List.of(message)).get(0);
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

    /**
     * Top người gửi tin nhắn nhiều nhất (bỏ qua chatbot) cho thống kê quản trị.
     * Trả về map userId -> số tin đã sắp giảm dần.
     */
    public Map<UUID, Long> findTopSenderCounts(int limit) {
        List<Object[]> rows = messageRepo.getEntityManager()
                .createQuery("select m.user_id, count(m) from Message m "
                        + "where m.user_id is not null and m.user_id <> :botId "
                        + "group by m.user_id order by count(m) desc", Object[].class)
                .setParameter("botId", BotConstants.CHARLES_BOT_ID)
                .setMaxResults(Math.max(1, limit))
                .getResultList();

        Map<UUID, Long> result = new LinkedHashMap<>();
        for (Object[] row : rows) {
            result.put((UUID) row[0], ((Number) row[1]).longValue());
        }
        return result;
    }
}
