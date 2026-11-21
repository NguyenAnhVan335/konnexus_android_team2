package com.meta.junior.repository;

import com.meta.junior.entity.SystemConfig;
import io.quarkus.hibernate.orm.panache.PanacheRepositoryBase;
import jakarta.enterprise.context.ApplicationScoped;

/** Repository cho bảng cấu hình hệ thống (khóa chính là String). */
@ApplicationScoped
public class SystemConfigRepo implements PanacheRepositoryBase<SystemConfig, String> {
}
