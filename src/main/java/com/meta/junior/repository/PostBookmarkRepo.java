package com.meta.junior.repository;

import com.meta.junior.entity.PostBookmark;
import io.quarkus.hibernate.orm.panache.PanacheRepositoryBase;
import jakarta.enterprise.context.ApplicationScoped;

import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@ApplicationScoped
public class PostBookmarkRepo implements PanacheRepositoryBase<PostBookmark, UUID> {

    public boolean exists(UUID userId, UUID postId) {
        return count("user_id = ?1 and post_id = ?2", userId, postId) > 0;
    }

    public long deleteBookmark(UUID userId, UUID postId) {
        return delete("user_id = ?1 and post_id = ?2", userId, postId);
    }

    /** Tập post_id mà người dùng đã lưu trong danh sách bài đang xem. */
    public Set<UUID> findBookmarkedPostIds(UUID userId, List<UUID> postIds) {
        if (userId == null || postIds == null || postIds.isEmpty()) {
            return Set.of();
        }
        List<UUID> ids = getEntityManager()
                .createQuery("select b.post_id from PostBookmark b "
                        + "where b.user_id = :userId and b.post_id in :postIds", UUID.class)
                .setParameter("userId", userId)
                .setParameter("postIds", postIds)
                .getResultList();
        return new HashSet<>(ids);
    }
}
