package com.meta.junior.service;
import com.meta.junior.common.GroupRole;
import com.meta.junior.dto.chat.conversation.MemberResponseDTO;
import com.meta.junior.entity.Conversation;
import com.meta.junior.entity.Participant;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.ConversationRepo;
import com.meta.junior.repository.ParticipantRepo;
import com.meta.junior.repository.UserRepo;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import jakarta.ws.rs.core.Response;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@ApplicationScoped
public class ParticipantService {

    @Inject
    ParticipantRepo participantRepo;

    @Inject
    ConversationRepo conversationRepo;

    @Inject
    UserRepo userRepo;

    /** Danh sách thành viên: chỉ thành viên của hội thoại mới được xem. */
    public List<MemberResponseDTO> getMembers(UUID conversationId, UUID viewerId) {
        requireMember(conversationId, viewerId);
        return participantRepo.getMembers(conversationId);
    }

    @Transactional
    public long promotingRole(UUID conversationId, UUID userId, GroupRole role,
                              UUID actorId, boolean systemAdmin) {
        requireGroupAdmin(conversationId, actorId, systemAdmin);
        if (role == null) {
            throw new ApiException(400, "Thiếu vai trò cần cập nhật");
        }
        long updated = participantRepo.promotingRole(conversationId, userId, role);
        if (updated == 0) {
            throw new ApiException(404, "Không tìm thấy thành viên trong hội thoại");
        }
        return updated;
    }

    /**
     * Xóa thành viên khỏi nhóm.
     * - Tự rời nhóm: thành viên gọi DELETE /{id}/members/{myId} (chỉ chat GROUP).
     * - Kick người khác: chỉ ADMIN của nhóm hoặc ADMIN hệ thống.
     */
    @Transactional
    public long removeMember(UUID conversationId, UUID targetUserId, UUID actorId, boolean systemAdmin) {
        Conversation conversation = requireConversation(conversationId);
        requireGroup(conversation);
        if (targetUserId.equals(actorId)) {
            requireMember(conversationId, actorId);
        } else {
            requireGroupAdmin(conversation, actorId, systemAdmin);
        }
        long deleted = participantRepo.kickUser(conversationId, targetUserId);
        if (deleted == 0) {
            throw new ApiException(404, "Không tìm thấy thành viên trong hội thoại");
        }
        return deleted;
    }

    /** Thêm thành viên (chỉ ADMIN nhóm); người mới coi như đã đọc tới hiện tại. */
    @Transactional
    public Response addMember(UUID conversationId, List<UUID> memberIds,
                              UUID actorId, boolean systemAdmin) {
        requireGroupAdmin(conversationId, actorId, systemAdmin);
        if (memberIds == null || memberIds.isEmpty()) {
            throw new ApiException(400, "Danh sách thành viên trống");
        }
        Set<UUID> existing = participantRepo.findMemberIds(conversationId);
        List<Participant> added = new ArrayList<>();
        LocalDateTime now = LocalDateTime.now();
        for (UUID memberId : memberIds) {
            if (memberId == null || !existing.add(memberId)) {
                // Bỏ qua null và người đã ở trong nhóm để không tạo bản ghi trùng.
                continue;
            }
            if (userRepo.findById(memberId) == null) {
                throw new ApiException(404, "Không tìm thấy người dùng " + memberId);
            }
            added.add(new Participant(GroupRole.MEMBER, memberId, conversationId, now));
        }
        if (!added.isEmpty()) {
            participantRepo.persist(added);
        }
        return Response.ok(Map.of("message", "ok", "added", added.size())).build();
    }

    private Conversation requireConversation(UUID conversationId) {
        return conversationRepo.findByIdOptional(conversationId)
                .orElseThrow(() -> new ApiException(404, "Không tìm thấy hội thoại"));
    }

    private void requireGroup(Conversation conversation) {
        if (!"GROUP".equalsIgnoreCase(conversation.getConversation_type())) {
            throw new ApiException(403, "Chỉ chat nhóm mới hỗ trợ thao tác này");
        }
    }

    private void requireMember(UUID conversationId, UUID userId) {
        if (!participantRepo.isMember(conversationId, userId)) {
            throw new ApiException(403, "Bạn không phải thành viên của hội thoại này");
        }
    }

    private void requireGroupAdmin(UUID conversationId, UUID actorId, boolean systemAdmin) {
        Conversation conversation = requireConversation(conversationId);
        requireGroup(conversation);
        requireGroupAdmin(conversation, actorId, systemAdmin);
    }

    private void requireGroupAdmin(Conversation conversation, UUID actorId, boolean systemAdmin) {
        requireMember(conversation.getId(), actorId);
        if (systemAdmin) {
            return;
        }
        if (participantRepo.getRole(conversation.getId(), actorId) != GroupRole.ADMIN) {
            throw new ApiException(403, "Chỉ quản trị viên nhóm có quyền thực hiện");
        }
    }
}

