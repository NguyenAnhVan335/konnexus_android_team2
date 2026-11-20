package com.meta.junior.service;


import com.meta.junior.common.GroupRole;
import com.meta.junior.dto.chat.conversation.ConversationSummaryDTO;
import com.meta.junior.dto.chat.conversation.UpdateConvDTO;
import com.meta.junior.entity.Conversation;
import com.meta.junior.entity.Message;
import com.meta.junior.entity.Participant;
import com.meta.junior.entity.User;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.ConversationRepo;
import com.meta.junior.repository.MessageReadRepo;
import com.meta.junior.repository.MessageRepo;
import com.meta.junior.repository.ParticipantRepo;
import com.meta.junior.repository.UserRepo;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import jakarta.ws.rs.core.Response;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

@ApplicationScoped
public class ConversationService {

    @Inject
    ConversationRepo conversationRepo;
    @Inject
    ParticipantRepo participantRepo;
    @Inject
    MessageRepo messageRepo;
    @Inject
    MessageReadRepo messageReadRepo;
    @Inject
    UserRepo userRepo;

    @Transactional
    public ConversationSummaryDTO createGroupChat(UUID creator_id, String title, List<UUID> member_id, String avatar_url){
        if (title == null || title.isBlank()) {
            throw new ApiException(400, "Tên nhóm không được để trống");
        }
        //Init and save group
        Conversation conversation = new Conversation();
        conversation.setConversation_type("GROUP");
        conversation.setTitle(title.trim());
        conversation.setCreated_by(creator_id);
        conversation.setCreated_at(LocalDateTime.now());
        conversation.setAvatar_url(avatar_url);
        conversationRepo.persist(conversation);

        LocalDateTime now = LocalDateTime.now();
        //Create participant list
        List<Participant> participants = new ArrayList<>();
        participants.add(new Participant(GroupRole.ADMIN, creator_id, conversation.getId(), now));
        Set<UUID> added = new HashSet<>();
        added.add(creator_id);
        if (member_id != null) {
            for (UUID memberId : member_id) {
                // Bỏ qua null và trùng lặp (kể cả trùng người tạo).
                if (memberId == null || !added.add(memberId)) {
                    continue;
                }
                if (userRepo.findById(memberId) == null) {
                    throw new ApiException(404, "Không tìm thấy người dùng " + memberId);
                }
                participants.add(new Participant(GroupRole.MEMBER, memberId, conversation.getId(), now));
            }
        }
        participantRepo.persist(participants);

        return buildSummaries(List.of(conversation), creator_id).get(0);
    }

    /** Danh sách hội thoại kèm tin cuối/số chưa đọc, sắp theo hoạt động mới nhất. */
    @Transactional
    public List<ConversationSummaryDTO> getUserConversations(UUID userId){
        // Dữ liệu cũ có last_read_at NULL: coi như đã đọc hết để không báo sai.
        participantRepo.initializeMissingLastRead(userId, LocalDateTime.now());
        return buildSummaries(conversationRepo.getConversations(userId), userId);
    }

    /**
     * Dựng DTO cho nhiều hội thoại với số query cố định (không N+1):
     * hội thoại, tin cuối, số chưa đọc, số thành viên, người kia của chat DIRECT.
     */
    private List<ConversationSummaryDTO> buildSummaries(List<Conversation> conversations, UUID viewerId) {
        if (conversations == null || conversations.isEmpty()) {
            return List.of();
        }
        List<UUID> ids = conversations.stream().map(Conversation::getId).toList();

        Map<UUID, Message> lastMessages = new LinkedHashMap<>();
        for (Message message : messageRepo.findLastMessages(ids)) {
            lastMessages.putIfAbsent(message.getConversation_id(), message);
        }
        Map<UUID, Long> unreadCounts = messageRepo.countUnreadByConversation(ids, viewerId);
        Map<UUID, Long> memberCounts = participantRepo.countMembersByConversation(ids);
        Map<UUID, User> otherUsers = participantRepo.findOtherUsers(ids, viewerId);

        List<ConversationSummaryDTO> result = new ArrayList<>(conversations.size());
        for (Conversation conversation : conversations) {
            ConversationSummaryDTO dto = new ConversationSummaryDTO();
            dto.id = conversation.getId();
            dto.conversation_type = conversation.getConversation_type();
            dto.title = conversation.getTitle();
            dto.avatar_url = conversation.getAvatar_url();
            dto.created_at = conversation.getCreated_at();
            dto.member_count = memberCounts.getOrDefault(conversation.getId(), 0L);
            dto.unread_count = unreadCounts.getOrDefault(conversation.getId(), 0L);

            Message last = lastMessages.get(conversation.getId());
            if (last != null) {
                dto.last_message_at = last.getCreated_at();
                dto.last_message_sender_id = last.getUser_id();
                String content = last.getContent();
                if ((content == null || content.isBlank()) && last.getAttachment_url() != null) {
                    dto.last_message = "[Hình ảnh]";
                } else {
                    dto.last_message = content;
                }
            }

            if ("DIRECT".equalsIgnoreCase(conversation.getConversation_type())) {
                User other = otherUsers.get(conversation.getId());
                if (other != null) {
                    // Tên/ảnh của chat 1-1 phải tính theo người xem.
                    dto.other_user_id = other.getId();
                    dto.title = other.getUsername();
                    dto.avatar_url = other.getAvatar_url();
                    dto.other_user_online = other.is_online();
                    dto.other_user_last_seen = other.getLast_seen();
                }
            }
            result.add(dto);
        }

        result.sort(Comparator.comparing(ConversationService::activityTime).reversed());
        return result;
    }

