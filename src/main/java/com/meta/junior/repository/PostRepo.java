package com.meta.junior.repository;
import com.meta.junior.common.FriendRequestStatus;
import com.meta.junior.common.PostPrivacy;
import com.meta.junior.common.util.DateStatsUtils;
import com.meta.junior.common.util.SqlUtils;
import com.meta.junior.entity.Post;
import io.quarkus.hibernate.orm.panache.PanacheQuery;
import io.quarkus.hibernate.orm.panache.PanacheRepositoryBase;
import io.quarkus.panache.common.Page;
import jakarta.enterprise.context.ApplicationScoped;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.time.LocalDateTime;

@ApplicationScoped
public class PostRepo implements PanacheRepositoryBase<Post, UUID> {

    /**
     * Tìm bài viết còn hoạt động (chưa xóa mềm) theo ID.
     */
    public Optional<Post> findActiveById(UUID id) {
        return find(
                "id = ?1 and isDeleted = false",
                id).firstResultOptional();
    }

    /**
     * Lấy bài viết chi tiết kèm author và mediaList.
     *
     * Dùng fetch join để tránh lazy loading khi lấy detail.
     */
    public Optional<Post> findActiveByIdWithDetails(UUID id) {
        return find("""
                select distinct p
                from Post p
                left join fetch p.author
                left join fetch p.mediaList
                where p.id = :id
                  and p.isDeleted = false
                """,
                Map.of("id", id)).firstResultOptional();
    }

    /** Tìm bài viết kể cả đã xóa mềm (dùng cho kiểm duyệt và khôi phục). */
    public Optional<Post> findByIdIncludingDeleted(UUID id) {
        return findByIdOptional(id);
    }

    /**
     * Danh sách bài viết cho trang quản trị, gồm cả bài đã xóa mềm.
     * deleted = null: tất cả; true: chỉ bài đã xóa; false: chỉ bài còn hiển thị.
     * KHÔNG dùng fetch join vì Panache count() sẽ lỗi với fetch join.
     */
    public PanacheQuery<Post> findForAdmin(String keyword, Boolean deleted, Page page) {
        return findForAdmin(keyword, deleted, null, null, null, page);
    }

    /**
     * Danh sách bài viết cho trang quản trị với bộ lọc nâng cao (P10):
     * từ khóa nội dung, trạng thái xóa, tên tác giả và khoảng ngày tạo.
     * Mọi tham số null/rỗng nghĩa là không lọc theo tiêu chí đó.
     */
    public PanacheQuery<Post> findForAdmin(String keyword, Boolean deleted, String author,
                                           LocalDateTime from, LocalDateTime to, Page page) {
        StringBuilder hql = new StringBuilder("from Post p where 1 = 1");
        Map<String, Object> params = new HashMap<>();
        if (keyword != null && !keyword.isBlank()) {
            hql.append(" and lower(p.content) like :keyword escape '!'");
            params.put("keyword", "%" + SqlUtils.escapeLike(keyword.trim()).toLowerCase(Locale.ROOT) + "%");
        }
        if (author != null && !author.isBlank()) {
            hql.append(" and lower(p.author.username) like :author escape '!'");
            params.put("author", "%" + SqlUtils.escapeLike(author.trim()).toLowerCase(Locale.ROOT) + "%");
        }
        if (deleted != null) {
            hql.append(deleted ? " and p.isDeleted = true" : " and p.isDeleted = false");
        }
        if (from != null) {
            hql.append(" and p.createdAt >= :from");
            params.put("from", from);
        }
        if (to != null) {
            hql.append(" and p.createdAt <= :to");
            params.put("to", to);
        }
        hql.append(" order by p.createdAt desc, p.id desc");
        return find(hql.toString(), params).page(page);
    }

