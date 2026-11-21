package com.meta.junior.dto.admin;

import java.util.List;
import java.util.UUID;

/**
 * Dữ liệu thống kê trang quản trị: số liệu tổng hợp, chuỗi theo ngày,
 * top hashtag, top người dùng và số liệu thật của chatbot.
 */
public record AdminStatsDTO(
        Summary summary,
        Series series,
        List<TagCount> topHashtags,
        List<TopUser> topUsers,
        BotInfo bot
) {

    /** Số liệu tổng hợp (mọi thời điểm + hôm nay). */
    public record Summary(
            long totalUsers,
            long onlineUsers,
            long newUsersToday,
            long totalPosts,
            long postsToday,
            long totalMessages,
            long messagesToday,
            long totalRooms,
            long totalComments,
            long totalReactions
    ) {
    }

    /** Chuỗi số liệu theo ngày, mỗi mảng đủ N ngày (ngày không có dữ liệu = 0). */
    public record Series(
            List<DayCount> newUsers,
            List<DayCount> posts,
            List<DayCount> messages
    ) {
    }

    /** Một điểm dữ liệu theo ngày; date định dạng dd/MM. */
    public record DayCount(String date, long count) {
    }

    /** Hashtag thịnh hành kèm số lượt dùng. */
    public record TagCount(String name, long count) {
    }

    /** Người dùng nổi bật theo tổng số bài viết + tin nhắn. */
    public record TopUser(UUID id, String username, long posts, long messages) {
    }

    /** Trạng thái và bộ đếm thật của chatbot Charles. */
    public record BotInfo(boolean enabled, long repliesTotal, long estimatedTokens) {
    }
}
