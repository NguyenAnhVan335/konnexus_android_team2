package com.meta.junior.service;

import com.meta.junior.repository.UserRepo;
import io.quarkus.scheduler.Scheduled;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import org.jboss.logging.Logger;

import java.time.LocalDateTime;

/**
 * Quản lý trạng thái "đang online" của người dùng.
 *
 * FE gửi heartbeat mỗi 30 giây qua {@code PUT /api/users/status?online=true}.
 * Nếu app bị tắt/treo, cờ {@code is_online} sẽ bị kẹt ở true mãi. Service này
 * định kỳ đặt lại false cho những user có heartbeat cũ hơn 90 giây (3 nhịp
 * heartbeat liên tiếp bị mất).
 */
@ApplicationScoped
public class PresenceService {

    private static final Logger LOG = Logger.getLogger(PresenceService.class);

    /** Ngưỡng coi là "mất kết nối" (giây) — lớn hơn 3 lần chu kỳ heartbeat 30 giây. */
    public static final long STALE_AFTER_SECONDS = 90L;

    @Inject
    UserRepo userRepo;

    /** Job chạy nền mỗi 30 giây để dọn trạng thái online đã hết hạn. */
    @Scheduled(every = "30s")
    @Transactional
    public void scheduledPresenceCleanup() {
        int cleaned = expireStalePresenceInternal(STALE_AFTER_SECONDS);
        if (cleaned > 0) {
            LOG.infof("Đã đặt offline %d người dùng hết hạn heartbeat.", cleaned);
        }
    }

    /**
     * Đặt {@code is_online = false} cho user online nhưng không còn heartbeat.
     * Tách riêng để test và AdminController gọi trực tiếp.
     *
     * @return số bản ghi đã cập nhật
     */
    @Transactional
    public int expireStalePresence() {
        return expireStalePresenceInternal(STALE_AFTER_SECONDS);
    }

    private int expireStalePresenceInternal(long staleSeconds) {
        LocalDateTime cutoff = LocalDateTime.now().minusSeconds(staleSeconds);
        // Chỉ đụng tới các hàng đang online; hàng cũ có last_seen NULL cũng bị dọn.
        long updated = userRepo.update(
                "is_online = false where is_online = true and (last_seen is null or last_seen < ?1)",
                cutoff);
        return (int) updated;
    }
}
