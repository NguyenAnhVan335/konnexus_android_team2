package com.meta.junior.dto;

import java.time.LocalDate;

/**
 * Dữ liệu cập nhật hồ sơ. Các trường mở rộng (note/birthday/address/gender)
 * tương ứng với cột đã có trong entity {@code User}; giá trị null nghĩa là xoá.
 */
public class UpdateProfileDTO {
    public String username;
    public String email;
    public String avatar_url;
    public String note;
    public LocalDate birthday;
    public String address;
    public String gender;
}

