package com.meta.junior.service.admin;

import com.meta.junior.common.NortificationType;
import com.meta.junior.repository.NotificationRepo;
import io.quarkus.narayana.jta.QuarkusTransaction;
import io.quarkus.runtime.StartupEvent;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.event.Observes;
import jakarta.inject.Inject;
import jakarta.persistence.EntityManager;
import org.eclipse.microprofile.config.inject.ConfigProperty;
import org.jboss.logging.Logger;

import java.util.Arrays;
import java.util.List;
import java.util.stream.Collectors;

/**
 * Sửa ràng buộc CHECK trên cột {@code notifications.type} khi nâng cấp từ DB cũ.
 *
 * <p>Hibernate {@code update} không sửa lại ràng buộc CHECK đã tồn tại, nên các
 * database tạo trước khi thêm {@link NortificationType#SYSTEM} vẫn giữ ràng buộc
 * cũ chỉ chấp nhận 5 kiểu tương tác. Khi đó mọi thao tác tạo thông báo SYSTEM
 * (gỡ bài, khóa tài khoản, thông báo hệ thống...) đều vấp lỗi check constraint
 * và trả HTTP 500.</p>
 */
@ApplicationScoped
public class NotificationTypeConstraintMigration {

    private static final Logger LOG = Logger.getLogger(NotificationTypeConstraintMigration.class);

    @Inject
    NotificationRepo notificationRepo;

    /** DB kind từ cấu hình; chỉ chạy di trú trên PostgreSQL. */
    @ConfigProperty(name = "quarkus.datasource.db-kind", defaultValue = "")
    String dbKind;

    void onStart(@Observes StartupEvent event) {
        if (!"postgresql".equalsIgnoreCase(dbKind)) {
            return;
        }
        try {
            migrate();
        } catch (Exception e) {
            // Không chặn khởi động nếu việc kiểm tra/sửa ràng buộc thất bại.
            LOG.warn("Không thể cập nhật ràng buộc notifications.type", e);
        }
    }

    private void migrate() {
        QuarkusTransaction.requiringNew().run(() -> {
            EntityManager em = notificationRepo.getEntityManager();

            @SuppressWarnings("unchecked")
            List<Object[]> rows = em.createNativeQuery(
                            "select conname, pg_get_constraintdef(oid) " +
                            "from pg_constraint " +
                            "where conrelid = 'notifications'::regclass " +
                            "  and contype = 'c' " +
                            "  and pg_get_constraintdef(oid) ilike '%type%'",
                            Object[].class)
                    .getResultList();

            String values = Arrays.stream(NortificationType.values())
                    .map(NortificationType::name)
                    .map(name -> "'" + name + "'")
                    .collect(Collectors.joining(", "));

            boolean fixed = false;
            for (Object[] row : rows) {
                String name = (String) row[0];
                String definition = row[1] == null ? "" : row[1].toString();
                if (containsAllEnumValues(definition)) {
                    continue;
                }
                em.createNativeQuery("alter table notifications drop constraint if exists " + name)
                        .executeUpdate();
                em.createNativeQuery("alter table notifications add constraint " + name
                                + " check (type in (" + values + "))")
                        .executeUpdate();
                fixed = true;
            }
            if (fixed) {
                LOG.info("Đã cập nhật ràng buộc notifications.type để hỗ trợ thông báo SYSTEM.");
            }
        });
    }

    /** Ràng buộc đã chứa đủ mọi giá trị của enum hiện tại hay chưa. */
    private static boolean containsAllEnumValues(String definition) {
        for (NortificationType type : NortificationType.values()) {
            if (!definition.contains("'" + type.name() + "'")) {
                return false;
            }
        }
        return true;
    }
}
