package com.meta.junior.service.impl;

import com.meta.junior.common.ActivityType;
import com.meta.junior.common.NortificationType;
import com.meta.junior.common.SystemRole;
import com.meta.junior.dto.PageResponseDTO;
import com.meta.junior.dto.social_media.hashtag.interaction.CommentResponseDTO;
import com.meta.junior.dto.social_media.hashtag.interaction.CreateCommentRequestDTO;
import com.meta.junior.dto.social_media.hashtag.interaction.ReactionRequestDTO;
import com.meta.junior.dto.social_media.hashtag.interaction.ReactionUserResponseDTO;
import com.meta.junior.entity.Post;
import com.meta.junior.entity.PostComment;
import com.meta.junior.entity.PostReaction;
import com.meta.junior.entity.User;
import com.meta.junior.repository.PostCommentRepo;
import com.meta.junior.repository.PostReactionRepo;
import com.meta.junior.repository.PostRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.ActivityLogService;
import com.meta.junior.service.NotificationService;
import com.meta.junior.service.PostInteractionService;
import io.quarkus.hibernate.orm.panache.PanacheQuery;
import io.quarkus.panache.common.Page;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import jakarta.ws.rs.ForbiddenException;
import jakarta.ws.rs.NotFoundException;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@ApplicationScoped
public class PostInteractionServiceImpl implements PostInteractionService {

    @Inject
    PostRepo postRepo;

    @Inject
    UserRepo userRepo;

    @Inject
    PostReactionRepo reactionRepo;

    @Inject
    PostCommentRepo commentRepo;

    @Inject
    NotificationService notificationService;

    @Inject
    ActivityLogService activityLogService;

    @Override
    @Transactional
    public boolean toggleReaction(UUID currentUserId, UUID postId, ReactionRequestDTO dto) {
        Post post = postRepo.findActiveById(postId)
                .orElseThrow(() -> new NotFoundException("Bài viết không tồn tại hoặc đã bị xóa"));

        User user = userRepo.findByIdOptional(currentUserId)
                .orElseThrow(() -> new NotFoundException("Không tìm thấy người dùng"));

        Optional<PostReaction> existingReaction = reactionRepo.findByPostAndUser(postId, currentUserId);

        if (existingReaction.isPresent()) {
            PostReaction reaction = existingReaction.get();
            if (reaction.getType() == dto.getType()) {
                reactionRepo.delete(reaction);
                post.setLike_count(Math.max(0, post.getLike_count() - 1));
                return false;
            } else {
                reaction.setType(dto.getType());
                // Đổi loại cảm xúc cũng là một hoạt động mới của người dùng.
                activityLogService.log(currentUserId, ActivityType.REACTION, postId, post.getContent());
                return true;
            }
        } else {
            PostReaction newReaction = PostReaction.builder()
                    .post(post)
                    .author(user)
                    .type(dto.getType())
                    .build();
            reactionRepo.persist(newReaction);
            post.setLike_count(post.getLike_count() + 1);
            notificationService.notify(currentUserId, post.getAuthor().getId(), NortificationType.LIKE_POST, postId, null);
            activityLogService.log(currentUserId, ActivityType.REACTION, postId, post.getContent());
            return true;
        }
    }

    @Override
    @Transactional
    public CommentResponseDTO createComment(UUID currentUserId, UUID postId, CreateCommentRequestDTO dto) {
        Post post = postRepo.findActiveById(postId)
                .orElseThrow(() -> new NotFoundException("Bài viết không tồn tại hoặc đã bị xóa"));

        User user = userRepo.findByIdOptional(currentUserId)
                .orElseThrow(() -> new NotFoundException("Không tìm thấy người dùng"));

        PostComment parentComment = null;
        if (dto.getParentId() != null) {
            parentComment = commentRepo.findActiveById(dto.getParentId())
                    .orElseThrow(() -> new NotFoundException("Bình luận cấp cha không tồn tại"));
        }

        PostComment comment = PostComment.builder()
                .post(post)
                .author(user)
                .content(dto.getContent().trim())
                .parentComment(parentComment)
                .build();

        commentRepo.persist(comment);
        post.setComment_count(post.getComment_count() + 1);

        if (parentComment != null) {
            notificationService.notify(currentUserId, parentComment.getAuthor().getId(), NortificationType.REPLY_POST, postId, comment.getId());
        } else {
            notificationService.notify(currentUserId, post.getAuthor().getId(), NortificationType.COMMENT_POST, postId, comment.getId());
        }
        activityLogService.log(currentUserId, ActivityType.COMMENT, comment.getId(), dto.getContent());

        return CommentResponseDTO.fromEntity(comment);
    }

    @Override
    @Transactional
    public PageResponseDTO<CommentResponseDTO> getPostComments(UUID currentUserId, UUID postId, int page, int size) {
        int pageIndex = Math.max(0, page);
        int pageSize = Math.min(Math.max(1, size), 50);

        Page pageable = Page.of(pageIndex, pageSize);
        PanacheQuery<PostComment> query = commentRepo.findByPostId(postId, pageable);

        List<CommentResponseDTO> items = query.list().stream()
                .map(comment -> {
                    CommentResponseDTO dto = CommentResponseDTO.fromEntity(comment);
                    dto.setReactionCount(reactionRepo.countByCommentId(comment.getId()));
                    reactionRepo.findByCommentAndUser(comment.getId(), currentUserId)
                            .map(PostReaction::getType)
                            .map(Enum::name)
                            .ifPresent(dto::setMyReaction);
                    return dto;
                })
                .toList();

        return PageResponseDTO.of(items, query.page().index, query.page().size, query.count(), query.pageCount());
    }

