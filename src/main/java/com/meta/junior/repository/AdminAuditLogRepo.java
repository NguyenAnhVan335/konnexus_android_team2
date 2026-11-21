package com.meta.junior.repository;

import com.meta.junior.entity.AdminAuditLog;
import io.quarkus.hibernate.orm.panache.PanacheRepositoryBase;
import jakarta.enterprise.context.ApplicationScoped;

import java.util.UUID;

/** Repository cho nhật ký thao tác quản trị. */
@ApplicationScoped
public class AdminAuditLogRepo implements PanacheRepositoryBase<AdminAuditLog, UUID> {
}
