package com.meta.junior.entity;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Bài viết được người dùng lưu lại. Mỗi cặp (user, post) chỉ có một bản ghi.
 */
@Getter
@Setter
@NoArgsConstructor
@Entity
@Table(name = "post_bookmarks",
        uniqueConstraints = @UniqueConstraint(
                name = "uk_post_bookmarks_pair",
                columnNames = {"user_id", "post_id"}))
public class PostBookmark {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(name = "user_id", nullable = false)
    private UUID user_id;

    @Column(name = "post_id", nullable = false)
    private UUID post_id;

    @Column(name = "created_at")
    private LocalDateTime created_at;
}
