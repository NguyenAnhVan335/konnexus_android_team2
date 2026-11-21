package com.meta.junior.common.util;

import java.time.LocalDate;
import java.time.ZoneId;

/**
 * Chuyển giá trị ngày trả về từ truy vấn {@code cast(x as date)}.
 * H2 trả java.sql.Date còn PostgreSQL trả LocalDate nên cần chuẩn hóa.
 */
public final class DateStatsUtils {

    private DateStatsUtils() {
    }

    public static LocalDate toLocalDate(Object value) {
        if (value instanceof LocalDate localDate) {
            return localDate;
        }
        if (value instanceof java.sql.Date sqlDate) {
            return sqlDate.toLocalDate();
        }
        if (value instanceof java.util.Date date) {
            return date.toInstant().atZone(ZoneId.systemDefault()).toLocalDate();
        }
        return null;
    }
}
