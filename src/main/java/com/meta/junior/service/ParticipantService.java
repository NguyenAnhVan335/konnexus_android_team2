package com.meta.junior.service;
import com.meta.junior.common.GroupRole;
import com.meta.junior.dto.chat.conversation.MemberResponseDTO;
import com.meta.junior.entity.Conversation;
import com.meta.junior.entity.Participant;
import com.meta.junior.entity.User;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.ConversationRepo;
import com.meta.junior.repository.FriendshipRepo;
import com.meta.junior.repository.ParticipantRepo;
import com.meta.junior.repository.UserRepo;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import jakarta.ws.rs.core.Response;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@ApplicationScoped
public class ParticipantService {

    @Inject
    ParticipantRepo participantRepo;

    @Inject
    ConversationRepo conversationRepo;

    @Inject
    UserRepo userRepo;

    @Inject
    FriendshipRepo friendshipRepo;

    @Inject
    SystemMessageService systemMessageService;

    @Inject
    ConversationService conversationService;

    /** Giới hạn thành viên của một nhóm chat (tính cả thành viên hiện có). */
    private static final int MAX_GROUP_MEMBERS = 50;

    /** Thông điệp dùng chung với {@link ConversationService} khi thêm người lạ. */
    private static final String FRIENDS_ONLY_MESSAGE = "Chỉ có thể thêm bạn bè vào nhóm.";

    /** Danh sách thành viên: chỉ thành viên của hội thoại mới được xem. */
    public List<MemberResponseDTO> getMembers(UUID conversationId, UUID viewerId) {
        requireMember(conversationId, viewerId);
        return participantRepo.getMembers(conversationId);
    }

    @Transactional
    public long promotingRole(UUID conversationId, UUID userId, GroupRole role,
                              UUID actorId, boolean systemAdmin) {
        requireGroupAdmin(conversationId, actorId, systemAdmin);
        if (role == null) {
            throw new ApiException(400, "Thiếu vai trò cần cập nhật");
        }
        GroupRole currentRole = participantRepo.getRole(conversationId, userId);
        if (currentRole == null) {
            throw new ApiException(404, "Không tìm thấy thành viên trong hội thoại");
        }
        // Nhóm phải luôn còn ít nhất một quản trị viên.
        if (currentRole == GroupRole.ADMIN && role != GroupRole.ADMIN
                && participantRepo.countAdmins(conversationId) <= 1) {
            throw new ApiException(400,
                    "Không thể gỡ quyền quản trị viên cuối cùng của nhóm");
        }
        long updated = participantRepo.promotingRole(conversationId, userId, role);
        if (updated == 0) {
            throw new ApiException(404, "Không tìm thấy thành viên trong hội thoại");
        }
        if (currentRole != role) {
            String actorName = usernameOf(actorId);
            String targetName = usernameOf(userId);
            if (role == GroupRole.ADMIN) {
                systemMessageService.post(conversationId, actorId,
                        actorName + " đã đặt " + targetName + " làm quản trị viên");
            } else if (currentRole == GroupRole.ADMIN) {
                systemMessageService.post(conversationId, actorId,
                        actorName + " đã gỡ quyền quản trị của " + targetName);
            }
        }
        return updated;
    }

    /**
     * Xóa thành viên khỏi nhóm.
     * - Tự rời nhóm: thành viên gọi DELETE /{id}/members/{myId} (chỉ chat GROUP).
     * - Kick người khác: chỉ ADMIN của nhóm hoặc ADMIN hệ thống.
     *
     * Nếu ADMIN cuối cùng rời/kick khỏi nhóm, người vào nhóm sớm nhất được
     * chuyển thành ADMIN; nhóm hết thành viên thì xóa luôn hội thoại.
     */
    @Transactional
    public long removeMember(UUID conversationId, UUID targetUserId, UUID actorId, boolean systemAdmin) {
        Conversation conversation = requireConversation(conversationId);
        requireGroup(conversation);
        if (targetUserId.equals(actorId)) {
            requireMember(conversationId, actorId);
        } else {
            requireGroupAdmin(conversation, actorId, systemAdmin);
        }
        String actorName = usernameOf(actorId);
        String targetName = usernameOf(targetUserId);
        long deleted = participantRepo.kickUser(conversationId, targetUserId);
        if (deleted == 0) {
            throw new ApiException(404, "Không tìm thấy thành viên trong hội thoại");
        }

        List<Participant> remaining =
                participantRepo.listByConversation(conversationId);
        if (remaining.isEmpty()) {
            // Nhóm không còn ai: xóa hội thoại, tin nhắn và bản ghi đã đọc.
            conversationService.deleteGroupInternal(conversationId);
            return deleted;
        }
        // Không còn ADMIN: chuyển quyền cho người vào nhóm sớm nhất.
        boolean hasAdmin = remaining.stream()
                .anyMatch(member -> member.getGroup_role() == GroupRole.ADMIN);
        if (!hasAdmin) {
            Participant successor = remaining.stream()
                    .min(Comparator.comparing(
                            (Participant member) -> member.getJoined_at() == null
                                    ? LocalDateTime.MIN
                                    : member.getJoined_at())
                            .thenComparing(member -> member.getUser_id() == null
                                    ? ""
                                    : member.getUser_id().toString()))
                    .orElse(null);
            if (successor != null) {
                participantRepo.promotingRole(conversationId,
                        successor.getUser_id(), GroupRole.ADMIN);
            }
        }

        if (targetUserId.equals(actorId)) {
            systemMessageService.post(conversationId, actorId,
                    actorName + " đã rời nhóm");
        } else {
            systemMessageService.post(conversationId, actorId,
                    actorName + " đã xóa " + targetName + " khỏi nhóm");
        }
        return deleted;
    }

