package com.meta.junior.websocket;

import io.quarkus.websockets.next.OpenConnections;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import org.jboss.logging.Logger;

import java.util.UUID;

/**
 * Gửi JSON tới mọi kết nối WebSocket đang mở trong một phòng chat.
 *
 * Dùng chung cho ChatWebSocket (tin nhắn realtime) và MessageController
 * (tin nhắn gửi qua REST vẫn phải hiện ngay ở các client đang mở WS).
 */
@ApplicationScoped
public class ChatBroadcaster {

    private static final Logger LOG = Logger.getLogger(ChatBroadcaster.class);

    @Inject
    OpenConnections connections;

    /**
     * Broadcast một chuỗi JSON tới tất cả kết nối có path param
     * {@code conversation_id} trùng với phòng.
     */
    public void broadcast(UUID conversationId, String json) {
        if (conversationId == null || json == null) {
            return;
        }
        String roomId = conversationId.toString();
        connections.forEach(connection -> {
            try {
                if (roomId.equals(connection.pathParam("conversation_id"))) {
                    connection.sendTextAndAwait(json);
                }
            } catch (Exception e) {
                // Một kết nối lỗi không được làm hỏng việc gửi cho các kết nối còn lại.
                LOG.warnf("Bỏ qua kết nối lỗi khi broadcast phòng %s: %s", roomId, e.getMessage());
            }
        });
    }
}
