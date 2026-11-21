package com.meta.junior.entity;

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
@Table(name = "messages")
public class Message {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @Column(name = "conversation_id")
    private UUID conversation_id;
    @Column(name = "user_id")
    private UUID user_id;
    @Column(name = "content", columnDefinition = "TEXT")
    private String content;
    @Column(name = "attachment_url")
    private String attachment_url;
    @Column(name = "created_at")
    private LocalDateTime created_at;

    /**
     * Loại tin nhắn: null/"TEXT" là tin thường, "SYSTEM" là thông báo hệ thống
     * trong nhóm (thêm/xóa/rời/đổi tên...). Nullable vì bảng đã có dữ liệu cũ.
     */
    @Column(name = "message_type")
    private String message_type;

    /**
     * Thời điểm chỉnh sửa gần nhất; null nếu tin chưa từng được sửa.
     * Nullable vì bảng đã có dữ liệu cũ.
     */
    @Column(name = "edited_at")
    private LocalDateTime edited_at;

    /**
     * Đánh dấu tin đã bị thu hồi (nội dung/ảnh đã xoá). Dùng Boolean thay vì
     * primitive vì các hàng cũ sẽ có NULL sau khi Hibernate thêm cột.
     */
    @Column(name = "is_recalled")
    private Boolean is_recalled;

    /**
     * Tin nhắn được trả lời (cùng hội thoại). Nullable.
     */
    @Column(name = "reply_to_id")
    private UUID reply_to_id;

}
