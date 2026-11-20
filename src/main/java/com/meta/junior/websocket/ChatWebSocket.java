package com.meta.junior.websocket;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.meta.junior.dto.chat.message.MessageRequestDTO;
import com.meta.junior.entity.Message;
import com.meta.junior.service.MessageReadService;
import com.meta.junior.service.MessageService;
import com.meta.junior.service.chatbot.BotReplyService;
import io.quarkus.security.Authenticated;
import io.quarkus.websockets.next.OnClose;
import io.quarkus.websockets.next.OnOpen;
import io.quarkus.websockets.next.OnTextMessage;
import io.quarkus.websockets.next.PathParam;
import io.quarkus.websockets.next.WebSocket;
import io.quarkus.websockets.next.WebSocketConnection;
import jakarta.inject.Inject;
import org.eclipse.microprofile.jwt.JsonWebToken;
import org.jboss.logging.Logger;

import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

@WebSocket(path = "/chat/{conversation_id}")
@Authenticated
public class ChatWebSocket {

    private static final Logger LOG = Logger.getLogger(ChatWebSocket.class);

    @Inject
    MessageService messageService;

    @Inject
    MessageReadService msgReadService;

    @Inject
    BotReplyService botReplyService;

    @Inject
    ChatBroadcaster broadcaster;

    @Inject
    JsonWebToken jwt;

    @Inject
    ObjectMapper objectMapper;

    // Dùng Map để nhớ connection nào của user nào
    private static final Map<String, String> connectionUserMap = new ConcurrentHashMap<>();

    @OnOpen
    public void onOpen(WebSocketConnection connection, @PathParam("conversation_id") String conversationId) {
        String userId = jwt.getSubject();
        connectionUserMap.put(connection.id(), userId);
        LOG.infof("User [%s] joined the group chat [%s]!", userId, conversationId);
    }

    @OnTextMessage
    public void onMessage(MessageRequestDTO request, @PathParam("conversation_id") String conversationId)
            throws JsonProcessingException {
        UUID senderId = UUID.fromString(jwt.getSubject());
        UUID roomId = UUID.fromString(conversationId);

        if ("TYPING".equals(request.type)) {
            broadcaster.broadcast(roomId,
                    "{\"type\":\"TYPING\", \"senderId\":\"" + senderId + "\"}");
            return;
        }

        if ("READ".equals(request.type)) {
            msgReadService.markAsRead(request.message_id, senderId);
            broadcaster.broadcast(roomId,
                    "{\"type\":\"READ\", \"userId\":\"" + senderId
                            + "\", \"message_id\":\"" + request.message_id + "\"}");
            return;
        }

        Message savedMessage = messageService.sendMessage(
                senderId, roomId, request.content, request.attachment_url);

        ObjectNode userMsgNode = objectMapper.valueToTree(savedMessage);
        userMsgNode.put("type", "CHAT");
        broadcaster.broadcast(roomId, objectMapper.writeValueAsString(userMsgNode));

        // Bot Charles dùng chung logic với REST: lưu DB trước rồi mới broadcast.
        botReplyService.handleUserMessage(roomId, request.content);
    }

    @OnClose
    public void onClose(WebSocketConnection connection, @PathParam("conversation_id") String conversationId) {
        String userId = connectionUserMap.getOrDefault(connection.id(), jwt.getSubject());
        LOG.infof("User [%s] left the group chat [%s]!", userId, conversationId);

        // Không đánh dấu offline ở đây: người dùng có thể chỉ đóng màn hình
        // chat trong khi vẫn đang dùng app. Trạng thái online do heartbeat/
        // vòng đời ứng dụng quản lý qua PUT /api/users/status.

        // Dọn rác
        connectionUserMap.remove(connection.id());
    }
}