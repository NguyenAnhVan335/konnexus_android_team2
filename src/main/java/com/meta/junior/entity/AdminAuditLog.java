package com.meta.junior.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Nhật ký thao tác ghi của quản trị viên (khóa/mở khóa, đổi vai trò, xóa phòng...).
 * Mọi thao tác ghi qua /api/admin đều ghi một bản ghi ở đây để truy vết.
 */
@Getter
@Setter
@NoArgsConstructor
@Entity
@Table(name = "admin_audit_logs")
public class AdminAuditLog {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    /** UUID của quản trị viên thực hiện thao tác. */
    @Column(name = "admin_id")
    private UUID admin_id;

    /** Mã thao tác, ví dụ BAN_USER, UNBAN_USER, UPDATE_ROLE, DELETE_ROOM. */
    @Column(name = "action", nullable = false, length = 64)
    private String action;

    /** Loại đối tượng bị tác động: USER, CONVERSATION, SYSTEM_CONFIG... */
    @Column(name = "target_type", length = 64)
    private String target_type;

    /** ID đối tượng bị tác động dạng chuỗi (UUID hoặc tên khóa cấu hình). */
    @Column(name = "target_id", length = 100)
    private String target_id;

    /** Chi tiết thao tác (nullable, TEXT). */
    @Column(name = "detail", columnDefinition = "TEXT")
    private String detail;

    @Column(name = "created_at")
    private LocalDateTime created_at;
}
