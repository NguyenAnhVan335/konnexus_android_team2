package com.meta.junior.entity;

import com.meta.junior.common.GroupRole;
import com.meta.junior.dto.chat.user.ParticipantDTO;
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
@Table(name = "participants")
public class Participant{
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @Column(name = "conversation_id")
    private UUID conversation_id;
    @Column(name = "user_id")
    private UUID user_id;
    @Enumerated(EnumType.STRING)
    @Column(name = "role", nullable = false)
    private GroupRole group_role = GroupRole.MEMBER;

    /**
     * Mốc thời gian người dùng đã đọc hết tin nhắn trong hội thoại.
     * Nullable vì bảng đã có dữ liệu cũ; khi gặp null, service coi như đã đọc hết
     * và khởi tạo lại bằng thời điểm hiện tại.
     */
    @Column(name = "last_read_at")
    private LocalDateTime last_read_at;

    /**
     * Thời điểm vào nhóm, dùng để chọn quản trị viên kế nhiệm khi ADMIN cuối
     * cùng rời nhóm. Nullable vì bảng đã có dữ liệu cũ (coi như vào sớm nhất).
     */
    @Column(name = "joined_at")
    private LocalDateTime joined_at;

    /**
     * Người dùng tắt thông báo tin mới của hội thoại. Boolean nullable vì
     * bảng đã có dữ liệu cũ (coi như chưa tắt).
     */
    @Column(name = "muted")
    private Boolean muted;

    /**
     * Ghim hội thoại lên đầu danh sách. Boolean nullable (dữ liệu cũ = chưa ghim).
     */
    @Column(name = "pinned")
    private Boolean pinned;


    public Participant(GroupRole group_role, UUID user_id, UUID conversation_id) {
        this.group_role = group_role;
        this.user_id = user_id;
        this.conversation_id = conversation_id;
        this.joined_at = LocalDateTime.now();
    }

    public Participant(GroupRole group_role, UUID user_id, UUID conversation_id, LocalDateTime last_read_at) {
        this.group_role = group_role;
        this.user_id = user_id;
        this.conversation_id = conversation_id;
        this.last_read_at = last_read_at;
        this.joined_at = last_read_at;
    }

    public void map(ParticipantDTO dto){
        this.id = null;
        this.conversation_id = dto.getConversation_id();
        this.user_id = dto.getUser_id();
        this.group_role = GroupRole.MEMBER;
        this.last_read_at = LocalDateTime.now();
        this.joined_at = this.last_read_at;
    }
}
