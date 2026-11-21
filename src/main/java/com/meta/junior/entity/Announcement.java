package com.meta.junior.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Lịch sử thông báo hệ thống do admin gửi.
 *
 * <p>Bảng mới ({@code announcements}) nên không ảnh hưởng dữ liệu cũ. Mỗi lần
 * gửi lưu lại nội dung + số người nhận để màn quản trị hiển thị lại.</p>
 */
@Getter
@Setter
@NoArgsConstructor
@Entity
@Table(name = "announcements")
public class Announcement {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    /** Admin gửi thông báo. */
    @Column(name = "admin_id", nullable = false)
    private UUID admin_id;

    /** Nội dung thông báo (tối đa 500 ký tự như NotificationService). */
    @Column(name = "message", nullable = false, length = 500)
    private String message;

    /** Số người dùng đã nhận thông báo tại thời điểm gửi. */
    @Column(name = "recipients", nullable = false)
    private int recipients;

    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime created_at;

    public Announcement(UUID adminId, String message, int recipients) {
        this.admin_id = adminId;
        this.message = message;
        this.recipients = recipients;
    }

    @PrePersist
    protected void onCreate() {
        if (this.created_at == null) {
            this.created_at = LocalDateTime.now();
        }
    }
}
