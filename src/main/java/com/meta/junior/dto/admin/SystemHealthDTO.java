package com.meta.junior.dto.admin;

import java.time.LocalDateTime;

/**
 * Trạng thái sức khỏe hệ thống cho dashboard.
 * Không chứa bất kỳ giá trị bí mật nào (API key chỉ trả boolean đã cấu hình).
 */
public record SystemHealthDTO(
        int api_level,
        DbHealth db,
        int websocket_connections,
        long messages_last_hour,
        long jvm_used_mb,
        long jvm_max_mb,
        long uptime_seconds,
        BotHealthDTO bot,
        LocalDateTime checked_at
) {

    /** Kết quả SELECT 1 và độ trễ đo được (ms). */
    public record DbHealth(boolean up, long latency_ms, String message) {
    }
}
