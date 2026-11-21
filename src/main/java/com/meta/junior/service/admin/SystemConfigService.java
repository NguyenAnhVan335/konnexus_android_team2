package com.meta.junior.service.admin;

import com.meta.junior.common.BotConfigDefaults;
import com.meta.junior.dto.admin.BotConfigDTO;
import com.meta.junior.entity.SystemConfig;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.SystemConfigRepo;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import org.eclipse.microprofile.config.inject.ConfigProperty;
import org.jboss.logging.Logger;

import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Đọc/ghi bảng system_configs kèm cache trong bộ nhớ.
 *
 * Bot kiểm tra trạng thái bật/tắt trên mỗi tin nhắn nên không thể truy vấn DB
 * mỗi lần; cache được nạp lúc startup (AdminStartupLoader) và cập nhật ngay khi
 * admin toggle hoặc khi BotReplyService cộng bộ đếm.
 */
@ApplicationScoped
public class SystemConfigService {

    /** Khóa cấu hình bật/tắt chatbot; thiếu bản ghi nghĩa là bật. */
    public static final String KEY_BOT_ENABLED = "bot.enabled";

    /** Tổng số lượt bot đã trả lời (bộ đếm thật). */
    public static final String KEY_BOT_REPLIES = "bot.replies";

    /** Tổng số token ước lượng của các lượt trả lời (độ dài prompt + trả lời) / 4. */
    public static final String KEY_BOT_ESTIMATED_TOKENS = "bot.estimated_tokens";

    /** Prompt hệ thống admin có thể sửa từ màn "Cấu hình Charles". */
    public static final String KEY_BOT_SYSTEM_PROMPT = "bot.system_prompt";

    /** Model ghi đè (cần restart BE để LangChain4j áp dụng). */
    public static final String KEY_BOT_MODEL = "bot.model";

    /** Số lượt trả lời tối đa mỗi người dùng mỗi giờ; 0 = không giới hạn. */
    public static final String KEY_BOT_RATE_LIMIT = "bot.max_replies_per_user_per_hour";

    private static final Logger LOG = Logger.getLogger(SystemConfigService.class);

    /** Cache tĩnh để AdminController.isBotActive() (method static) đọc được. */
    private static volatile boolean botEnabledCache = true;

    /** Model mặc định lấy từ cấu hình Quarkus (có thể ghi đè bằng GROQ_MODEL). */
    @ConfigProperty(name = "quarkus.langchain4j.openai.chat-model.model-name",
            defaultValue = BotConfigDefaults.DEFAULT_MODEL)
    String configuredModel;

    @Inject
    SystemConfigRepo systemConfigRepo;

    private final Map<String, String> cache = new ConcurrentHashMap<>();
    private volatile boolean loaded = false;

    /** Trạng thái bot đang cache (mặc định true nếu chưa có cấu hình). */
    public static boolean isBotEnabledCached() {
        return botEnabledCache;
    }

    /** Nạp lại toàn bộ cấu hình từ DB; gọi lúc startup và không bắt buộc sau mỗi lần ghi. */
    @Transactional
    public void reload() {
        Map<String, String> fresh = new ConcurrentHashMap<>();
        for (SystemConfig config : systemConfigRepo.listAll()) {
            if (config.getKey() != null) {
                fresh.put(config.getKey(), config.getValue());
            }
        }
        cache.clear();
        cache.putAll(fresh);
        botEnabledCache = Boolean.parseBoolean(cache.getOrDefault(KEY_BOT_ENABLED, "true"));
        loaded = true;
    }

    /** Bot có đang bật không (đọc từ cache). */
    @Transactional
    public boolean isBotEnabled() {
        ensureLoaded();
        return Boolean.parseBoolean(cache.getOrDefault(KEY_BOT_ENABLED, "true"));
    }

    /** Lưu trạng thái bật/tắt bot vào DB và cập nhật cache ngay. */
    @Transactional
    public void setBotEnabled(boolean enabled) {
        ensureLoaded();
        setValueInternal(KEY_BOT_ENABLED, Boolean.toString(enabled));
    }

    /** Đọc bộ đếm dạng số; giá trị thiếu hoặc sai định dạng trả 0. */
    @Transactional
    public long getLong(String key) {
        ensureLoaded();
        return parseLong(cache.get(key));
    }

    /** Cộng dồn một bộ đếm và trả về giá trị mới. */
    @Transactional
    public long increment(String key, long delta) {
        ensureLoaded();
        long next = parseLong(cache.get(key)) + delta;
        setValueInternal(key, Long.toString(next));
        return next;
    }

    /**
     * Ghi nhận một lượt bot trả lời thật (không tính tin báo lỗi/tin báo tắt bot).
     * Token ước lượng = (độ dài prompt + độ dài câu trả lời) / 4.
     */
    @Transactional
    public void recordBotReply(long estimatedTokens) {
        increment(KEY_BOT_REPLIES, 1L);
        increment(KEY_BOT_ESTIMATED_TOKENS, Math.max(0L, estimatedTokens));
    }

    /** Prompt hệ thống đang dùng (cấu hình DB hoặc mặc định của ứng dụng). */
    @Transactional
    public String getBotSystemPrompt() {
        ensureLoaded();
        String value = cache.get(KEY_BOT_SYSTEM_PROMPT);
        return value == null || value.isBlank() ? BotConfigDefaults.DEFAULT_SYSTEM_PROMPT : value;
    }

