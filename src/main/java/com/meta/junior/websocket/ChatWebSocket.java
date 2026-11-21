package com.meta.junior.websocket;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.meta.junior.dto.chat.message.MessageRequestDTO;
import com.meta.junior.dto.chat.message.MessageViewDTO;
import com.meta.junior.repository.ParticipantRepo;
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

import java.util.Locale;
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

    @Inject
    ParticipantRepo participantRepo;

    // Dùng Map để nhớ connection nào của user nào
    private static final Map<String, String> connectionUserMap = new ConcurrentHashMap<>();

    @OnOpen
    public void onOpen(WebSocketConnection connection, @PathParam("conversation_id") String conversationId) {
        String userId = jwt.getSubject();
        UUID roomId = parseUuid(conversationId);
        UUID uid = parseUuid(userId);
        if (roomId == null || uid == null) {
            LOG.warnf("Đóng kết nối chat với tham số không hợp lệ: user=%s, room=%s", userId, conversationId);
            connection.closeAndAwait();
            return;
        }
        // Phân quyền: chỉ thành viên của hội thoại mới được mở WebSocket.
        if (!participantRepo.isMember(roomId, uid)) {
            LOG.warnf("User [%s] không phải thành viên phòng [%s] - đóng kết nối", userId, conversationId);
            connection.closeAndAwait();
            return;
        }
        connectionUserMap.put(connection.id(), userId);
        LOG.infof("User [%s] joined the group chat [%s]!", userId, conversationId);
    }

    @OnTextMessage
    public void onMessage(MessageRequestDTO request, @PathParam("conversation_id") String conversationId) {
        // Một exception trong lúc xử lý không được làm đóng kết nối của cả phòng.
        try {
            if (request == null) {
                return;
            }
            UUID senderId = parseUuid(jwt.getSubject());
            UUID roomId = parseUuid(conversationId);
            if (senderId == null || roomId == null) {
                LOG.warnf("Bỏ qua tin nhắn WS với tham số không hợp lệ ở phòng %s", conversationId);
                return;
            }
            if (!participantRepo.isMember(roomId, senderId)) {
                LOG.warnf("User [%s] không phải thành viên phòng [%s] - bỏ qua tin nhắn WS",
                        senderId, conversationId);
                return;
            }

            // type null/blank được coi là CHAT (client cũ không gửi type).
            String type = (request.type == null || request.type.isBlank())
                    ? "CHAT"
                    : request.type.trim().toUpperCase(Locale.ROOT);

            switch (type) {
                case "TYPING" -> broadcastTyping(roomId, senderId);
                case "READ" -> handleRead(roomId, senderId, request.message_id);
                default -> handleChat(roomId, senderId, request);
            }
        } catch (Exception e) {
            LOG.errorf(e, "Lỗi xử lý tin nhắn WebSocket trong phòng %s", conversationId);
        }
    }

    private void broadcastTyping(UUID roomId, UUID senderId) {
        ObjectNode node = objectMapper.createObjectNode();
        node.put("type", "TYPING");
        node.put("senderId", senderId.toString());
        broadcaster.broadcast(roomId, node.toString());
    }

    private void handleRead(UUID roomId, UUID senderId, UUID messageId) {
        if (messageId != null) {
            msgReadService.markAsRead(messageId, senderId);
        }
        ObjectNode node = objectMapper.createObjectNode();
        node.put("type", "READ");
        node.put("userId", senderId.toString());
        if (messageId != null) {
            node.put("message_id", messageId.toString());
        }
        broadcaster.broadcast(roomId, node.toString());
    }

    private void handleChat(UUID roomId, UUID senderId, MessageRequestDTO request) {
        MessageViewDTO savedMessage = messageService.sendMessage(
                senderId, roomId, request.content, request.attachment_url, request.reply_to_id);

        ObjectNode userMsgNode = objectMapper.valueToTree(savedMessage);
        userMsgNode.put("type", "CHAT");
        broadcaster.broadcast(roomId, userMsgNode.toString());

        // Bot Charles dùng chung logic với REST: lưu DB trước rồi mới broadcast.
        botReplyService.handleUserMessage(senderId, roomId, request.content);
    }

    private UUID parseUuid(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return UUID.fromString(value.trim());
        } catch (IllegalArgumentException e) {
            return null;
        }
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