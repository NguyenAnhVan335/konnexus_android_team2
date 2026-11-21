package com.meta.junior.dto;

/** Đặt lại mật khẩu bằng token trong email (`POST /api/auth/reset-password`). */
public class ResetPasswordRequestDTO {
    public String token;
    public String new_password;
}
