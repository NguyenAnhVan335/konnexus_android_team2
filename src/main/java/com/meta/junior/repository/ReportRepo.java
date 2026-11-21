package com.meta.junior.repository;

import com.meta.junior.common.ReportStatus;
import com.meta.junior.common.ReportTargetType;
import com.meta.junior.entity.Report;
import io.quarkus.hibernate.orm.panache.PanacheQuery;
import io.quarkus.hibernate.orm.panache.PanacheRepositoryBase;
import io.quarkus.panache.common.Page;
import jakarta.enterprise.context.ApplicationScoped;

import java.util.UUID;

/** Repository cho báo cáo vi phạm. */
@ApplicationScoped
public class ReportRepo implements PanacheRepositoryBase<Report, UUID> {

    /** Kiểm tra người dùng đã báo cáo cùng đối tượng và báo cáo còn chờ xử lý hay chưa. */
    public boolean existsPending(UUID reporterId, ReportTargetType targetType, UUID targetId) {
        return count("reporter_id = ?1 and target_type = ?2 and target_id = ?3 and status = ?4",
                reporterId, targetType, targetId, ReportStatus.PENDING) > 0;
    }

    /** Danh sách báo cáo cho admin; status null nghĩa là lấy tất cả. */
    public PanacheQuery<Report> findForAdmin(ReportStatus status, Page page) {
        return findForAdmin(status, null, page);
    }

    /**
     * Danh sách báo cáo cho admin có lọc thêm loại đối tượng bị báo cáo.
     * status/targetType null nghĩa là không lọc theo tiêu chí đó.
     */
    public PanacheQuery<Report> findForAdmin(ReportStatus status, ReportTargetType targetType, Page page) {
        StringBuilder hql = new StringBuilder("1 = 1");
        java.util.Map<String, Object> params = new java.util.HashMap<>();
        if (status != null) {
            hql.append(" and status = :status");
            params.put("status", status);
        }
        if (targetType != null) {
            hql.append(" and target_type = :targetType");
            params.put("targetType", targetType);
        }
        hql.append(" order by created_at desc, id desc");
        return find(hql.toString(), params).page(page);
    }

    /** Số báo cáo nhắm trực tiếp vào tài khoản người dùng. */
    public long countReportsAgainstUser(UUID userId) {
        return count("target_type = ?1 and target_id = ?2", ReportTargetType.USER, userId);
    }

    /** Số báo cáo nhắm vào bài viết do người dùng sở hữu (kể cả bài đã xóa mềm). */
    public long countReportsOnUserPosts(UUID userId) {
        return getEntityManager()
                .createQuery("select count(r) from Report r, Post p "
                        + "where r.target_type = :type and r.target_id = p.id and p.author.id = :userId",
                        Long.class)
                .setParameter("type", ReportTargetType.POST)
                .setParameter("userId", userId)
                .getSingleResult();
    }

    /** Số báo cáo nhắm vào bình luận do người dùng sở hữu (kể cả bình luận đã xóa). */
    public long countReportsOnUserComments(UUID userId) {
        return getEntityManager()
                .createQuery("select count(r) from Report r, PostComment c "
                        + "where r.target_type = :type and r.target_id = c.id and c.author.id = :userId",
                        Long.class)
                .setParameter("type", ReportTargetType.COMMENT)
                .setParameter("userId", userId)
                .getSingleResult();
    }

    /** Số báo cáo người dùng đã gửi. */
    public long countReportsByReporter(UUID reporterId) {
        return count("reporter_id = ?1", reporterId);
    }
}