    /**
     * Lấy bảng tin (Newsfeed) có phân trang.
     *
     * Quy tắc privacy:
     * - PUBLIC: mọi người đều xem được.
     * - PRIVATE: chỉ chính tác giả xem được.
     * - FRIENDS_ONLY: tác giả và bạn bè đã ACCEPTED xem được.
     */
    public PanacheQuery<Post> findFeed(
            UUID currentUserId,
            Page page) {
        return find("""
                select p
                from Post p
                where p.isDeleted = false
                  and not exists (
                      select 1 from UserBlock b
                      where (b.blocker_id = :currentUserId and b.blocked_id = p.author.id)
                         or (b.blocker_id = p.author.id and b.blocked_id = :currentUserId)
                  )
                  and (
                      p.privacy = :publicPrivacy
                      or p.author.id = :currentUserId
                      or (
                          p.privacy = :friendsPrivacy
                          and exists (
                              select 1
                              from Friendship f
                              where f.status = :acceptedStatus
                                and (
                                    (f.sender.id = :currentUserId
                                     and f.receiver.id = p.author.id)
                                    or
                                    (f.receiver.id = :currentUserId
                                     and f.sender.id = p.author.id)
                                )
                          )
                      )
                  )
                order by p.createdAt desc, p.id desc
                """,
                Map.of(
                        "publicPrivacy", PostPrivacy.PUBLIC,
                        "friendsPrivacy", PostPrivacy.FRIENDS_ONLY,
                        "acceptedStatus", FriendRequestStatus.ACCEPTED,
                        "currentUserId", currentUserId))
                .page(page);
    }

    /**
     * Lấy bài viết trên dòng thời gian cá nhân có phân trang.
     *
     * Quy tắc privacy:
     * - Nếu currentUserId == targetUserId:
     * thấy tất cả bài chưa xóa của chính mình.
     * - Nếu là người khác:
     * PUBLIC -> xem được.
     * FRIENDS_ONLY -> chỉ xem nếu là bạn ACCEPTED.
     * PRIVATE -> không xem được.
     */
    public PanacheQuery<Post> findUserTimeline(
            UUID currentUserId,
            UUID targetUserId,
            Page page) {
        return find("""
                select p
                from Post p
                where p.isDeleted = false
                  and p.author.id = :targetUserId
                  and not exists (
                      select 1 from UserBlock b
                      where (b.blocker_id = :currentUserId and b.blocked_id = p.author.id)
                         or (b.blocker_id = p.author.id and b.blocked_id = :currentUserId)
                  )
                  and (
                      p.author.id = :currentUserId
                      or p.privacy = :publicPrivacy
                      or (
                          p.privacy = :friendsPrivacy
                          and exists (
                              select 1
                              from Friendship f
                              where f.status = :acceptedStatus
                                and (
                                    (f.sender.id = :currentUserId
                                     and f.receiver.id = :targetUserId)
                                    or
                                    (f.receiver.id = :currentUserId
                                     and f.sender.id = :targetUserId)
                                )
                          )
                      )
                  )
                order by p.createdAt desc, p.id desc
                """,
                Map.of(
                        "currentUserId", currentUserId,
                        "targetUserId", targetUserId,
                        "publicPrivacy", PostPrivacy.PUBLIC,
                        "friendsPrivacy", PostPrivacy.FRIENDS_ONLY,
                        "acceptedStatus", FriendRequestStatus.ACCEPTED))
                .page(page);
    }