    @Override
    @Transactional
    public void deleteComment(UUID currentUserId, UUID commentId) {
        PostComment comment = commentRepo.findActiveById(commentId)
                .orElseThrow(() -> new NotFoundException("Bình luận không tồn tại hoặc đã bị xóa"));

        User actor = userRepo.findByIdOptional(currentUserId)
                .orElseThrow(() -> new NotFoundException("Không tìm thấy người dùng"));

        boolean isAuthor = comment.getAuthor().getId().equals(currentUserId);
        boolean isPostOwner = comment.getPost().getAuthor().getId().equals(currentUserId);
        // Quản trị viên hệ thống được gỡ bình luận của người khác (kiểm duyệt).
        boolean isAdmin = actor.getRole() == SystemRole.ADMIN;

        if (!isAuthor && !isPostOwner && !isAdmin) {
            throw new ForbiddenException("Bạn không có quyền xóa bình luận này");
        }

        // Bật cờ xóa mềm để bình luận biến mất khỏi danh sách (PostCommentRepo
        // chỉ trả các bình luận có isDeleted = false) và thay nội dung để không
        // còn hiển thị nội dung vi phạm ở những nơi đã cache.
        comment.setDeleted(true);
        comment.setContent("Bình luận đã bị xóa.");

        // Giữ số đếm bình luận của bài viết khớp với dữ liệu thực tế.
        Post post = comment.getPost();
        post.setComment_count(Math.max(0, post.getComment_count() - 1));
    }

    @Override
    @Transactional
    public CommentResponseDTO editComment(UUID currentUserId, UUID commentId, String content) {
        PostComment comment = commentRepo.findActiveById(commentId)
                .orElseThrow(() -> new NotFoundException("Bình luận không tồn tại hoặc đã bị xóa"));

        if (!comment.getAuthor().getId().equals(currentUserId)) {
            throw new ForbiddenException("Bạn không có quyền chỉnh sửa bình luận này");
        }

        comment.setContent(content.trim());

        CommentResponseDTO dto = CommentResponseDTO.fromEntity(comment);
        dto.setReactionCount(reactionRepo.countByCommentId(comment.getId()));
        return dto;
    }

    @Override
    public PageResponseDTO<ReactionUserResponseDTO> getPostReactions(UUID postId, int page, int size) {
        /** 1. Kiểm tra bài viết có tồn tại hay không */
        postRepo.findActiveById(postId)
                .orElseThrow(() -> new NotFoundException("Bài viết không tồn tại hoặc đã bị xóa"));

        /** 2. Phân trang */
        int pageIndex = Math.max(0, page);
        int pageSize = Math.min(Math.max(1, size), 50);

        Page pageable = Page.of(pageIndex, pageSize);
        PanacheQuery<PostReaction> query = reactionRepo.findByPostId(postId, pageable);

        /** 3. Chuyển đổi Entity sang DTO */
        List<ReactionUserResponseDTO> items = query.list().stream()
                .map(ReactionUserResponseDTO::fromEntity)
                .toList();

        return PageResponseDTO.of(items, query.page().index, query.page().size, query.count(), query.pageCount());
    }

    @Override
    @Transactional
    public boolean toggleCommentReaction(UUID currentUserId, UUID commentId, ReactionRequestDTO dto) {
        PostComment comment = commentRepo.findActiveById(commentId)
                .orElseThrow(() -> new NotFoundException("Bình luận không tồn tại hoặc đã bị xóa"));

        User user = userRepo.findByIdOptional(currentUserId)
                .orElseThrow(() -> new NotFoundException("Không tìm thấy người dùng"));

        Optional<PostReaction> existing = reactionRepo.findByCommentAndUser(commentId, currentUserId);

        if (existing.isPresent()) {
            PostReaction reaction = existing.get();
            if (reaction.getType() == dto.getType()) {
                reactionRepo.delete(reaction);
                return false;
            } else {
                reaction.setType(dto.getType());
                return true;
            }
        } else {
            PostReaction reaction = PostReaction.builder()
                    .post(comment.getPost())
                    .comment(comment)
                    .author(user)
                    .type(dto.getType())
                    .build();
            reactionRepo.persist(reaction);
            return true;
        }
    }

    @Override
    public PageResponseDTO<ReactionUserResponseDTO> getCommentReactions(UUID commentId, int page, int size) {
        commentRepo.findActiveById(commentId)
                .orElseThrow(() -> new NotFoundException("Bình luận không tồn tại hoặc đã bị xóa"));

        int pageIndex = Math.max(0, page);
        int pageSize = Math.min(Math.max(1, size), 50);

        Page pageable = Page.of(pageIndex, pageSize);
        PanacheQuery<PostReaction> query = reactionRepo.findByCommentId(commentId, pageable);

        List<ReactionUserResponseDTO> items = query.list().stream()
                .map(ReactionUserResponseDTO::fromEntity)
                .toList();

        return PageResponseDTO.of(items, query.page().index, query.page().size, query.count(), query.pageCount());
    }
}