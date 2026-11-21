package com.meta.junior.repository;

import com.meta.junior.entity.Announcement;
import io.quarkus.hibernate.orm.panache.PanacheRepositoryBase;
import jakarta.enterprise.context.ApplicationScoped;

import java.util.UUID;

/** Repository cho lịch sử thông báo hệ thống của admin. */
@ApplicationScoped
public class AnnouncementRepo implements PanacheRepositoryBase<Announcement, UUID> {
}
