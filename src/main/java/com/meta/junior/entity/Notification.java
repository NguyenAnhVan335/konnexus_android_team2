package com.meta.junior.entity;


import com.fasterxml.jackson.annotation.JsonProperty;
import com.meta.junior.common.NortificationType;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDateTime;
import java.util.UUID;

@Getter
@Setter
@NoArgsConstructor
@Entity
@Table(name = "notifications")
public class Notification {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(name = "receiver_id")
    private  UUID receiver_id;

    @Column(name = "actor_id")
    private UUID actor_id;

    @Column(name = "type", nullable = false)
    @Enumerated(EnumType.STRING)
    private NortificationType type;

    @Column(name = "post_id")
    private UUID post_id;

    @Column(name = "comment_id")
    private UUID comment_id;

    @Column(name = "is_read")
    @JsonProperty("is_read")
    private boolean is_read;

    @Column(name = "created_at")
    private LocalDateTime created_at;

    /**
     * Nội dung thông báo hệ thống (nullable).
     * Dùng columnDefinition TEXT và không đặt nullable=false vì bảng notifications
     * đã có dữ liệu cũ do Hibernate `update` quản lý schema.
     */
    @Column(name = "message", columnDefinition = "TEXT")
    @JsonProperty("message")
    private String message;
}
