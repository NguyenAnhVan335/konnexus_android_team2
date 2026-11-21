package com.meta.junior.service.admin;

import com.meta.junior.common.ApiVersion;
import com.meta.junior.dto.admin.BotHealthDTO;
import com.meta.junior.dto.admin.SystemHealthDTO;
import com.meta.junior.repository.MessageRepo;
import io.quarkus.websockets.next.OpenConnections;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.persistence.EntityManager;
import jakarta.transaction.Transactional;
import org.eclipse.microprofile.config.ConfigProvider;

import java.lang.management.ManagementFactory;
import java.time.LocalDateTime;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Sức khỏe hệ thống cho dashboard quản trị (P10).
 *
 * <p>Chỉ trả số liệu vận hành: DB (SELECT 1 + độ trễ), số kết nối WebSocket,
 * số tin trong 1 giờ, bộ nhớ JVM, uptime và trạng thái bot. Không trả bất kỳ
 * giá trị bí mật nào; API key chỉ được kiểm tra "đã cấu hình hay chưa".</p>
 */
@ApplicationScoped
public class SystemHealthService {

    private static final String API_KEY_PROPERTY = "quarkus.langchain4j.openai.api-key";

    @Inject
    EntityManager entityManager;

    @Inject
    MessageRepo messageRepo;

    @Inject
    OpenConnections openConnections;

    @Inject
    SystemConfigService systemConfigService;

    /** Trạng thái bot của lần kiểm tra gần nhất (dùng cho /system/health). */
    private volatile BotHealthDTO lastBotHealth;

    @Transactional
    public SystemHealthDTO getSystemHealth() {
        SystemHealthDTO.DbHealth db = checkDatabase();
        long messagesLastHour = messageRepo.count("created_at >= ?1",
                LocalDateTime.now().minusHours(1));

        Runtime runtime = Runtime.getRuntime();
        long usedMb = (runtime.totalMemory() - runtime.freeMemory()) / (1024L * 1024L);
        long maxMb = runtime.maxMemory() / (1024L * 1024L);
        long uptimeSeconds = ManagementFactory.getRuntimeMXBean().getUptime() / 1000L;

        BotHealthDTO bot = lastBotHealth;
        if (bot == null) {
            bot = checkBotHealth();
        }

        return new SystemHealthDTO(
                ApiVersion.API_LEVEL,
                db,
                countOpenConnections(),
                messagesLastHour,
                usedMb,
                maxMb,
                uptimeSeconds,
                bot,
                LocalDateTime.now());
    }

    /** Kiểm tra cấu hình bot và lưu kết quả để /system/health dùng lại. */
    @Transactional
    public BotHealthDTO checkBotHealth() {
        boolean enabled = systemConfigService.isBotEnabled();
        String model = systemConfigService.getBotModel();
        boolean keyConfigured = isApiKeyConfigured();

        String status;
        String message;
        if (!enabled) {
            status = "DISABLED";
            message = "Charles đang tắt trong cấu hình quản trị.";
        } else if (!keyConfigured) {
            status = "WARNING";
            message = "Chưa cấu hình GROQ_API_KEY nên Charles không gọi được AI.";
        } else {
            status = "OK";
            message = "Charles đã sẵn sàng trả lời.";
        }

        BotHealthDTO health = new BotHealthDTO(
                enabled, model, keyConfigured, status, message, LocalDateTime.now());
        lastBotHealth = health;
        return health;
    }

    private SystemHealthDTO.DbHealth checkDatabase() {
        long started = System.nanoTime();
        try {
            entityManager.createNativeQuery("select 1").getSingleResult();
            long latencyMs = Math.max(0L, (System.nanoTime() - started) / 1_000_000L);
            return new SystemHealthDTO.DbHealth(true, latencyMs, "Kết nối cơ sở dữ liệu bình thường");
        } catch (RuntimeException e) {
            long latencyMs = Math.max(0L, (System.nanoTime() - started) / 1_000_000L);
            // Không trả stack trace/chuỗi kết nối để tránh lộ thông tin hạ tầng.
            return new SystemHealthDTO.DbHealth(false, latencyMs, "Không kết nối được cơ sở dữ liệu");
        }
    }

    private int countOpenConnections() {
        AtomicInteger count = new AtomicInteger();
        try {
            openConnections.forEach(connection -> count.incrementAndGet());
        } catch (RuntimeException e) {
            // WebSocket có thể chưa khởi tạo trong môi trường test/CLI.
            return 0;
        }
        return count.get();
    }

    /** True khi có API key thật (không rỗng và không phải placeholder chưa resolve). */
    private boolean isApiKeyConfigured() {
        return ConfigProvider.getConfig()
                .getOptionalValue(API_KEY_PROPERTY, String.class)
                .map(String::trim)
                .filter(value -> !value.isEmpty())
                .filter(value -> !value.contains("${"))
                .isPresent();
    }
}