    /**
     * Tìm kiếm bài viết theo từ khóa có kiểm tra quyền riêng tư.
     *
     * Quy tắc privacy:
     * - PUBLIC: mọi người đều xem được.
     * - PRIVATE: chỉ tác giả xem được.
     * - FRIENDS_ONLY: bạn bè ACCEPTED xem được.
     */
    public PanacheQuery<Post> searchByKeyword(
            UUID currentUserId,
            String keyword,
            Page page) {
        if (keyword == null || keyword.isBlank()) {
            return find("1 = 0").page(page);
        }

        String normalizedKeyword = keyword.trim();

        if (normalizedKeyword.isBlank()) {
            return find("1 = 0").page(page);
        }

        String query = """
                select p
                from Post p
                where p.isDeleted = false
                  and not exists (
                      select 1 from UserBlock b
                      where (b.blocker_id = :currentUserId and b.blocked_id = p.author.id)
                         or (b.blocker_id = p.author.id and b.blocked_id = :currentUserId)
                  )
                  and lower(p.content) like lower(:keyword) escape '!'
                  and (
                      p.privacy = :publicPrivacy
                      or p.author.id = :currentUserId
                      or (
                          p.privacy = :friendsPrivacy
                          and exists (
                              select 1
                              from Friendship f
                              where f.status = :acceptedStatus
                                and (
                                    (f.sender.id = :currentUserId
                                     and f.receiver.id = p.author.id)
                                    or
                                    (f.receiver.id = :currentUserId
                                     and f.sender.id = p.author.id)
                                )
                          )
                      )
                  )
                order by p.createdAt desc, p.id desc
                """;

        return find(
                query,
                Map.of(
                        "keyword", "%" + SqlUtils.escapeLike(normalizedKeyword) + "%",
                        "currentUserId", currentUserId,
                        "publicPrivacy", PostPrivacy.PUBLIC,
                        "friendsPrivacy", PostPrivacy.FRIENDS_ONLY,
                        "acceptedStatus", FriendRequestStatus.ACCEPTED))
                .page(page);
    }

    /**
     * Tìm kiếm bài viết theo hashtag có kiểm tra quyền riêng tư.
     *
     * Hỗ trợ:
     * - dalat
     * - #dalat
     */
    public PanacheQuery<Post> searchByHashtag(
            UUID currentUserId,
            String tagName,
            Page page) {
        if (tagName == null || tagName.isBlank()) {
            return find("1 = 0").page(page);
        }

        String cleanTagName = tagName.trim();

        if (cleanTagName.startsWith("#")) {
            cleanTagName = cleanTagName.substring(1);
        }

        cleanTagName = cleanTagName
                .trim()
                .toLowerCase(Locale.ROOT);

        // Ví dụ input chỉ là "#"
        if (cleanTagName.isBlank()) {
            return find("1 = 0").page(page);
        }

        String query = """
                select p
                from Post p
                where p.isDeleted = false
                  and not exists (
                      select 1 from UserBlock b
                      where (b.blocker_id = :currentUserId and b.blocked_id = p.author.id)
                         or (b.blocker_id = p.author.id and b.blocked_id = :currentUserId)
                  )
                  and exists (
                      select 1
                      from PostHashtag ph
                      where ph.post = p
                        and ph.hashtag.name = :tagName
                  )
                  and (
                      p.privacy = :publicPrivacy
                      or p.author.id = :currentUserId
                      or (
                          p.privacy = :friendsPrivacy
                          and exists (
                              select 1
                              from Friendship f
                              where f.status = :acceptedStatus
                                and (
                                    (f.sender.id = :currentUserId
                                     and f.receiver.id = p.author.id)
                                    or
                                    (f.receiver.id = :currentUserId
                                     and f.sender.id = p.author.id)
                                )
                          )
                      )
                  )
                order by p.createdAt desc, p.id desc
                """;

        return find(
                query,
                Map.of(
                        "tagName", cleanTagName,
                        "currentUserId", currentUserId,
                        "publicPrivacy", PostPrivacy.PUBLIC,
                        "friendsPrivacy", PostPrivacy.FRIENDS_ONLY,
                        "acceptedStatus", FriendRequestStatus.ACCEPTED))
                .page(page);
    }

