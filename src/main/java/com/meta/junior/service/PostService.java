package com.meta.junior.service;

import com.meta.junior.dto.PageResponseDTO;
import com.meta.junior.dto.social_media.post.CreatePostRequestDTO;
import com.meta.junior.dto.social_media.post.PostResponseDTO;
import com.meta.junior.dto.social_media.post.UpdatePostRequestDTO;

import java.util.UUID;

public interface PostService {

    /**
     * Tạo bài viết mới kèm tệp đa phương tiện
     */
    PostResponseDTO createPost(UUID currentUserId, CreatePostRequestDTO dto);

    /**
     * Xem chi tiết một bài viết
     */
    PostResponseDTO getPostDetail(UUID currentUserId, UUID postId);

    /**
     * Lấy bảng tin (Newsfeed) có phân trang
     */
    PageResponseDTO<PostResponseDTO> getNewsfeed(UUID currentUserId, int page, int size);

    /**
     * Lấy danh sách bài viết trên trang cá nhân (Timeline) có phân trang
     */
    PageResponseDTO<PostResponseDTO> getUserTimeline(UUID currentUserId, UUID targetUserId, int page, int size);

    /**
     * Lấy danh sách bài viết nổi bật (trending) theo tương tác trong N ngày
     */
    PageResponseDTO<PostResponseDTO> getTrendingPosts(UUID currentUserId, int page, int size, int days);

    /**
     * Cập nhật nội dung hoặc quyền riêng tư của bài viết (Chỉ tác giả)
     */
    PostResponseDTO updatePost(UUID currentUserId, UUID postId, UpdatePostRequestDTO dto);

    /**
     * Xóa mềm bài viết (Chỉ tác giả hoặc ADMIN)
     */
    void deletePost(UUID currentUserId, UUID postId);

    /** Lưu bài viết vào danh sách đã lưu (idempotent). */
    void bookmarkPost(UUID currentUserId, UUID postId);

    /** Bỏ lưu bài viết (idempotent). */
    void unbookmarkPost(UUID currentUserId, UUID postId);

    /** Danh sách bài viết đã lưu, lọc bài đã xóa/không còn quyền xem. */
    PageResponseDTO<PostResponseDTO> getBookmarks(UUID currentUserId, int page, int size);
}
