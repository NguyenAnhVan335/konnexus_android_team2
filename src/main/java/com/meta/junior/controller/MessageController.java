package com.meta.junior.controller;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.meta.junior.dto.chat.message.MessageRequestDTO;
import com.meta.junior.dto.chat.message.MessageViewDTO;
import com.meta.junior.service.MessageService;
import com.meta.junior.service.chatbot.BotReplyService;
import com.meta.junior.websocket.ChatBroadcaster;
import io.quarkus.security.Authenticated;
import jakarta.inject.Inject;
import jakarta.ws.rs.*;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import org.eclipse.microprofile.jwt.JsonWebToken;
import org.jboss.logging.Logger;

import java.util.List;
import java.util.UUID;

@Path("/api/messages")
@Produces(MediaType.APPLICATION_JSON)
@Consumes(MediaType.APPLICATION_JSON)
@Authenticated
public class MessageController {

    private static final Logger LOG = Logger.getLogger(MessageController.class);

    @Inject
    MessageService messageService;

    @Inject
    BotReplyService botReplyService;

    @Inject
    ChatBroadcaster chatBroadcaster;

    @Inject
    ObjectMapper objectMapper;

    @Inject
    JsonWebToken jwt;

    @GET
    @Path("/{conversation_id}")
    public Response getMessages(
            @PathParam("conversation_id") UUID conversation_id,
            @QueryParam("page") @DefaultValue("0") int page,
            @QueryParam("size") @DefaultValue("50") int size
    ){
        UUID user_id = UUID.fromString(jwt.getSubject());
        List<MessageViewDTO> messages = messageService.getMessages(conversation_id, user_id, page, size);
        return Response.ok(messages).build();
    }

    @POST
    public Response sendMessage(MessageRequestDTO request) {
        UUID senderId = UUID.fromString(jwt.getSubject());
        MessageViewDTO savedMsg = messageService.sendMessage(
                senderId, request.conversation_id, request.content, request.attachment_url);

        // Tin nhắn gửi qua REST vẫn phải xuất hiện ngay ở các client đang mở WebSocket.
        try {
            ObjectNode node = objectMapper.valueToTree(savedMsg);
            node.put("type", "CHAT");
            chatBroadcaster.broadcast(request.conversation_id, objectMapper.writeValueAsString(node));
        } catch (JsonProcessingException e) {
            LOG.error("Không thể broadcast tin nhắn REST trong phòng " + request.conversation_id, e);
        }

        // Kích hoạt Charles cho cả luồng REST (trước đây chỉ WebSocket mới có).
        botReplyService.handleUserMessage(request.conversation_id, request.content);

        return Response.status(Response.Status.CREATED).entity(savedMsg).build();
    }

    @GET
    @Path("/recent/{id}")
    public Response getRecentMessage(@PathParam("id") UUID conversation_id){
        UUID viewerId = UUID.fromString(jwt.getSubject());
        return Response.ok(messageService.getRecentMessages(conversation_id, viewerId)).build();
    }
}
