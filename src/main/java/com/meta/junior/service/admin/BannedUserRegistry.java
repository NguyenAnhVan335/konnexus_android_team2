package com.meta.junior.service.admin;

import com.meta.junior.entity.User;
import com.meta.junior.repository.UserRepo;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import org.jboss.logging.Logger;

import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Cache danh sách tài khoản đang bị khóa để BannedUserFilter chặn token cũ
 * mà không phải truy vấn DB trên mỗi request.
 *
 * Nạp lúc startup (AdminStartupLoader) và cập nhật ngay khi admin ban/unban.
 */
@ApplicationScoped
public class BannedUserRegistry {

    private static final Logger LOG = Logger.getLogger(BannedUserRegistry.class);

    @Inject
    UserRepo userRepo;

    private final Set<UUID> bannedIds = ConcurrentHashMap.newKeySet();
    private volatile boolean loaded = false;

    /** Người dùng có đang bị khóa không (đọc từ cache trong bộ nhớ). */
    public boolean isBanned(UUID userId) {
        if (userId == null) {
            return false;
        }
        ensureLoaded();
        return bannedIds.contains(userId);
    }

    /** Nạp lại danh sách UUID bị khóa từ DB. */
    public synchronized void reload() {
        List<UUID> ids = userRepo.getEntityManager()
                .createQuery("select u.id from User u where u.is_banned = true", UUID.class)
                .getResultList();
        bannedIds.clear();
        bannedIds.addAll(ids);
        loaded = true;
    }

    /** Đánh dấu một tài khoản vừa bị khóa. */
    public void markBanned(UUID userId) {
        if (userId == null) {
            return;
        }
        ensureLoaded();
        bannedIds.add(userId);
    }

    /** Bỏ đánh dấu khi admin mở khóa tài khoản. */
    public void markUnbanned(UUID userId) {
        if (userId == null) {
            return;
        }
        ensureLoaded();
        bannedIds.remove(userId);
    }

    private void ensureLoaded() {
        if (loaded) {
            return;
        }
        synchronized (this) {
            if (loaded) {
                return;
            }
            try {
                reload();
            } catch (RuntimeException e) {
                // Không chặn nhầm toàn bộ request nếu DB lỗi; ghi log để điều tra.
                LOG.warn("Không đọc được danh sách tài khoản bị khóa", e);
                loaded = true;
            }
        }
    }
}
