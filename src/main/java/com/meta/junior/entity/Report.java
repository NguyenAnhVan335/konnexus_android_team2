package com.meta.junior.entity;

import com.meta.junior.common.ReportStatus;
import com.meta.junior.common.ReportTargetType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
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
 * Báo cáo vi phạm do người dùng gửi (bài viết, bình luận hoặc tài khoản).
 * Bảng mới nên không ảnh hưởng dữ liệu cũ.
 */
@Getter
@Setter
@NoArgsConstructor
@Entity
@Table(name = "reports")
public class Report {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    /** Người gửi báo cáo. */
    @Column(name = "reporter_id", nullable = false)
    private UUID reporter_id;

    /** Loại đối tượng bị báo cáo: POST, COMMENT hoặc USER. */
    @Enumerated(EnumType.STRING)
    @Column(name = "target_type", nullable = false, length = 20)
    private ReportTargetType target_type;

    /** ID của bài viết/bình luận/người dùng bị báo cáo. */
    @Column(name = "target_id", nullable = false)
    private UUID target_id;

    /** Lý do báo cáo, tối đa 500 ký tự. */
    @Column(name = "reason", nullable = false, length = 500)
    private String reason;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 20)
    private ReportStatus status = ReportStatus.PENDING;

    /** Quản trị viên xử lý báo cáo (null khi còn PENDING). */
    @Column(name = "handled_by")
    private UUID handled_by;

    @Column(name = "handled_at")
    private LocalDateTime handled_at;

    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime created_at;

    @PrePersist
    protected void onCreate() {
        if (this.created_at == null) {
            this.created_at = LocalDateTime.now();
        }
        if (this.status == null) {
            this.status = ReportStatus.PENDING;
        }
    }
}
