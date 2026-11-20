package com.meta.junior.common.util;

/**
 * Utility hỗ trợ xử lý và chuẩn hóa chuỗi cho các câu truy vấn SQL / HQL
 */
public final class SqlUtils {

    private SqlUtils() {
        // Utility class - ngăn ngừa khởi tạo đối tượng
    }

    /** Ký tự escape dùng trong mệnh đề LIKE (tránh '\' vì dễ bị hiểu nhầm trong text block). */
    public static final char LIKE_ESCAPE_CHAR = '!';

    /**
     * Escape các ký tự wildcard đặc biệt trong câu truy vấn LIKE của SQL.
     * Dùng ký tự '!' làm escape (thay cho '\') để không xung đột với text block Java:
     * 1. Ký tự '!' -> '!!' (bắt buộc escape đầu tiên, nếu không sẽ escape lẫn nhau)
     * 2. Ký tự '%' -> '!%' (đại diện cho 0 hoặc nhiều ký tự bất kỳ)
     * 3. Ký tự '_' -> '!_' (đại diện cho 1 ký tự bất kỳ)
     *
     * @param input Chuỗi đầu vào của người dùng
     * @return Chuỗi đã được escape an toàn để dùng với LIKE :param ESCAPE '!'
     */
    public static String escapeLike(String input) {
        if (input == null) {
            return "";
        }
        return input
                .replace("!", "!!")
                .replace("%", "!%")
                .replace("_", "!_");
    }
}
