package com.meta.junior.service.admin;

import com.meta.junior.dto.PageResponseDTO;
import com.meta.junior.dto.admin.AnnouncementHistoryDTO;
import com.meta.junior.entity.Announcement;
import com.meta.junior.entity.User;
import com.meta.junior.repository.AnnouncementRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.NotificationService;
import io.quarkus.hibernate.orm.panache.PanacheQuery;
import io.quarkus.panache.common.Page;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * Gửi thông báo hệ thống và lưu lịch sử vào bảng {@code announcements}.
 */
@ApplicationScoped
public class AnnouncementService {

    @Inject
    AnnouncementRepo announcementRepo;

    @Inject
    UserRepo userRepo;

    @Inject
    NotificationService notificationService;

    /**
     * Gửi thông báo SYSTEM cho mọi user active rồi lưu lịch sử.
     *
     * @return số người dùng đã nhận thông báo
     */
    @Transactional
    public int announce(UUID adminId, String message) {
        String normalized = message == null ? "" : message.trim();
        int recipients = notificationService.announceToActiveUsers(adminId, normalized);
        announcementRepo.persist(new Announcement(adminId, normalized, recipients));
        return recipients;
    }

    /** Lịch sử thông báo, mới nhất trước, kèm username admin gửi. */
    @Transactional
    public PageResponseDTO<AnnouncementHistoryDTO> getHistory(int page, int size) {
        int safePage = Math.max(0, page);
        int safeSize = size <= 0 ? 20 : Math.min(size, 100);

        PanacheQuery<Announcement> query =
                announcementRepo.find("order by created_at desc, id desc");
        long total = query.count();
        List<Announcement> rows = query.page(Page.of(safePage, safeSize)).list();

        Set<UUID> adminIds = rows.stream()
                .map(Announcement::getAdmin_id)
                .filter(Objects::nonNull)
                .collect(Collectors.toSet());
        Map<UUID, String> usernames = new HashMap<>();
        if (!adminIds.isEmpty()) {
            for (User user : userRepo.find("id in ?1", adminIds).list()) {
                usernames.put(user.getId(), user.getUsername());
            }
        }

        List<AnnouncementHistoryDTO> items = rows.stream()
                .map(item -> new AnnouncementHistoryDTO(
                        item.getId(),
                        item.getAdmin_id(),
                        usernames.get(item.getAdmin_id()),
                        item.getMessage(),
                        item.getRecipients(),
                        item.getCreated_at()))
                .toList();
        int totalPages = total == 0 ? 0 : (int) ((total + safeSize - 1) / safeSize);
        return PageResponseDTO.of(items, safePage, safeSize, total, totalPages);
    }
}
