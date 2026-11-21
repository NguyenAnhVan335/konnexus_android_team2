package com.meta.junior.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Cấu hình hệ thống dạng key/value (ví dụ {@code bot.enabled}).
 * Khóa chính là chuỗi nên không cần sinh UUID; bảng do Hibernate tạo tự động.
 */
@Getter
@Setter
@NoArgsConstructor
@Entity
@Table(name = "system_configs")
public class SystemConfig {

    /** Tên khóa cấu hình; đặt tên cột config_key để tránh từ khóa SQL "key". */
    @Id
    @Column(name = "config_key", length = 100, nullable = false)
    private String key;

    /** Giá trị cấu hình (chuỗi); cột TEXT để chứa được giá trị dài. */
    @Column(name = "config_value", columnDefinition = "TEXT")
    private String value;

    public SystemConfig(String key, String value) {
        this.key = key;
        this.value = value;
    }
}
