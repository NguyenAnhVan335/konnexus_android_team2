package com.meta.junior.service;
import com.meta.junior.common.NortificationType;
import com.meta.junior.dto.DeleteNotificationDTO;
import com.meta.junior.dto.NotificationDTO;
import com.meta.junior.dto.PageResponseDTO;
import com.meta.junior.dto.UpdateNotificationDTO;
import com.meta.junior.entity.Notification;
import com.meta.junior.entity.User;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.NotificationRepo;
import com.meta.junior.repository.UserRepo;
import io.quarkus.hibernate.orm.panache.PanacheQuery;
import io.quarkus.panache.common.Page;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import jakarta.ws.rs.ForbiddenException;
import jakarta.ws.rs.NotFoundException;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@ApplicationScoped
public class NotificationService {

    /** Số bản ghi mỗi lần flush khi gửi thông báo hàng loạt. */
    private static final int ANNOUNCEMENT_BATCH_SIZE = 200;

    /** Độ dài tối đa của nội dung thông báo hệ thống. */
    private static final int MESSAGE_MAX_LENGTH = 500;

    @Inject
    UserRepo userRepo;
    @Inject
    private NotificationRepo notiRepo;

    public PageResponseDTO<Notification> getNotifications(UUID currentUserId, int page, int size) {

        int pageIndex = Math.max(0, page);
        int pageSize = Math.min(Math.max(1, size), 50);

        Page pageable = Page.of(pageIndex, pageSize);
        PanacheQuery<Notification> query = notiRepo.getNotification(currentUserId, pageable);

        List<Notification> items = query.stream().toList();

        return PageResponseDTO.of(items, query.page().index, query.page().size, query.count(), query.pageCount());
    }

    /** Tạo thông báo tự động khi có tương tác (dùng nội bộ, không qua endpoint thủ công). */
    @Transactional
    public void notify(UUID actorId, UUID receiverId, NortificationType type, UUID postId, UUID commentId) {
        if (actorId == null || receiverId == null || actorId.equals(receiverId)) {
            return;
        }
        Notification notification = new Notification();
        notification.setReceiver_id(receiverId);
        notification.setActor_id(actorId);
        notification.setType(type);
        notification.setPost_id(postId);
        notification.setComment_id(commentId);
        notification.set_read(false);
        notification.setCreated_at(LocalDateTime.now());
        notiRepo.persist(notification);
    }

    /**
     * Tạo thông báo hệ thống (gỡ bài, khóa tài khoản, thông báo chung...) kèm nội dung.
     * Trả về null nếu không xác định được người nhận.
     */
    @Transactional
    public Notification notifySystem(UUID receiverId, UUID actorId, String message,
                                     UUID postId, UUID commentId) {
        if (receiverId == null) {
            return null;
        }
        Notification notification = new Notification();
        notification.setReceiver_id(receiverId);
        notification.setActor_id(actorId);
        notification.setType(NortificationType.SYSTEM);
        notification.setPost_id(postId);
        notification.setComment_id(commentId);
        notification.setMessage(normalizeMessage(message));
        notification.set_read(false);
        notification.setCreated_at(LocalDateTime.now());
        notiRepo.persist(notification);
        return notification;
    }

    /**
     * Gửi thông báo hệ thống cho mọi tài khoản đang active.
     * Ghi theo lô để không giữ quá nhiều entity trong persistence context.
     *
     * @return số thông báo đã tạo
     */
    @Transactional
    public int announceToActiveUsers(UUID actorId, String message) {
        String content = normalizeMessage(message);
        List<User> receivers = userRepo.find("is_active = true").list();
        int created = 0;
        for (User receiver : receivers) {
            Notification notification = new Notification();
            notification.setReceiver_id(receiver.getId());
            notification.setActor_id(actorId);
            notification.setType(NortificationType.SYSTEM);
            notification.setMessage(content);
            notification.set_read(false);
            notification.setCreated_at(LocalDateTime.now());
            notiRepo.persist(notification);
            created++;
            if (created % ANNOUNCEMENT_BATCH_SIZE == 0) {
                notiRepo.flush();
            }
        }
        notiRepo.flush();
        return created;
    }

    /** Chuẩn hóa nội dung thông báo: trim và chặn vượt 500 ký tự. */
    private String normalizeMessage(String message) {
        String normalized = message == null ? "" : message.trim();
        if (normalized.isEmpty()) {
            throw new ApiException(400, "Nội dung thông báo không được để trống");
        }
        if (normalized.length() > MESSAGE_MAX_LENGTH) {
            throw new ApiException(400, "Nội dung thông báo tối đa 500 ký tự");
        }
        return normalized;
    }

    @Transactional
    public Notification createNortification(UUID currentUserId, NotificationDTO dto) {
        User author = userRepo.findByIdOptional(dto.actor_id)
                .orElseThrow(() -> new NotFoundException("User not found."));
        User receriver = userRepo.findByIdOptional(dto.receiver_id)
                .orElseThrow(() -> new NotFoundException("User not found."));
        if (!currentUserId.equals(author.getId())){
            throw new ForbiddenException("You are not allowed to perform this action.");
        }

        Notification notification = new Notification();
        notification.setReceiver_id(dto.receiver_id);
        notification.setActor_id(dto.actor_id);
        notification.setType(dto.type);
        notification.setPost_id(dto.post_id);
        notification.setComment_id(dto.comment_id);
        notification.setMessage(dto.message);
        notification.set_read(false);
        notification.setCreated_at(LocalDateTime.now());

        notiRepo.persist(notification);
        return notification;
    }

    @Transactional
    public Notification updateNortification(UUID currentUserId, UpdateNotificationDTO dto) {
        Notification notification = notiRepo.findByIdOptional(dto.notificationId)
                .orElseThrow(() -> new NotFoundException("Nortification not found."));
        if(!currentUserId.equals(notification.getReceiver_id())){
            throw new ForbiddenException("You are not allowed to perform this action.");
        }
        notification.set_read(dto.isRead);
        return notification;
    }

    @Transactional
    public List<Notification> deleteNortifications(UUID currentUserId, DeleteNotificationDTO dto) {
        List<Notification> result = new ArrayList<>();
        for (UUID targetId : dto.target) {

            Notification notification = notiRepo.findByIdOptional(targetId)
                    .orElseThrow(() ->
                            new NotFoundException("Nortification not found.")
                    );

            if (!currentUserId.equals(notification.getReceiver_id())) {
                throw new ForbiddenException(
                        "You are not allowed to perform this action."
                );
            }
            result.add(notification);
            notiRepo.delete(notification);
        }
        return result;
    }
}
