package com.meta.junior.repository;

import com.meta.junior.common.BotConstants;
import com.meta.junior.entity.User;
import io.quarkus.hibernate.orm.panache.PanacheRepositoryBase;
import jakarta.enterprise.context.ApplicationScoped;

import java.util.List;
import java.util.UUID;

@ApplicationScoped
public class UserSearchRepo
        implements PanacheRepositoryBase<User, UUID> {

    public List<User> searchUsers(String keyword, UUID currentUserId) {

        String search = "%" + keyword.toLowerCase() + "%";

        return find(
                """
                select u from User u
                where (
                    LOWER(u.username) LIKE ?1
                    OR LOWER(u.email) LIKE ?1
                )
                AND u.id <> ?2
                AND u.id <> ?3
                AND NOT EXISTS (
                    SELECT 1 FROM UserBlock b
                    WHERE (b.blocker_id = ?2 AND b.blocked_id = u.id)
                       OR (b.blocker_id = u.id AND b.blocked_id = ?2)
                )
                ORDER BY u.username
                """,
                search,
                currentUserId,
                // Không trả tài khoản bot trong kết quả tìm kiếm người dùng.
                BotConstants.CHARLES_BOT_ID
        ).list();
    }
}