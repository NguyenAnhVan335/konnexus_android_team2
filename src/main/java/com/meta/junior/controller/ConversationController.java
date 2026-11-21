package com.meta.junior.controller;
import com.meta.junior.common.SystemRole;
import com.meta.junior.dto.chat.conversation.AddMemberRequestDTO;
import com.meta.junior.dto.chat.conversation.ConversationSummaryDTO;
import com.meta.junior.dto.chat.conversation.ConversationSettingsDTO;
import com.meta.junior.dto.chat.conversation.CreateGroupRequestDTO;
import com.meta.junior.dto.chat.conversation.MemberResponseDTO;
import com.meta.junior.dto.chat.conversation.UpdateConvDTO;
import com.meta.junior.dto.chat.user.PromotingRoleDTO;
import com.meta.junior.service.ConversationService;
import com.meta.junior.service.ParticipantService;
import io.quarkus.security.Authenticated;
import jakarta.inject.Inject;
import jakarta.ws.rs.*;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import org.eclipse.microprofile.jwt.JsonWebToken;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@Path("/api/conversations")
@Produces(MediaType.APPLICATION_JSON)
@Consumes(MediaType.APPLICATION_JSON)
@Authenticated
public class ConversationController {

    @Inject
    ConversationService conversationService;

    @Inject
    JsonWebToken jwt;

    @Inject
    ParticipantService participantService;

    @POST
    @Authenticated
    public Response createGroupChat(CreateGroupRequestDTO dto){
        UUID creator_id = UUID.fromString(jwt.getSubject());
        ConversationSummaryDTO summary =
                conversationService.createGroupChat(creator_id, dto.title, dto.memberIds, dto.avatar_url,
                        isSystemAdmin());
        return Response.ok(summary).build();
    }
    @GET
    @Authenticated
    public Response getMyConversations(){
        UUID myId = UUID.fromString(jwt.getSubject());
        return Response.ok(conversationService.getUserConversations(myId)).build();
    }

    @POST
    @Path("/direct/{userId}")
    @Authenticated
    public Response getOrCreateDirect(@PathParam("userId") UUID otherUserId){
        UUID myId = UUID.fromString(jwt.getSubject());
        return Response.ok(conversationService.getOrCreateDirect(myId, otherUserId)).build();
    }

    @GET
    @Path("/{id}/online-users")
    @Authenticated
    public Response getOnlineUsers(@PathParam("id") UUID conversationId){
        UUID myId = UUID.fromString(jwt.getSubject());
        List<UUID> onlineUserIds = conversationService.getOnlineUsersId(conversationId, myId);
        return Response.ok(onlineUserIds).build();
    }

    //Get participants in conversation
    @GET
    @Path("/{id}/members")
    @Authenticated
    public Response getMembers(@PathParam("id") UUID conversationId){
        UUID myId = UUID.fromString(jwt.getSubject());
        List<MemberResponseDTO> members = participantService.getMembers(conversationId, myId);
        return Response.ok(members).build();
    }

    /** Đánh dấu đã đọc toàn bộ hội thoại (dùng khi mở màn hình chat). */
    @POST
    @Path("/{id}/read")
    @Authenticated
    public Response markRead(@PathParam("id") UUID conversationId){
        UUID myId = UUID.fromString(jwt.getSubject());
        conversationService.markRead(conversationId, myId);
        return Response.ok(Map.of("message", "ok")).build();
    }

    /** Bật/tắt thông báo hoặc ghim hội thoại cho riêng người dùng hiện tại. */
    @PUT
    @Path("/{id}/settings")
    @Authenticated
    public Response updateSettings(@PathParam("id") UUID conversationId,
                                   ConversationSettingsDTO dto){
        UUID myId = UUID.fromString(jwt.getSubject());
        return Response.ok(conversationService.updateSettings(conversationId, myId, dto)).build();
    }

    @PUT
    @Path(("/{id}"))
    @Authenticated
    public Response updateConv(@PathParam("id") UUID conversation_id, UpdateConvDTO dto){
        UUID myId = UUID.fromString(jwt.getSubject());
        return conversationService.updateConv(conversation_id, dto, myId, isSystemAdmin());
    }


    //Promoting user's role
    @PUT
    @Path("/{id}/members/{user_id}/role")
    @Authenticated
    public Response promotingRole(
            @PathParam("id") UUID conversation_id,
            @PathParam("user_id") UUID user_id,
            PromotingRoleDTO dto
            ){
        UUID myId = UUID.fromString(jwt.getSubject());
        long updated_row = participantService.promotingRole(
                conversation_id, user_id, dto.role, myId, isSystemAdmin());
        return Response.ok(Map.of("updated_row", updated_row)).build();
    }

    //Kick user out of group (hoặc thành viên tự rời khi user_id = chính mình)
    @DELETE
    @Path("/{id}/members/{user_id}")
    @Authenticated
    public Response kickUser(
            @PathParam("id") UUID conversation_id,
            @PathParam("user_id") UUID user_id
    ){
        UUID myId = UUID.fromString(jwt.getSubject());
        long deleted_row = participantService.removeMember(
                conversation_id, user_id, myId, isSystemAdmin());
        return Response.ok(Map.of("deleted_row", deleted_row)).build();
    }

    @DELETE
    @Path("/{id}")
    @Authenticated
    public Response deleteGroup(@PathParam("id") UUID conversation_id){
        UUID myId = UUID.fromString(jwt.getSubject());
        return conversationService.deleteGroup(conversation_id, myId, isSystemAdmin());
    }

    //Add member to conversation
    @POST
    @Path("/{id}/members")
    @Authenticated
    public Response addMember(
            @PathParam("id") UUID conversation_id,
            AddMemberRequestDTO dto
    ){
        UUID myId = UUID.fromString(jwt.getSubject());
        return participantService.addMember(conversation_id, dto.memberIds, myId, isSystemAdmin());
    }

    /** ADMIN hệ thống (JWT group) được phép quản lý mọi phòng chat. */
    private boolean isSystemAdmin() {
        return jwt.getGroups() != null && jwt.getGroups().contains(SystemRole.ADMIN.name());
    }

}
