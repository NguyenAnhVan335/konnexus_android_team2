package com.meta.junior.service;

import com.meta.junior.dto.BlockedUserDTO;
import com.meta.junior.entity.User;
import com.meta.junior.entity.UserBlock;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.FriendshipRepo;
import com.meta.junior.repository.UserBlockRepo;
import com.meta.junior.repository.UserRepo;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

/**
 * Chặn / bỏ chặn người dùng.
 *
 * Chặn là một chiều nhưng có hiệu lực cả hai phía với chat 1-1, lời mời kết bạn,
 * tìm kiếm người dùng và bảng tin (xem UserBlockRepo.existsEither).
 */
@ApplicationScoped
public class BlockService {

    @Inject
    UserBlockRepo userBlockRepo;

    @Inject
    UserRepo userRepo;

    @Inject
    FriendshipRepo friendshipRepo;

    @Transactional
    public Map<String, Object> blockUser(UUID blockerId, UUID targetId) {
        if (targetId == null) {
            throw new ApiException(400, "Thiếu người dùng cần chặn");
        }
        if (blockerId.equals(targetId)) {
            throw new ApiException(400, "Bạn không thể chặn chính mình");
        }
        if (userRepo.findByIdOptional(targetId).isEmpty()) {
            throw new ApiException(404, "Không tìm thấy người dùng");
        }
        if (!userBlockRepo.existsBlock(blockerId, targetId)) {
            UserBlock block = new UserBlock();
            block.setBlocker_id(blockerId);
            block.setBlocked_id(targetId);
            block.setCreated_at(LocalDateTime.now());
            userBlockRepo.persist(block);
        }
        // Chặn đồng thời hủy kết bạn (nếu có).
        friendshipRepo.findBetween(blockerId, targetId)
                .ifPresent(friendshipRepo::delete);
        return Map.of("message", "Đã chặn người dùng", "blocked", true);
    }

    @Transactional
    public Map<String, Object> unblockUser(UUID blockerId, UUID targetId) {
        if (targetId == null) {
            throw new ApiException(400, "Thiếu người dùng cần bỏ chặn");
        }
        userBlockRepo.deleteBlock(blockerId, targetId);
        return Map.of("message", "Đã bỏ chặn người dùng", "blocked", false);
    }

    /** Danh sách người bị chặn kèm tên/ảnh; mới chặn trước. */
    public List<BlockedUserDTO> listBlocked(UUID blockerId) {
        List<UserBlock> blocks = userBlockRepo.findByBlocker(blockerId);
        if (blocks.isEmpty()) {
            return List.of();
        }
        List<UUID> ids = blocks.stream().map(UserBlock::getBlocked_id).toList();
        Map<UUID, User> users = userRepo.find("id in ?1", ids)
                .list()
                .stream()
                .collect(Collectors.toMap(User::getId, user -> user));
        List<BlockedUserDTO> result = new ArrayList<>(blocks.size());
        for (UserBlock block : blocks) {
            User user = users.get(block.getBlocked_id());
            if (user == null) {
                continue;
            }
            result.add(new BlockedUserDTO(
                    user.getId(),
                    user.getUsername(),
                    user.getAvatar_url(),
                    block.getCreated_at()));
        }
        return result;
    }
}
