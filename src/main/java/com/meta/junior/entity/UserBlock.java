package com.meta.junior.entity;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Quan hệ chặn một chiều: {@code blocker_id} không muốn thấy/nhận tương tác
 * từ {@code blocked_id}. Mỗi cặp chỉ có một bản ghi.
 */
@Getter
@Setter
@NoArgsConstructor
@Entity
@Table(name = "user_blocks",
        uniqueConstraints = @UniqueConstraint(
                name = "uk_user_blocks_pair",
                columnNames = {"blocker_id", "blocked_id"}))
public class UserBlock {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(name = "blocker_id", nullable = false)
    private UUID blocker_id;

    @Column(name = "blocked_id", nullable = false)
    private UUID blocked_id;

    @Column(name = "created_at")
    private LocalDateTime created_at;
}
