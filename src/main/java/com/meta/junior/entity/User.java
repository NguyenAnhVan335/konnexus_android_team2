package com.meta.junior.entity;

import com.fasterxml.jackson.annotation.JsonProperty;
import com.meta.junior.common.SystemRole;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.UUID;

@NoArgsConstructor
@Getter
@Setter
@Entity
@Table(name = "users")
public class User {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @Column(name = "username", unique = true)
    private String username;
    @Column(name = "email", unique = true)
    private String email;
    @Column(name = "password")
    @JsonProperty(access = JsonProperty.Access.WRITE_ONLY)
    private String password;
    @Enumerated(EnumType.STRING)
    @Column(name = "role", nullable = false)
    private SystemRole role = SystemRole.USER;
    @Column(name = "avatar_url")
    private String avatar_url;
    @Column(name = "is_online")
    @JsonProperty("is_online")
    private boolean is_online;
    @Column(name = "last_seen")
    private LocalDateTime last_seen;
    @Column(name = "created_at")
    private LocalDateTime created_at;
    //Tieu su cho nguoi dung
    @Column(name = "note")
    private String note;
    @Column(name = "birthday")
    private LocalDate birthday;
    @Column(name = "address")
    private String address;
    @Column(name = "gender")
    private String gender;
    @Column(name = "is_active")
    private boolean is_active = true;

    /**
     * Cờ khóa tài khoản do quản trị viên đặt.
     * Dùng Boolean (wrapper) + default false ở DB vì bảng users đã có dữ liệu cũ;
     * hàng cũ sẽ nhận giá trị false thay vì NULL gây lỗi khi load.
     */
    @Column(name = "is_banned", columnDefinition = "boolean default false not null")
    @JsonProperty("is_banned")
    private Boolean is_banned = Boolean.FALSE;

    @Column(name = "verification_token")
    @JsonProperty(access = JsonProperty.Access.WRITE_ONLY)
    private String verification_token;

    /**
     * Token đặt lại mật khẩu và hạn sử dụng (30 phút).
     * Hai cột mới trên bảng users đã có dữ liệu nên để nullable.
     */
    @Column(name = "reset_token")
    @JsonProperty(access = JsonProperty.Access.WRITE_ONLY)
    private String reset_token;

    @Column(name = "reset_token_expiry")
    @JsonProperty(access = JsonProperty.Access.WRITE_ONLY)
    private LocalDateTime reset_token_expiry;

}
