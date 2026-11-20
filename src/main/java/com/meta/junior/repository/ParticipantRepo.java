package com.meta.junior.repository;


import com.meta.junior.common.GroupRole;
import com.meta.junior.dto.chat.conversation.MemberResponseDTO;
import com.meta.junior.entity.Participant;
import com.meta.junior.entity.User;
import io.quarkus.hibernate.orm.panache.PanacheRepositoryBase;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.ws.rs.core.Response;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@ApplicationScoped
public class ParticipantRepo implements PanacheRepositoryBase<Participant, UUID> {

    @Inject
    UserRepo userRepo;

    public List<MemberResponseDTO> getMembers(UUID conversationId) {
        String query = "SELECT p.user_id, u.username, p.group_role, u.avatar_url " +
                "FROM Participant p " +
                "JOIN User u ON p.user_id = u.id " +
                "WHERE p.conversation_id = ?1 " +
                "ORDER BY p.group_role ASC";
        return getEntityManager()
                .createQuery(query, MemberResponseDTO.class)
                .setParameter(1, conversationId)
                .getResultList();
    }

    /** Người dùng có phải thành viên của hội thoại không (dùng cho phân quyền). */
    public boolean isMember(UUID conversationId, UUID userId) {
        if (conversationId == null || userId == null) {
            return false;
        }
        return count("conversation_id = ?1 and user_id = ?2", conversationId, userId) > 0;
    }

    /** Vai trò của thành viên trong hội thoại; null nếu không phải thành viên. */
    public GroupRole getRole(UUID conversationId, UUID userId) {
        if (conversationId == null || userId == null) {
            return null;
        }
        Participant participant = find("conversation_id = ?1 and user_id = ?2", conversationId, userId)
                .firstResult();
        return participant == null ? null : participant.getGroup_role();
    }

    /** Cập nhật mốc đã đọc của một thành viên. */
    public int touchLastRead(UUID conversationId, UUID userId, LocalDateTime readAt) {
        return (int) update("last_read_at = ?1 where conversation_id = ?2 and user_id = ?3",
                readAt, conversationId, userId);
    }

    /** Khởi tạo last_read_at cho dữ liệu cũ (coi như đã đọc hết). */
    public int initializeMissingLastRead(UUID userId, LocalDateTime readAt) {
        return (int) update("last_read_at = ?1 where user_id = ?2 and last_read_at is null", readAt, userId);
    }

    public long promotingRole(UUID conversationId, UUID userId, GroupRole role) {
        long updated_row = update("group_role = ?1 WHERE conversation_id = ?2 AND user_id = ?3",role, conversationId, userId);
        return updated_row;
    }

    public long kickUser(UUID conversationId, UUID userId) {
        long deleted_row = delete("conversation_id = ?1 AND user_id = ?2", conversationId, userId);

        return deleted_row;
    }

    /** Số thành viên của nhiều hội thoại trong MỘT query (tránh N+1). */
    public Map<UUID, Long> countMembersByConversation(List<UUID> conversationIds) {
        Map<UUID, Long> result = new HashMap<>();
        if (conversationIds == null || conversationIds.isEmpty()) {
            return result;
        }
        List<Object[]> rows = getEntityManager()
                .createQuery("SELECT p.conversation_id, count(p) FROM Participant p "
                        + "WHERE p.conversation_id IN :ids GROUP BY p.conversation_id", Object[].class)
                .setParameter("ids", conversationIds)
                .getResultList();
        for (Object[] row : rows) {
            result.put((UUID) row[0], ((Number) row[1]).longValue());
        }
        return result;
    }

    /**
     * Người còn lại trong các chat DIRECT của {@code viewerId} trong MỘT query.
     * Map khóa theo conversation_id; hội thoại nhóm có nhiều người nên chỉ dùng
     * kết quả này cho conversation_type = DIRECT.
     */
    public Map<UUID, User> findOtherUsers(List<UUID> conversationIds, UUID viewerId) {
        Map<UUID, User> result = new HashMap<>();
        if (conversationIds == null || conversationIds.isEmpty() || viewerId == null) {
            return result;
        }
        List<Object[]> rows = getEntityManager()
                .createQuery("SELECT p.conversation_id, u FROM Participant p "
                        + "JOIN User u ON p.user_id = u.id "
                        + "WHERE p.conversation_id IN :ids AND p.user_id <> :viewerId", Object[].class)
                .setParameter("ids", conversationIds)
                .setParameter("viewerId", viewerId)
                .getResultList();
        for (Object[] row : rows) {
            result.put((UUID) row[0], (User) row[1]);
        }
        return result;
    }

    /** Danh sách user_id đang là thành viên (dùng để tránh chèn trùng). */
    public Set<UUID> findMemberIds(UUID conversationId) {
        return new HashSet<>(getEntityManager()
                .createQuery("SELECT p.user_id FROM Participant p WHERE p.conversation_id = ?1", UUID.class)
                .setParameter(1, conversationId)
                .getResultList());
    }

    public Response addMember(UUID conversationId, List<UUID> memberIds, LocalDateTime readAt) {
        List<Participant> participants = new ArrayList<>();
        for(UUID user_id : memberIds){
            // Thành viên mới coi như đã đọc tới thời điểm hiện tại.
            participants.add(new Participant(GroupRole.MEMBER, user_id, conversationId, readAt));
        }
        persist(participants);
        return Response.ok(participants).build();
    }
}