    /** Model mặc định từ cấu hình Quarkus (GROQ_MODEL nếu có). */
    public String getDefaultBotModel() {
        return configuredModel == null || configuredModel.isBlank()
                ? BotConfigDefaults.DEFAULT_MODEL
                : configuredModel.trim();
    }

    /** Model đang cấu hình; giá trị DB (nếu có) được ưu tiên hơn mặc định. */
    @Transactional
    public String getBotModel() {
        ensureLoaded();
        String value = cache.get(KEY_BOT_MODEL);
        return value == null || value.isBlank() ? getDefaultBotModel() : value.trim();
    }

    /**
     * Giới hạn số lượt trả lời mỗi người dùng mỗi giờ.
     * Thiếu/sai định dạng = mặc định 20; giá trị âm được coi là 0 (không giới hạn).
     */
    @Transactional
    public int getBotMaxRepliesPerHour() {
        ensureLoaded();
        String value = cache.get(KEY_BOT_RATE_LIMIT);
        if (value == null || value.isBlank()) {
            return BotConfigDefaults.DEFAULT_MAX_REPLIES_PER_HOUR;
        }
        try {
            return Math.max(0, Integer.parseInt(value.trim()));
        } catch (NumberFormatException e) {
            return BotConfigDefaults.DEFAULT_MAX_REPLIES_PER_HOUR;
        }
    }

    /** Cấu hình bot đầy đủ cho màn quản trị (kèm giá trị mặc định để khôi phục). */
    @Transactional
    public BotConfigDTO getBotConfig() {
        ensureLoaded();
        return new BotConfigDTO(
                getBotSystemPrompt(),
                getBotModel(),
                getBotMaxRepliesPerHour(),
                isBotEnabled(),
                BotConfigDefaults.DEFAULT_SYSTEM_PROMPT,
                getDefaultBotModel(),
                BotConfigDefaults.DEFAULT_MAX_REPLIES_PER_HOUR,
                true);
    }

    /**
     * Cập nhật cấu hình bot; trường null nghĩa là giữ nguyên.
     *
     * @throws ApiException 400 khi prompt/model rỗng hoặc vượt giới hạn.
     */
    @Transactional
    public BotConfigDTO updateBotConfig(String systemPrompt, String model, Integer maxRepliesPerHour) {
        ensureLoaded();
        if (systemPrompt != null) {
            String normalized = systemPrompt.trim();
            if (normalized.isEmpty()) {
                throw new ApiException(400, "Prompt hệ thống không được để trống");
            }
            if (normalized.length() > BotConfigDefaults.MAX_SYSTEM_PROMPT_LENGTH) {
                throw new ApiException(400, "Prompt hệ thống tối đa "
                        + BotConfigDefaults.MAX_SYSTEM_PROMPT_LENGTH + " ký tự");
            }
            setValueInternal(KEY_BOT_SYSTEM_PROMPT, normalized);
        }
        if (model != null) {
            String normalized = model.trim();
            if (normalized.isEmpty()) {
                throw new ApiException(400, "Tên model không được để trống");
            }
            if (normalized.length() > BotConfigDefaults.MAX_MODEL_LENGTH) {
                throw new ApiException(400, "Tên model tối đa "
                        + BotConfigDefaults.MAX_MODEL_LENGTH + " ký tự");
            }
            setValueInternal(KEY_BOT_MODEL, normalized);
        }
        if (maxRepliesPerHour != null) {
            if (maxRepliesPerHour < 0 || maxRepliesPerHour > 10000) {
                throw new ApiException(400, "Giới hạn mỗi giờ phải từ 0 đến 10000 (0 = không giới hạn)");
            }
            setValueInternal(KEY_BOT_RATE_LIMIT, Integer.toString(maxRepliesPerHour));
        }
        return getBotConfig();
    }

    /** True khi model đang dùng khác model mặc định -> cần restart để áp dụng. */
    @Transactional
    public boolean isModelOverrideActive() {
        ensureLoaded();
        String value = cache.get(KEY_BOT_MODEL);
        return value != null && !value.isBlank() && !value.trim().equals(getDefaultBotModel());
    }

    private void setValueInternal(String key, String value) {
        SystemConfig config = systemConfigRepo.findById(key);
        if (config == null) {
            systemConfigRepo.persist(new SystemConfig(key, value));
        } else {
            config.setValue(value);
        }
        cache.put(key, value);
        if (KEY_BOT_ENABLED.equals(key)) {
            botEnabledCache = Boolean.parseBoolean(value);
        }
    }

    /** Nạp cache lần đầu; luôn được gọi từ method @Transactional nên session đã mở. */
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
                // DB chưa sẵn sàng: dùng mặc định thay vì làm sập request quản trị.
                LOG.warn("Không đọc được bảng system_configs, dùng giá trị mặc định", e);
                loaded = true;
            }
        }
    }

    private static long parseLong(String value) {
        if (value == null || value.isBlank()) {
            return 0L;
        }
        try {
            return Long.parseLong(value.trim());
        } catch (NumberFormatException e) {
            return 0L;
        }
    }
}
