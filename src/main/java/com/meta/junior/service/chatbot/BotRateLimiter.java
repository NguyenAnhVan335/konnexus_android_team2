package com.meta.junior.service.chatbot;

import jakarta.enterprise.context.ApplicationScoped;

import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Giới hạn tần suất hỏi Charles theo từng người dùng, lưu hoàn toàn trong RAM.
 *
 * <p>Cửa sổ trượt 1 giờ: mỗi user có một deque thời điểm gọi; khi vượt
 * {@code maxPerHour} thì trả false và Charles trả câu nhắc chờ. Bộ đếm mất khi
 * restart BE (chấp nhận được vì đây là hạn chế tạm thời, không phải quota).</p>
 */
@ApplicationScoped
public class BotRateLimiter {

    private static final long WINDOW_MILLIS = 60L * 60L * 1000L;

    private final Map<UUID, Deque<Long>> requests = new ConcurrentHashMap<>();

    /**
     * Ghi nhận một lượt hỏi nếu còn trong hạn mức.
     *
     * @param userId     người hỏi; null được coi là không giới hạn
     * @param maxPerHour số lượt tối đa trong 1 giờ; <= 0 = không giới hạn
     * @return true nếu được phép gọi AI (đã ghi nhận), false nếu vượt hạn mức
     */
    public boolean tryAcquire(UUID userId, int maxPerHour) {
        if (userId == null || maxPerHour <= 0) {
            return true;
        }
        long now = System.currentTimeMillis();
        Deque<Long> timestamps = requests.computeIfAbsent(userId, key -> new ArrayDeque<>());
        synchronized (timestamps) {
            while (!timestamps.isEmpty() && now - timestamps.peekFirst() >= WINDOW_MILLIS) {
                timestamps.pollFirst();
            }
            if (timestamps.size() >= maxPerHour) {
                return false;
            }
            timestamps.addLast(now);
            return true;
        }
    }

    /** Xóa toàn bộ bộ đếm (dùng cho test hoặc khi cần reset thủ công). */
    public void clear() {
        requests.clear();
    }
}
