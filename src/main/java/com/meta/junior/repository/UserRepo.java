package com.meta.junior.repository;


import com.meta.junior.common.BotConstants;
import com.meta.junior.common.util.DateStatsUtils;
import com.meta.junior.entity.User;
import io.quarkus.hibernate.orm.panache.PanacheRepositoryBase;
import jakarta.enterprise.context.ApplicationScoped;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@ApplicationScoped
public class UserRepo implements PanacheRepositoryBase<User, UUID> {

    /** Số tài khoản tạo mới trong hôm nay (không tính chatbot). */
    public long countNewUsersToday() {
        LocalDate today = LocalDate.now();
        return count("created_at between ?1 and ?2 and id <> ?3",
                today.atStartOfDay(), today.atTime(LocalTime.MAX), BotConstants.CHARLES_BOT_ID);
    }

    /**
     * Đếm số tài khoản tạo mới theo từng ngày trong {@code days} ngày gần nhất.
     * GROUP BY ngay trong DB nên không kéo cả bảng users về RAM.
     */
    public Map<LocalDate, Long> countNewUsersByDay(int days) {
        LocalDate firstDay = LocalDate.now().minusDays(Math.max(1, days) - 1L);
        List<Object[]> rows = getEntityManager()
                .createQuery("select cast(u.created_at as date), count(u) from User u "
                        + "where u.created_at >= :since and u.id <> :botId "
                        + "group by cast(u.created_at as date)", Object[].class)
                .setParameter("since", firstDay.atStartOfDay())
                .setParameter("botId", BotConstants.CHARLES_BOT_ID)
                .getResultList();

        Map<LocalDate, Long> byDay = new HashMap<>();
        for (Object[] row : rows) {
            LocalDate day = DateStatsUtils.toLocalDate(row[0]);
            if (day != null) {
                byDay.put(day, ((Number) row[1]).longValue());
            }
        }
        return byDay;
    }
}