    /**Lấy bài viết nổi bật (trending) trong N ngày gần nhất, xếp theo tương tác.*/
    public PanacheQuery<Post> findTrending(UUID currentUserId, Page page, int days) {
        LocalDateTime since = LocalDateTime.now().minusDays(Math.max(1, days));
        return find("""
                select p
                from Post p
                where p.isDeleted = false
                  and p.createdAt >= :since
                  and not exists (
                      select 1 from UserBlock b
                      where (b.blocker_id = :currentUserId and b.blocked_id = p.author.id)
                         or (b.blocker_id = p.author.id and b.blocked_id = :currentUserId)
                  )
                  and (
                      p.privacy = :publicPrivacy
                      or p.author.id = :currentUserId
                      or (
                          p.privacy = :friendsPrivacy
                          and exists (
                              select 1 from Friendship f
                              where f.status = :acceptedStatus
                                and ((f.sender.id = :currentUserId and f.receiver.id = p.author.id)
                                     or (f.receiver.id = :currentUserId and f.sender.id = p.author.id))
                          )
                      )
                  )
                order by (p.like_count + p.comment_count) desc, p.createdAt desc, p.id desc
                """,
                Map.of(
                        "publicPrivacy", PostPrivacy.PUBLIC,
                        "friendsPrivacy", PostPrivacy.FRIENDS_ONLY,
                        "acceptedStatus", FriendRequestStatus.ACCEPTED,
                        "currentUserId", currentUserId,
                        "since", since))
                .page(page);
    }

    /**
     * Bài viết người dùng đã lưu (bookmark), lọc bài đã xóa mềm và bài không
     * còn quyền xem (riêng tư / bạn bè / người bị chặn).
     */
    public PanacheQuery<Post> findBookmarked(UUID currentUserId, Page page) {
        return find("""
                select p
                from Post p
                where p.isDeleted = false
                  and exists (
                      select 1 from PostBookmark b
                      where b.user_id = :currentUserId and b.post_id = p.id
                  )
                  and not exists (
                      select 1 from UserBlock ub
                      where (ub.blocker_id = :currentUserId and ub.blocked_id = p.author.id)
                         or (ub.blocker_id = p.author.id and ub.blocked_id = :currentUserId)
                  )
                  and (
                      p.author.id = :currentUserId
                      or p.privacy = :publicPrivacy
                      or (
                          p.privacy = :friendsPrivacy
                          and exists (
                              select 1 from Friendship f
                              where f.status = :acceptedStatus
                                and ((f.sender.id = :currentUserId and f.receiver.id = p.author.id)
                                     or (f.receiver.id = :currentUserId and f.sender.id = p.author.id))
                          )
                      )
                  )
                order by p.createdAt desc, p.id desc
                """,
                Map.of(
                        "currentUserId", currentUserId,
                        "publicPrivacy", PostPrivacy.PUBLIC,
                        "friendsPrivacy", PostPrivacy.FRIENDS_ONLY,
                        "acceptedStatus", FriendRequestStatus.ACCEPTED))
                .page(page);
    }

    /** Tong so bai viet chua bi xoa mem (dung cho thong ke admin). */
    public long countActivePosts() {
        return count("isDeleted = false");
    }

    /** So bai viet chua xoa duoc tao trong hom nay. */
    public long countPostsToday() {
        LocalDate today = LocalDate.now();
        return count("isDeleted = false and createdAt between ?1 and ?2",
                today.atStartOfDay(), today.atTime(LocalTime.MAX));
    }

    /**
     * Dem so bai viet theo tung ngay trong {@code days} ngay gan nhat.
     * GROUP BY ngay trong DB de khong keo ca bang posts ve RAM.
     */
    public Map<LocalDate, Long> countPostsByDay(int days) {
        LocalDate firstDay = LocalDate.now().minusDays(Math.max(1, days) - 1L);
        List<Object[]> rows = getEntityManager()
                .createQuery("select cast(p.createdAt as date), count(p) from Post p "
                        + "where p.isDeleted = false and p.createdAt >= :since "
                        + "group by cast(p.createdAt as date)", Object[].class)
                .setParameter("since", firstDay.atStartOfDay())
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

    /**
     * Top tac gia theo so bai viet chua xoa.
     * Moi phan tu la mang {userId, username, soBaiViet}; sap giam dan.
     */
    public List<Object[]> findTopAuthors(int limit) {
        return getEntityManager()
                .createQuery("select p.author.id, p.author.username, count(p) from Post p "
                        + "where p.isDeleted = false "
                        + "group by p.author.id, p.author.username "
                        + "order by count(p) desc", Object[].class)
                .setMaxResults(Math.max(1, limit))
                .getResultList();
    }
}