    /** Thời điểm hoạt động gần nhất: tin cuối, chưa có tin thì lúc tạo hội thoại. */
    private static LocalDateTime activityTime(ConversationSummaryDTO dto) {
        if (dto.last_message_at != null) {
            return dto.last_message_at;
        }
        return dto.created_at == null ? LocalDateTime.MIN : dto.created_at;
    }

    @Transactional
    public ConversationSummaryDTO getOrCreateDirect(UUID userId, UUID otherUserId){
        if (userId.equals(otherUserId)) {
            throw new ApiException(400, "Không thể nhắn tin cho chính mình");
        }
        User other = userRepo.findByIdOptional(otherUserId)
                .orElseThrow(() -> new ApiException(404, "Không tìm thấy người dùng"));

        Optional<Conversation> existing = conversationRepo.findDirectBetween(userId, otherUserId);
        Conversation conversation;
        if (existing.isPresent()) {
            conversation = existing.get();
        } else {
            LocalDateTime now = LocalDateTime.now();
            conversation = new Conversation();
            conversation.setConversation_type("DIRECT");
            conversation.setTitle(other.getUsername());
            conversation.setCreated_by(userId);
            conversation.setCreated_at(now);
            conversation.setAvatar_url(other.getAvatar_url());
            conversationRepo.persist(conversation);

            List<Participant> participants = new ArrayList<>();
            participants.add(new Participant(GroupRole.MEMBER, userId, conversation.getId(), now));
            participants.add(new Participant(GroupRole.MEMBER, otherUserId, conversation.getId(), now));
            participantRepo.persist(participants);
        }

        // Trả về DTO để FE danh sách hội thoại dùng chung một cấu trúc.
        return buildSummaries(List.of(conversation), userId).get(0);
    }

    public List<UUID> getOnlineUsersId(UUID conversationId, UUID viewerId) {
        requireMember(conversationId, viewerId);
        return conversationRepo.getOnlineUsersId(conversationId);
    }

    @Transactional
    public Response updateConv(UUID conversationId, UpdateConvDTO dto, UUID actorId, boolean systemAdmin) {
        requireGroupAdmin(conversationId, actorId, systemAdmin);
        long updated = conversationRepo.updateConv(conversationId, dto);
        if (updated == 0) {
            throw new ApiException(404, "Không tìm thấy hội thoại");
        }
        return Response.ok(Map.of("message", "ok")).build();
    }

    /** Xóa nhóm: chỉ ADMIN của nhóm (hoặc ADMIN hệ thống) được gọi. */
    @Transactional
    public Response deleteGroup(UUID conversationId, UUID actorId, boolean systemAdmin) {
        requireGroupAdmin(conversationId, actorId, systemAdmin);
        deleteGroupInternal(conversationId);
        return Response.ok(Map.of("message", "ok")).build();
    }

    /**
     * Xóa hội thoại không kiểm tra quyền — dùng cho AdminController
     * (quản trị hệ thống) sau khi đã xác thực vai trò ADMIN.
     */
    @Transactional
    public void deleteGroupInternal(UUID conversationId) {
        // Xóa message_reads của mọi tin nhắn trong phòng trước để không còn bản ghi mồ côi.
        List<UUID> messageIds = messageRepo.getEntityManager()
                .createQuery("select m.id from Message m where m.conversation_id = ?1", UUID.class)
                .setParameter(1, conversationId)
                .getResultList();
        if (!messageIds.isEmpty()) {
            messageReadRepo.delete("message_id in ?1", messageIds);
        }
        messageRepo.delete("conversation_id = ?1", conversationId);
        participantRepo.delete("conversation_id = ?1", conversationId);
        conversationRepo.deleteById(conversationId);
    }

    /** Người dùng đánh dấu đã đọc hết hội thoại (POST /api/conversations/{id}/read). */
    @Transactional
    public void markRead(UUID conversationId, UUID userId) {
        requireMember(conversationId, userId);
        participantRepo.touchLastRead(conversationId, userId, LocalDateTime.now());
    }

    public long countAllConversations() {
        return conversationRepo.count();
    }

    public List<Conversation> getAllRooms() {
        return conversationRepo.listAll();
    }

    private void requireMember(UUID conversationId, UUID userId) {
        if (!participantRepo.isMember(conversationId, userId)) {
            throw new ApiException(403, "Bạn không phải thành viên của hội thoại này");
        }
    }

    private void requireGroupAdmin(UUID conversationId, UUID actorId, boolean systemAdmin) {
        Conversation conversation = conversationRepo.findByIdOptional(conversationId)
                .orElseThrow(() -> new ApiException(404, "Không tìm thấy hội thoại"));
        if (!"GROUP".equalsIgnoreCase(conversation.getConversation_type())) {
            throw new ApiException(403, "Chỉ chat nhóm mới hỗ trợ thao tác này");
        }
        requireMember(conversationId, actorId);
        if (systemAdmin) {
            return;
        }
        if (participantRepo.getRole(conversationId, actorId) != GroupRole.ADMIN) {
            throw new ApiException(403, "Chỉ quản trị viên nhóm có quyền thực hiện");
        }
    }
}