    /** Thêm thành viên (chỉ ADMIN nhóm); người mới coi như đã đọc tới hiện tại. */
    @Transactional
    public Response addMember(UUID conversationId, List<UUID> memberIds,
                              UUID actorId, boolean systemAdmin) {
        requireGroupAdmin(conversationId, actorId, systemAdmin);
        if (memberIds == null || memberIds.isEmpty()) {
            throw new ApiException(400, "Danh sách thành viên trống");
        }
        Set<UUID> existing = participantRepo.findMemberIds(conversationId);
        // Bỏ null, bỏ chính mình và bỏ id trùng trước khi kiểm tra quyền/giới hạn.
        List<UUID> newcomers = new ArrayList<>();
        Set<UUID> seen = new HashSet<>();
        for (UUID memberId : memberIds) {
            if (memberId == null || memberId.equals(actorId) || !seen.add(memberId)) {
                continue;
            }
            // Người đã ở trong nhóm không tính là thành viên mới.
            if (!existing.contains(memberId)) {
                newcomers.add(memberId);
            }
        }
        for (UUID memberId : newcomers) {
            if (userRepo.findById(memberId) == null) {
                throw new ApiException(404, "Không tìm thấy người dùng " + memberId);
            }
        }
        // Chỉ bạn bè đã ACCEPTED mới được thêm vào nhóm; ADMIN hệ thống không bị giới hạn.
        if (!systemAdmin) {
            for (UUID memberId : newcomers) {
                if (!friendshipRepo.areFriends(actorId, memberId)) {
                    throw new ApiException(400, FRIENDS_ONLY_MESSAGE);
                }
            }
        }
        if (existing.size() + newcomers.size() > MAX_GROUP_MEMBERS) {
            throw new ApiException(400, "Nhóm chỉ được tối đa " + MAX_GROUP_MEMBERS + " thành viên");
        }
        if (!newcomers.isEmpty()) {
            LocalDateTime now = LocalDateTime.now();
            List<Participant> added = new ArrayList<>(newcomers.size());
            for (UUID memberId : newcomers) {
                added.add(new Participant(GroupRole.MEMBER, memberId, conversationId, now));
            }
            participantRepo.persist(added);

            List<String> names = new ArrayList<>(newcomers.size());
            for (UUID memberId : newcomers) {
                names.add(usernameOf(memberId));
            }
            systemMessageService.post(conversationId, actorId,
                    usernameOf(actorId) + " đã thêm " + String.join(", ", names)
                            + " vào nhóm");
        }
        return Response.ok(Map.of("message", "ok", "added", newcomers.size())).build();
    }

    /** Tên hiển thị của một người dùng; fallback khi không tìm thấy. */
    private String usernameOf(UUID userId) {
        if (userId == null) {
            return "Thành viên";
        }
        User user = userRepo.findById(userId);
        return user == null || user.getUsername() == null
                ? "Thành viên"
                : user.getUsername();
    }

    private Conversation requireConversation(UUID conversationId) {
        return conversationRepo.findByIdOptional(conversationId)
                .orElseThrow(() -> new ApiException(404, "Không tìm thấy hội thoại"));
    }

    private void requireGroup(Conversation conversation) {
        if (!"GROUP".equalsIgnoreCase(conversation.getConversation_type())) {
            throw new ApiException(403, "Chỉ chat nhóm mới hỗ trợ thao tác này");
        }
    }

    private void requireMember(UUID conversationId, UUID userId) {
        if (!participantRepo.isMember(conversationId, userId)) {
            throw new ApiException(403, "Bạn không phải thành viên của hội thoại này");
        }
    }

    private void requireGroupAdmin(UUID conversationId, UUID actorId, boolean systemAdmin) {
        Conversation conversation = requireConversation(conversationId);
        requireGroup(conversation);
        requireGroupAdmin(conversation, actorId, systemAdmin);
    }

    private void requireGroupAdmin(Conversation conversation, UUID actorId, boolean systemAdmin) {
        requireMember(conversation.getId(), actorId);
        if (systemAdmin) {
            return;
        }
        if (participantRepo.getRole(conversation.getId(), actorId) != GroupRole.ADMIN) {
            throw new ApiException(403, "Chỉ quản trị viên nhóm có quyền thực hiện");
        }
    }
}

