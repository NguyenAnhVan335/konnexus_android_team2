package com.meta.junior.service.admin;

import com.meta.junior.common.BotConstants;
import com.meta.junior.dto.admin.AdminStatsDTO;
import com.meta.junior.entity.User;
import com.meta.junior.repository.UserRepo;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;

import java.nio.charset.StandardCharsets;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;

/**
 * Xuất báo cáo CSV cho quản trị viên.
 *
 * <p>Định dạng an toàn cho Excel:</p>
 * <ul>
 *   <li>UTF-8 kèm BOM {@code \uFEFF} để Excel nhận đúng tiếng Việt.</li>
 *   <li>Ô chứa dấu phẩy/nháy kép/xuống dòng được bọc nháy kép và nhân đôi
 *       nháy kép bên trong.</li>
 *   <li>Chống CSV injection: ô bắt đầu bằng {@code = + - @} được thêm dấu
 *       nháy đơn phía trước để Excel không thực thi công thức.</li>
 * </ul>
 */
@ApplicationScoped
public class AdminExportService {

    private static final String LINE = "\r\n";
    private static final String BOM = "\uFEFF";
    private static final DateTimeFormatter DATE_TIME =
            DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm");

    @Inject
    UserRepo userRepo;

    @Inject
    AdminStatsService adminStatsService;

    /** CSV danh sách người dùng (không gồm tài khoản chatbot). */
    @Transactional
    public byte[] usersCsv() {
        List<User> users = userRepo
                .find("id <> ?1 order by created_at desc", BotConstants.CHARLES_BOT_ID)
                .list();

        StringBuilder csv = new StringBuilder();
        csv.append(row("ID", "Tên đăng nhập", "Email", "Vai trò", "Trạng thái",
                "Đang online", "Ngày tham gia", "Lần cuối online"));
        for (User user : users) {
            boolean banned = Boolean.TRUE.equals(user.getIs_banned());
            String status = banned
                    ? "Bị khóa"
                    : (user.is_active() ? "Hoạt động" : "Chưa xác thực");
            csv.append(row(
                    user.getId() == null ? null : user.getId().toString(),
                    user.getUsername(),
                    user.getEmail(),
                    user.getRole() == null ? null : user.getRole().name(),
                    status,
                    user.is_online() ? "Có" : "Không",
                    formatDate(user.getCreated_at()),
                    formatDate(user.getLast_seen())));
        }
        return toBytes(csv.toString());
    }

    /** CSV số liệu 30 ngày gần nhất: phần tổng hợp + chuỗi theo ngày. */
    @Transactional
    public byte[] statsCsv() {
        AdminStatsDTO stats = adminStatsService.getStats(30);
        AdminStatsDTO.Summary summary = stats.summary();

        StringBuilder csv = new StringBuilder();
        csv.append(row("Chỉ số", "Giá trị"));
        csv.append(row("Tổng người dùng", String.valueOf(summary.totalUsers())));
        csv.append(row("Đang online", String.valueOf(summary.onlineUsers())));
        csv.append(row("Người dùng mới hôm nay", String.valueOf(summary.newUsersToday())));
        csv.append(row("Tổng bài viết", String.valueOf(summary.totalPosts())));
        csv.append(row("Bài viết hôm nay", String.valueOf(summary.postsToday())));
        csv.append(row("Tổng tin nhắn", String.valueOf(summary.totalMessages())));
        csv.append(row("Tin nhắn hôm nay", String.valueOf(summary.messagesToday())));
        csv.append(row("Tổng phòng chat", String.valueOf(summary.totalRooms())));
        csv.append(row("Tổng bình luận", String.valueOf(summary.totalComments())));
        csv.append(row("Tổng cảm xúc", String.valueOf(summary.totalReactions())));
        csv.append(row("Lượt Charles trả lời", String.valueOf(stats.bot().repliesTotal())));
        csv.append(row("Token ước lượng", String.valueOf(stats.bot().estimatedTokens())));
        csv.append(LINE);

        csv.append(row("Ngày", "Người dùng mới", "Bài viết", "Tin nhắn"));
        List<AdminStatsDTO.DayCount> newUsers = stats.series().newUsers();
        List<AdminStatsDTO.DayCount> posts = stats.series().posts();
        List<AdminStatsDTO.DayCount> messages = stats.series().messages();
        int size = Math.min(newUsers.size(), Math.min(posts.size(), messages.size()));
        for (int index = 0; index < size; index++) {
            csv.append(row(
                    newUsers.get(index).date(),
                    String.valueOf(newUsers.get(index).count()),
                    String.valueOf(posts.get(index).count()),
                    String.valueOf(messages.get(index).count())));
        }
        return toBytes(csv.toString());
    }

    /**
     * Làm sạch một ô CSV: chống công thức Excel rồi bọc nháy kép nếu cần.
     * Public static để test trực tiếp các trường hợp đặc biệt.
     */
    public static String escapeCell(String value) {
        String safe = sanitizeCell(value);
        boolean mustQuote = safe.indexOf(',') >= 0
                || safe.indexOf('"') >= 0
                || safe.indexOf('\n') >= 0
                || safe.indexOf('\r') >= 0;
        if (!mustQuote) {
            return safe;
        }
        return "\"" + safe.replace("\"", "\"\"") + "\"";
    }

    /**
     * Chặn CSV injection: ô bắt đầu bằng {@code = + - @} bị thêm dấu nháy đơn.
     * Khoảng trắng đầu chuỗi bị bỏ qua để không lách được quy tắc.
     */
    public static String sanitizeCell(String value) {
        if (value == null) {
            return "";
        }
        String normalized = value.replace("\u0000", "");
        String trimmedLeading = normalized.stripLeading();
        if (!trimmedLeading.isEmpty() && "=+-@".indexOf(trimmedLeading.charAt(0)) >= 0) {
            return "'" + normalized;
        }
        return normalized;
    }

    private static String row(String... cells) {
        StringBuilder line = new StringBuilder();
        for (int index = 0; index < cells.length; index++) {
            if (index > 0) {
                line.append(',');
            }
            line.append(escapeCell(cells[index]));
        }
        return line.append(LINE).toString();
    }

    private static String formatDate(LocalDateTime value) {
        return value == null ? "" : value.format(DATE_TIME);
    }

    private static byte[] toBytes(String csv) {
        return (BOM + csv).getBytes(StandardCharsets.UTF_8);
    }
}
