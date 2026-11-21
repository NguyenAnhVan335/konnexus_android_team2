package com.meta.junior.repository;

import com.meta.junior.entity.Message;
import io.quarkus.hibernate.orm.panache.PanacheRepositoryBase;
import jakarta.enterprise.context.ApplicationScoped;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@ApplicationScoped
public class MessageRepo implements PanacheRepositoryBase<Message, UUID> {

    /**
     * Tin nhắn cuối cùng của từng hội thoại trong MỘT query
     * (correlated subquery {@code created_at = max(...)}), tránh N+1.
     */
    public List<Message> findLastMessages(List<UUID> conversationIds) {
        if (conversationIds == null || conversationIds.isEmpty()) {
            return List.of();
        }
        return getEntityManager()
                .createQuery("SELECT m FROM Message m "
                        + "WHERE m.conversation_id IN :ids "
                        + "AND m.created_at = (SELECT max(m2.created_at) FROM Message m2 "
                        + "WHERE m2.conversation_id = m.conversation_id) "
                        + "ORDER BY m.created_at DESC", Message.class)
                .setParameter("ids", conversationIds)
                .getResultList();
    }

    /**
     * Số tin chưa đọc theo từng hội thoại trong MỘT query group by:
     * tin của người khác có created_at lớn hơn last_read_at của người xem.
     */
    public Map<UUID, Long> countUnreadByConversation(List<UUID> conversationIds, UUID viewerId) {
        Map<UUID, Long> result = new HashMap<>();
        if (conversationIds == null || conversationIds.isEmpty() || viewerId == null) {
            return result;
        }
        List<Object[]> rows = getEntityManager()
                .createQuery("SELECT m.conversation_id, count(m) FROM Message m "
                        + "JOIN Participant p ON p.conversation_id = m.conversation_id "
                        + "WHERE m.conversation_id IN :ids AND p.user_id = :viewerId "
                        + "AND m.user_id <> :viewerId "
                        + "AND (m.is_recalled IS NULL OR m.is_recalled = false) "
                        + "AND (p.last_read_at IS NULL OR m.created_at > p.last_read_at) "
                        + "GROUP BY m.conversation_id", Object[].class)
                .setParameter("ids", conversationIds)
                .setParameter("viewerId", viewerId)
                .getResultList();
        for (Object[] row : rows) {
            result.put((UUID) row[0], ((Number) row[1]).longValue());
        }
        return result;
    }
}

