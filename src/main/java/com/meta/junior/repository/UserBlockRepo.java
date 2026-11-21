package com.meta.junior.repository;

import com.meta.junior.entity.UserBlock;
import io.quarkus.hibernate.orm.panache.PanacheRepositoryBase;
import jakarta.enterprise.context.ApplicationScoped;

import java.util.List;
import java.util.UUID;

@ApplicationScoped
public class UserBlockRepo implements PanacheRepositoryBase<UserBlock, UUID> {

    /** Hai người có chặn nhau theo bất kỳ chiều nào không. */
    public boolean existsEither(UUID a, UUID b) {
        if (a == null || b == null) {
            return false;
        }
        return count("(blocker_id = ?1 and blocked_id = ?2) or (blocker_id = ?2 and blocked_id = ?1)",
                a, b) > 0;
    }

    /** {@code blocker} đã chặn {@code blocked} chưa (một chiều). */
    public boolean existsBlock(UUID blocker, UUID blocked) {
        if (blocker == null || blocked == null) {
            return false;
        }
        return count("blocker_id = ?1 and blocked_id = ?2", blocker, blocked) > 0;
    }

    /** Danh sách người bị {@code userId} chặn, mới nhất trước. */
    public List<UserBlock> findByBlocker(UUID userId) {
        return list("blocker_id = ?1 order by created_at desc", userId);
    }

    /** Danh sách id người bị {@code userId} chặn (dùng để lọc). */
    public List<UUID> findBlockedIds(UUID userId) {
        return getEntityManager()
                .createQuery("select b.blocked_id from UserBlock b where b.blocker_id = ?1", UUID.class)
                .setParameter(1, userId)
                .getResultList();
    }

    public long deleteBlock(UUID blocker, UUID blocked) {
        return delete("blocker_id = ?1 and blocked_id = ?2", blocker, blocked);
    }
}
