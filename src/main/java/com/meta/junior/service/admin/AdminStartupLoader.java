package com.meta.junior.service.admin;

import io.quarkus.runtime.StartupEvent;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.event.Observes;
import jakarta.inject.Inject;
import org.jboss.logging.Logger;

/**
 * Nạp cache cấu hình hệ thống và danh sách tài khoản bị khóa ngay khi khởi động.
 * Tách riêng để việc nạp chạy qua proxy CDI (SystemConfigService.reload cần @Transactional).
 */
@ApplicationScoped
public class AdminStartupLoader {

    private static final Logger LOG = Logger.getLogger(AdminStartupLoader.class);

    @Inject
    SystemConfigService systemConfigService;

    @Inject
    BannedUserRegistry bannedUserRegistry;

    void onStart(@Observes StartupEvent event) {
        try {
            systemConfigService.reload();
            applyConfiguredBotModel();
        } catch (RuntimeException e) {
            LOG.warn("Không nạp được cấu hình hệ thống khi khởi động", e);
        }
        try {
            bannedUserRegistry.reload();
        } catch (RuntimeException e) {
            LOG.warn("Không nạp được danh sách tài khoản bị khóa khi khởi động", e);
        }
    }

    /**
     * Áp dụng model admin đã lưu trong {@code system_configs} cho LangChain4j.
     *
     * <p>Model là cấu hình runtime của extension nên chỉ đọc được một lần khi
     * tạo client AI. Ta ghi đè bằng system property ngay sau khi nạp cấu hình;
     * vì vậy đổi model cần restart BE để có hiệu lực.</p>
     */
    private void applyConfiguredBotModel() {
        String model = systemConfigService.getBotModel();
        if (model == null || model.isBlank()
                || model.equals(systemConfigService.getDefaultBotModel())) {
            return;
        }
        System.setProperty("quarkus.langchain4j.openai.chat-model.model-name", model);
        LOG.infof("Áp dụng model Charles từ system_configs: %s", model);
    }
}
