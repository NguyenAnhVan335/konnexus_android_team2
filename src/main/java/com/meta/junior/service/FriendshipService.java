package com.meta.junior.service;

import com.meta.junior.common.ActivityType;
import com.meta.junior.common.FriendRequestStatus;
import com.meta.junior.common.NortificationType;
import com.meta.junior.dto.social_media.friendship.FriendshipRequestDTO;
import com.meta.junior.dto.social_media.friendship.FriendshipResponseDTO;
import com.meta.junior.entity.Friendship;
import com.meta.junior.entity.User;
import com.meta.junior.repository.FriendshipRepo;
import com.meta.junior.repository.UserBlockRepo;
import com.meta.junior.repository.UserRepo;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import jakarta.ws.rs.NotAuthorizedException;
import jakarta.ws.rs.WebApplicationException;
import jakarta.ws.rs.core.Response;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@ApplicationScoped
public class FriendshipService {

    @Inject
    FriendshipRepo friendshipRepo;

    @Inject
    UserRepo userRepo;

    @Inject
    NotificationService notificationService;

    @Inject
    ActivityLogService activityLogService;

    @Inject
    UserBlockRepo userBlockRepo;

    /**
     * UC: Gửi lời mời kết bạn
     */
    @Transactional
    public FriendshipResponseDTO sendRequest(
            UUID senderId,
            FriendshipRequestDTO dto
    ) {
        if (dto == null || dto.getReceiverId() == null) {
            throw new WebApplicationException(
                    Response.status(Response.Status.BAD_REQUEST)
                            .entity(Map.of("message", "Thiếu thông tin người nhận"))
                            .build()
            );
        }

        UUID receiverId = dto.getReceiverId();

        // 1. Không cho phép gửi cho chính mình (HTTP 400 Bad Request)
        if (senderId.equals(receiverId)) {
            throw new WebApplicationException(
                    Response.status(Response.Status.BAD_REQUEST)
                            .entity(Map.of("message", "Không thể gửi lời mời kết bạn cho chính mình"))
                            .build()
            );
        }

        // 2. Kiểm tra người gửi tồn tại (HTTP 404 Not Found)
        User sender = userRepo.findByIdOptional(senderId)
                .orElseThrow(() -> new WebApplicationException(
                        Response.status(Response.Status.NOT_FOUND)
                                .entity(Map.of("message", "Không tìm thấy người gửi"))
                                .build()
                ));

        // 3. Kiểm tra người nhận tồn tại (HTTP 404 Not Found)
        User receiver = userRepo.findByIdOptional(receiverId)
                .orElseThrow(() -> new WebApplicationException(
                        Response.status(Response.Status.NOT_FOUND)
                                .entity(Map.of("message", "Không tìm thấy người nhận"))
                                .build()
                ));

        // 3.5. Người bị chặn (một trong hai chiều) không gửi được lời mời kết bạn.
        if (userBlockRepo.existsEither(senderId, receiverId)) {
            throw new WebApplicationException(
                    Response.status(Response.Status.FORBIDDEN)
                            .entity(Map.of("message", "Bạn không thể gửi lời mời kết bạn cho người này"))
                            .build()
            );
        }

        // 4. Kiểm tra đã là bạn chưa (HTTP 400 Bad Request)
        if (friendshipRepo.areFriends(senderId, receiverId)) {
            throw new WebApplicationException(
                    Response.status(Response.Status.BAD_REQUEST)
                            .entity(Map.of("message", "Hai người đã là bạn bè"))
                            .build()
            );
        }

        // 5. Kiểm tra đã có lời mời PENDING (HTTP 409 Conflict)
        if (friendshipRepo.existsBetweenUsers(
                senderId,
                receiverId,
                FriendRequestStatus.PENDING
        )) {
            throw new WebApplicationException(
                    Response.status(Response.Status.CONFLICT)
                            .entity(Map.of("message", "Bạn đã gửi lời mời kết bạn cho người này rồi"))
                            .build()
            );
        }

        // 6. Tạo FriendRequest
        Friendship friendship = Friendship.builder()
                .sender(sender)
                .receiver(receiver)
                .status(FriendRequestStatus.PENDING)
                .build();

        // 7. Lưu database
        friendshipRepo.persistAndFlush(friendship);
        notificationService.notify(senderId, receiverId, NortificationType.FRIEND_REQUEST, null, null);
        activityLogService.log(senderId, ActivityType.FRIEND_REQUEST, receiverId, receiver.getUsername());
        return FriendshipResponseDTO.from(friendship);
    }

