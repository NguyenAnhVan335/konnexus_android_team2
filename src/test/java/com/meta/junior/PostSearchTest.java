package com.meta.junior;

import com.meta.junior.common.FriendRequestStatus;
import com.meta.junior.common.PostPrivacy;
import com.meta.junior.dto.PageResponseDTO;
import com.meta.junior.dto.social_media.post.PostResponseDTO;
import com.meta.junior.entity.Friendship;
import com.meta.junior.entity.Post;
import com.meta.junior.entity.User;
import com.meta.junior.repository.FriendshipRepo;
import com.meta.junior.repository.PostRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.PostSearchService;
import io.quarkus.test.TestTransaction;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Kiểm thử tìm kiếm bài viết trên H2.
 *
 * Mục tiêu: tái hiện lỗi 500 của GET /api/v1/posts/search do câu HQL dùng
 * `escape '\'` trong text block (bị hiểu thành `escape ''`) và do fetch join
 * `p.author` kết hợp count() của Panache. Test gọi thẳng service để không cần JWT.
 */
@QuarkusTest
@TestTransaction
class PostSearchTest {

    @Inject
    PostSearchService postSearchService;

    @Inject
    UserRepo userRepo;

    @Inject
    PostRepo postRepo;

    @Inject
    FriendshipRepo friendshipRepo;

    /** Dữ liệu mẫu dùng chung cho một test. */
    private record SeedData(UUID authorId, UUID strangerId, UUID friendId) {
    }

    /**
     * Tạo 3 người dùng (tác giả, người lạ, bạn bè) và các bài viết đủ loại privacy.
     * Dữ liệu tạo trong một transaction riêng để service có thể đọc lại.
     */
    private SeedData seed() {
        User author = newUser("author");
        User stranger = newUser("stranger");
        User friend = newUser("friend");

        friendshipRepo.persist(Friendship.builder()
                .sender(author)
                .receiver(friend)
                .status(FriendRequestStatus.ACCEPTED)
                .build());

        // Bài PUBLIC
        persistPost(author, "Abc XYZ hợp lệ", PostPrivacy.PUBLIC, false);
        persistPost(author, "Giảm giá 100% hôm nay", PostPrivacy.PUBLIC, false);
        persistPost(author, "Giảm giá 100x không khớp", PostPrivacy.PUBLIC, false);
        persistPost(author, "Mã a_b nội bộ", PostPrivacy.PUBLIC, false);
        persistPost(author, "Mã axb không khớp", PostPrivacy.PUBLIC, false);
        persistPost(author, "Dấu gạch chéo \\ trong bài viết", PostPrivacy.PUBLIC, false);
        persistPost(author, "Xin chào Việt Nam", PostPrivacy.PUBLIC, false);
        persistPost(author, "CHỮ HOA KHÔNG DẤU", PostPrivacy.PUBLIC, false);

        // Bài PRIVATE và FRIENDS_ONLY (cùng chứa "abc")
        persistPost(author, "abc riêng tư", PostPrivacy.PRIVATE, false);
        persistPost(author, "abc bạn bè", PostPrivacy.FRIENDS_ONLY, false);

        // Bài đã xoá mềm: phải bị loại khỏi mọi kết quả
        persistPost(author, "abc đã xoá", PostPrivacy.PUBLIC, true);

        return new SeedData(author.getId(), stranger.getId(), friend.getId());
    }

    private User newUser(String prefix) {
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        User user = new User();
        user.setUsername(prefix + "_" + suffix);
        user.setEmail(prefix + "_" + suffix + "@test.local");
        user.setPassword("secret");
        user.set_online(false);
        user.set_active(true);
        userRepo.persist(user);
        return user;
    }

    private void persistPost(User author, String content, PostPrivacy privacy, boolean deleted) {
        Post post = Post.builder()
                .author(author)
                .content(content)
                .privacy(privacy)
                .isDeleted(deleted)
                .build();
        postRepo.persist(post);
    }

    private List<String> contentsOf(UUID currentUserId, String keyword) {
        PageResponseDTO<PostResponseDTO> result =
                postSearchService.searchByKeyword(currentUserId, keyword, 0, 20);
        return result.items().stream()
                .map(PostResponseDTO::getContent)
                .toList();
    }

    @Test
    void keywordMatchesCaseInsensitivelyAndHidesNonPublicPosts() {
        SeedData data = seed();

        List<String> forStranger = contentsOf(data.strangerId(), "abc");
        assertEquals(List.of("Abc XYZ hợp lệ"), forStranger);

        List<String> uppercase = contentsOf(data.strangerId(), "chữ hoa");
        assertEquals(List.of("CHỮ HOA KHÔNG DẤU"), uppercase);
    }

    @Test
    void privacyRulesAreRespected() {
        SeedData data = seed();

        // Tác giả thấy cả PRIVATE và FRIENDS_ONLY.
        Set<String> forAuthor = Set.copyOf(contentsOf(data.authorId(), "abc"));
        assertEquals(
                Set.of("Abc XYZ hợp lệ", "abc riêng tư", "abc bạn bè"),
                forAuthor);

        // Bạn bè ACCEPTED thấy PUBLIC + FRIENDS_ONLY, không thấy PRIVATE.
        Set<String> forFriend = Set.copyOf(contentsOf(data.friendId(), "abc"));
        assertEquals(Set.of("Abc XYZ hợp lệ", "abc bạn bè"), forFriend);

        // Người lạ chỉ thấy PUBLIC.
        assertEquals(List.of("Abc XYZ hợp lệ"), contentsOf(data.strangerId(), "abc"));
    }

    @Test
    void percentSignIsTreatedAsLiteral() {
        SeedData data = seed();

        List<String> results = contentsOf(data.strangerId(), "100%");
        assertEquals(List.of("Giảm giá 100% hôm nay"), results);
    }

    @Test
    void underscoreIsTreatedAsLiteral() {
        SeedData data = seed();

        List<String> results = contentsOf(data.strangerId(), "a_b");
        assertEquals(List.of("Mã a_b nội bộ"), results);
    }

    @Test
    void backslashIsTreatedAsLiteral() {
        SeedData data = seed();

        List<String> results = contentsOf(data.strangerId(), "\\");
        assertEquals(List.of("Dấu gạch chéo \\ trong bài viết"), results);
    }

    @Test
    void vietnameseDiacriticsAreSearchable() {
        SeedData data = seed();

        List<String> results = contentsOf(data.strangerId(), "việt nam");
        assertEquals(List.of("Xin chào Việt Nam"), results);
    }

    @Test
    void paginationCountsTotalOnceAndSplitsPages() {
        SeedData data = seed();

        PageResponseDTO<PostResponseDTO> firstPage =
                postSearchService.searchByKeyword(data.authorId(), "abc", 0, 2);
        assertEquals(3, firstPage.total_elements());
        assertEquals(2, firstPage.total_pages());
        assertEquals(2, firstPage.items().size());
        assertFalse(firstPage.is_last());

        PageResponseDTO<PostResponseDTO> secondPage =
                postSearchService.searchByKeyword(data.authorId(), "abc", 1, 2);
        assertEquals(3, secondPage.total_elements());
        assertEquals(2, secondPage.total_pages());
        assertEquals(1, secondPage.items().size());
        assertTrue(secondPage.is_last());
    }

    @Test
    void blankKeywordReturnsEmptyPage() {
        PageResponseDTO<PostResponseDTO> result =
                postSearchService.searchByKeyword(UUID.randomUUID(), "   ", 0, 20);
        assertTrue(result.items().isEmpty());
        assertEquals(0, result.total_elements());
    }
}
