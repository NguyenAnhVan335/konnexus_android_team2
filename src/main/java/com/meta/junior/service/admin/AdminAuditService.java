package com.meta.junior.service.admin;

import com.meta.junior.dto.PageResponseDTO;
import com.meta.junior.dto.admin.AdminAuditLogDTO;
import com.meta.junior.entity.AdminAuditLog;
import com.meta.junior.entity.User;
import com.meta.junior.repository.AdminAuditLogRepo;
import com.meta.junior.repository.UserRepo;
import io.quarkus.hibernate.orm.panache.PanacheQuery;
import io.quarkus.panache.common.Page;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;

import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * Ghi và đọc nhật ký thao tác của quản trị viên.
 * Mọi endpoint ghi dưới /api/admin đều gọi {@link #log} để truy vết.
 */
@ApplicationScoped
public class AdminAuditService {

    private static final int DETAIL_MAX_LENGTH = 2000;

    @Inject
    AdminAuditLogRepo adminAuditLogRepo;

    @Inject
    UserRepo userRepo;

    /**
     * Ghi một dòng nhật ký. Chạy trong transaction hiện tại (nếu có) nên nếu
     * thao tác chính rollback thì nhật ký cũng không bị ghi lệch.
     */
    @Transactional
    public void log(UUID adminId, String action, String targetType, String targetId, String detail) {
        AdminAuditLog entry = new AdminAuditLog();
        entry.setAdmin_id(adminId);
        entry.setAction(action);
        entry.setTarget_type(targetType);
        entry.setTarget_id(targetId);
        entry.setDetail(truncate(detail));
        entry.setCreated_at(LocalDateTime.now());
        adminAuditLogRepo.persist(entry);
    }

    /** Danh sách nhật ký mới nhất trước, kèm username của admin thực hiện. */
    @Transactional
    public PageResponseDTO<AdminAuditLogDTO> getAuditLogs(int page, int size) {
        int safePage = Math.max(0, page);
        int safeSize = size <= 0 ? 20 : Math.min(size, 100);

        PanacheQuery<AdminAuditLog> query = adminAuditLogRepo.find("order by created_at desc, id desc");
        long total = query.count();
        List<AdminAuditLog> logs = query.page(Page.of(safePage, safeSize)).list();

        Set<UUID> adminIds = logs.stream()
                .map(AdminAuditLog::getAdmin_id)
                .filter(Objects::nonNull)
                .collect(Collectors.toSet());
        Map<UUID, String> usernames = new HashMap<>();
        if (!adminIds.isEmpty()) {
            for (User user : userRepo.find("id in ?1", adminIds).list()) {
                usernames.put(user.getId(), user.getUsername());
            }
        }

        List<AdminAuditLogDTO> items = logs.stream()
                .map(entry -> new AdminAuditLogDTO(
                        entry.getId(),
                        entry.getAdmin_id(),
                        usernames.get(entry.getAdmin_id()),
                        entry.getAction(),
                        entry.getTarget_type(),
                        entry.getTarget_id(),
                        entry.getDetail(),
                        entry.getCreated_at()))
                .toList();

        int totalPages = total == 0 ? 0 : (int) ((total + safeSize - 1) / safeSize);
        return PageResponseDTO.of(items, safePage, safeSize, total, totalPages);
    }

    private static String truncate(String detail) {
        if (detail == null || detail.length() <= DETAIL_MAX_LENGTH) {
            return detail;
        }
        return detail.substring(0, DETAIL_MAX_LENGTH);
    }
}