    /**
     * UC: Chấp nhận lời mời kết bạn
     */
    @Transactional
    public FriendshipResponseDTO acceptRequest(
            UUID currentUserId,
            UUID requestId
    ) {
        Friendship request = friendshipRepo.findByIdAndReceiver(requestId, currentUserId);

        if (request == null) {
            throw new WebApplicationException(
                    Response.status(Response.Status.NOT_FOUND)
                            .entity(Map.of("message", "Không tìm thấy lời mời kết bạn"))
                            .build()
            );
        }

        if (request.getStatus() != FriendRequestStatus.PENDING) {
            throw new WebApplicationException(
                    Response.status(Response.Status.BAD_REQUEST)
                            .entity(Map.of("message", "Lời mời đã được xử lý"))
                            .build()
            );
        }

        request.setStatus(FriendRequestStatus.ACCEPTED);
        friendshipRepo.flush();
        return FriendshipResponseDTO.from(request);
    }

    /**
     * UC: Từ chối lời mời kết bạn
     */
    @Transactional
    public FriendshipResponseDTO rejectRequest(
            UUID currentUserId,
            UUID requestId
    ) {
        Friendship request = friendshipRepo.findByIdAndReceiver(requestId, currentUserId);

        if (request == null) {
            throw new WebApplicationException(
                    Response.status(Response.Status.NOT_FOUND)
                            .entity(Map.of("message", "Không tìm thấy lời mời kết bạn"))
                            .build()
            );
        }

        if (request.getStatus() != FriendRequestStatus.PENDING) {
            throw new WebApplicationException(
                    Response.status(Response.Status.BAD_REQUEST)
                            .entity(Map.of("message", "Lời mời đã được xử lý"))
                            .build()
            );
        }

        request.setStatus(FriendRequestStatus.REJECTED);
        friendshipRepo.flush();
        return FriendshipResponseDTO.from(request);
    }

    public List<FriendshipResponseDTO> getAllFriends(UUID currentUserId) {
        return friendshipRepo.findFriends(currentUserId).stream()
                .map(FriendshipResponseDTO::from)
                .toList();
    }

    public List<FriendshipResponseDTO> getReceivedRequests(UUID userId) {
        return friendshipRepo.findPendingReceived(userId).stream()
                .map(FriendshipResponseDTO::from)
                .toList();
    }

    public List<FriendshipResponseDTO> getSentRequests(UUID userId) {
        return friendshipRepo.findPendingSent(userId).stream()
                .map(FriendshipResponseDTO::from)
                .toList();
    }

    @Transactional
    public void cancelRequest(UUID senderId, UUID requestId) {
        Friendship request = friendshipRepo.find("id = ?1 and sender.id = ?2", requestId, senderId).firstResult();
        if (request == null || request.getStatus() != FriendRequestStatus.PENDING) {
            throw new WebApplicationException(
                    Response.status(Response.Status.NOT_FOUND)
                            .entity(Map.of("message", "Không tìm thấy lời mời kết bạn"))
                            .build()
            );
        }
        friendshipRepo.delete(request);
    }

    public Map<String, Object> getRelationshipStatus(UUID currentUserId, UUID otherUserId) {
        java.util.Map<String, Object> result = new java.util.HashMap<>();
        if (currentUserId.equals(otherUserId)) {
            result.put("status", "SELF");
            return result;
        }
        var friendship = friendshipRepo.findBetween(currentUserId, otherUserId);
        if (friendship.isEmpty()) {
            result.put("status", "NONE");
            return result;
        }
        Friendship f = friendship.get();
        if (f.getStatus() == FriendRequestStatus.ACCEPTED) {
            result.put("status", "FRIENDS");
        } else if (currentUserId.equals(f.getSender().getId())) {
            result.put("status", "REQUEST_SENT");
        } else {
            result.put("status", "REQUEST_RECEIVED");
        }
        result.put("friendshipId", f.getId());
        return result;
    }

    @Transactional
    public void deleteRelationship(UUID currentUserId, UUID friendId) {
        if (currentUserId.equals(friendId))
            throw new NotAuthorizedException("Bạn không thể hủy kết bạn với chính mình");

        Friendship friendship = friendshipRepo.find(
                "(sender.id = ?1 and receiver.id = ?2) or (sender.id = ?2 and receiver.id = ?1)",
                currentUserId, friendId).firstResult();

        if (friendship == null) {
            throw new WebApplicationException(
                    Response.status(Response.Status.NOT_FOUND)
                            .entity(Map.of("message", "Không tìm thấy quan hệ bạn bè"))
                            .build()
            );
        }

        friendshipRepo.delete(friendship);
    }
}