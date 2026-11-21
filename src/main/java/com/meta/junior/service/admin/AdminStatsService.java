package com.meta.junior.service.admin;

import com.meta.junior.dto.admin.AdminStatsDTO;
import com.meta.junior.entity.User;
import com.meta.junior.repository.HashtagRepo;
import com.meta.junior.repository.PostCommentRepo;
import com.meta.junior.repository.PostReactionRepo;
import com.meta.junior.repository.PostRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.ConversationService;
import com.meta.junior.service.MessageService;
import com.meta.junior.service.PresenceService;
import com.meta.junior.service.UserService;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;

import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Tổng hợp thống kê thật cho trang quản trị.
 *
 * Mọi số liệu lấy trực tiếp từ DB; chuỗi theo ngày dùng GROUP BY
 * `cast(x as date)` ngay trong DB nên không kéo cả bảng vào RAM.
 * Kết quả chạy được trên cả PostgreSQL và H2 (test).
 */
@ApplicationScoped
public class AdminStatsService {

    private static final DateTimeFormatter DAY_FORMAT = DateTimeFormatter.ofPattern("dd/MM");
    private static final int MAX_DAYS = 90;
    private static final int TOP_LIMIT = 5;

    @Inject
    UserService userService;

    @Inject
    UserRepo userRepo;

    @Inject
    PostRepo postRepo;

    @Inject
    HashtagRepo hashtagRepo;

    @Inject
    PostCommentRepo postCommentRepo;

    @Inject
    PostReactionRepo postReactionRepo;

    @Inject
    MessageService messageService;

    @Inject
    ConversationService conversationService;

    @Inject
    PresenceService presenceService;

    @Inject
    SystemConfigService systemConfigService;

    /**
     * @param days số ngày của chuỗi thống kê (FE dùng 7 hoặc 30); giá trị
     *             không hợp lệ quy về 7, tối đa 90 ngày
     */
    @Transactional
    public AdminStatsDTO getStats(int days) {
        int window = days > 0 ? Math.min(days, MAX_DAYS) : 7;

        // Dọn trạng thái online hết hạn trước khi đếm để số online phản ánh đúng.
        presenceService.expireStalePresence();

        AdminStatsDTO.Summary summary = new AdminStatsDTO.Summary(
                userService.countAllUsers(),
                userService.countOnlineUsers(),
                userRepo.countNewUsersToday(),
                postRepo.countActivePosts(),
                postRepo.countPostsToday(),
                messageService.countAllMessages(),
                messageService.countMessagesToday(),
                conversationService.countAllConversations(),
                postCommentRepo.count("isDeleted = false"),
                postReactionRepo.count());

        AdminStatsDTO.Series series = new AdminStatsDTO.Series(
                buildSeries(userRepo.countNewUsersByDay(window), window),
                buildSeries(postRepo.countPostsByDay(window), window),
                buildSeries(messageService.countMessagesByDay(window), window));

        return new AdminStatsDTO(
                summary,
                series,
                buildTopHashtags(),
                buildTopUsers(),
                new AdminStatsDTO.BotInfo(
                        systemConfigService.isBotEnabled(),
                        systemConfigService.getLong(SystemConfigService.KEY_BOT_REPLIES),
                        systemConfigService.getLong(SystemConfigService.KEY_BOT_ESTIMATED_TOKENS)));
    }

    /** Top hashtag theo usage_count (5 hashtag). */
    private List<AdminStatsDTO.TagCount> buildTopHashtags() {
        List<AdminStatsDTO.TagCount> topHashtags = new ArrayList<>();
        for (Object[] row : hashtagRepo.findTopUsage(TOP_LIMIT)) {
            topHashtags.add(new AdminStatsDTO.TagCount((String) row[0], ((Number) row[1]).longValue()));
        }
        return topHashtags;
    }

    /** Top người dùng theo tổng số bài viết + tin nhắn (5 người), bỏ qua bot. */
    private List<AdminStatsDTO.TopUser> buildTopUsers() {
        Map<UUID, Long> postCounts = new HashMap<>();
        for (Object[] row : postRepo.findTopAuthors(TOP_LIMIT * 2)) {
            postCounts.put((UUID) row[0], ((Number) row[2]).longValue());
        }
        Map<UUID, Long> messageCounts = messageService.findTopSenderCounts(TOP_LIMIT * 2);

        Set<UUID> candidateIds = new LinkedHashSet<>(postCounts.keySet());
        candidateIds.addAll(messageCounts.keySet());
        List<UUID> ranked = candidateIds.stream()
                .sorted(Comparator.comparingLong((UUID id) ->
                                postCounts.getOrDefault(id, 0L) + messageCounts.getOrDefault(id, 0L))
                        .reversed())
                .limit(TOP_LIMIT)
                .toList();

        Map<UUID, String> usernames = new HashMap<>();
        if (!ranked.isEmpty()) {
            for (User user : userRepo.find("id in ?1", ranked).list()) {
                usernames.put(user.getId(), user.getUsername());
            }
        }

        List<AdminStatsDTO.TopUser> topUsers = new ArrayList<>(ranked.size());
        for (UUID id : ranked) {
            topUsers.add(new AdminStatsDTO.TopUser(
                    id,
                    usernames.getOrDefault(id, "unknown"),
                    postCounts.getOrDefault(id, 0L),
                    messageCounts.getOrDefault(id, 0L)));
        }
        return topUsers;
    }

    /** Chuyển map ngày -> số lượng thành danh sách đủ {@code days} ngày, ngày trống = 0. */
    private List<AdminStatsDTO.DayCount> buildSeries(Map<LocalDate, Long> byDay, int days) {
        List<AdminStatsDTO.DayCount> series = new ArrayList<>(days);
        LocalDate today = LocalDate.now();
        for (int i = days - 1; i >= 0; i--) {
            LocalDate day = today.minusDays(i);
            series.add(new AdminStatsDTO.DayCount(
                    day.format(DAY_FORMAT),
                    byDay == null ? 0L : byDay.getOrDefault(day, 0L)));
        }
        return series;
    }
}
