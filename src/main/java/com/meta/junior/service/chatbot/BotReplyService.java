package com.meta.junior.service.chatbot;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.meta.junior.common.BotConstants;
import com.meta.junior.controller.admin.AdminController;
import com.meta.junior.dto.chat.message.MessageResponseDTO;
import com.meta.junior.dto.chat.message.MessageViewDTO;
import com.meta.junior.service.MessageService;
import com.meta.junior.websocket.ChatBroadcaster;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import org.jboss.logging.Logger;

import java.util.List;
import java.util.Locale;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;

/**
 * Xử lý tin nhắn có tag {@code @charles} và trả lời với tư cách bot.
 *
 * Được gọi từ cả WebSocket (ChatWebSocket) lẫn REST (MessageController) để bot
 * hoạt động với mọi đường gửi tin.
 *
 * Nguyên tắc:
 * - Gọi AI bất đồng bộ để không chặn luồng gửi tin.
 * - LƯU tin của bot vào DB TRƯỚC, sau đó broadcast chính entity đã lưu
 *   (nhờ vậy client nhận được id/created_at thật, không phải id tạm).
 * - Mọi lỗi đều ghi log và trả một tin nhắn thân thiện cho người dùng.
 */
@ApplicationScoped
public class BotReplyService {

    private static final Logger LOG = Logger.getLogger(BotReplyService.class);

    private static final String DISABLED_REPLY =
            "Trời nóng quá nên tôi đang nghỉ mát không tiện giúp bạn mất rùi. Thông cảm chút nhoa <3!";
    private static final String EMPTY_PROMPT_REPLY =
            "Bạn nhắn \"@charles <câu hỏi>\" để mình trả lời nhé. Ví dụ: @charles tóm tắt cuộc trò chuyện này.";
    private static final String ERROR_REPLY =
            "Charles đang gặp sự cố, bạn thử lại sau nhé!";
    private static final String SUMMARY_KEYWORD = "tóm tắt";

    @Inject
    MessageService messageService;

    @Inject
    ChatbotService chatbotService;

    @Inject
    ChatBroadcaster broadcaster;

    @Inject
    ObjectMapper objectMapper;

    /** Tin nhắn có bắt đầu bằng "@charles" không (không phân biệt hoa/thường). */
    public boolean isBotMentioned(String content) {
        return content != null
                && content.trim().toLowerCase(Locale.ROOT).startsWith(BotConstants.CHARLES_MENTION);
    }

    /**
     * Xử lý sau khi tin nhắn của người dùng đã được lưu và broadcast.
     * Không làm gì nếu tin nhắn không tag bot.
     */
    public void handleUserMessage(UUID conversationId, String content) {
        if (conversationId == null || !isBotMentioned(content)) {
            return;
        }

        String prompt = content.trim()
                .substring(BotConstants.CHARLES_MENTION.length())
                .trim();

        // Giữ cơ chế bật/tắt bot ở trang quản trị.
        if (!AdminController.isBotActive()) {
            CompletableFuture.runAsync(() -> sendBotReplyQuietly(conversationId, DISABLED_REPLY));
            return;
        }

        if (prompt.isEmpty()) {
            CompletableFuture.runAsync(() -> sendBotReplyQuietly(conversationId, EMPTY_PROMPT_REPLY));
            return;
        }

        broadcastTyping(conversationId);

        CompletableFuture.runAsync(() -> {
            try {
                String answer;
                if (prompt.toLowerCase(Locale.ROOT).contains(SUMMARY_KEYWORD)) {
                    answer = chatbotService.summerize(buildChatHistory(conversationId));
                } else {
                    answer = chatbotService.ask(prompt);
                }

                if (answer == null || answer.isBlank()) {
                    throw new IllegalStateException("AI trả về nội dung rỗng");
                }
                sendBotReply(conversationId, answer);
            } catch (Exception e) {
                LOG.error("Charles không trả lời được tin nhắn trong phòng " + conversationId, e);
                sendBotReplyQuietly(conversationId, ERROR_REPLY);
            }
        });
    }

    /** Gộp 20 tin nhắn gần nhất (đã sắp theo thời gian) thành lịch sử cho AI. */
    private String buildChatHistory(UUID conversationId) {
        List<MessageResponseDTO> recentMessages = messageService.getRecentMessages(conversationId);
        StringBuilder history = new StringBuilder("Đây là lịch sử trò chuyện gần đây của nhóm:\n");
        for (MessageResponseDTO message : recentMessages) {
            history.append("- ")
                    .append(message.username)
                    .append(": ")
                    .append(message.content)
                    .append('\n');
        }
        return history.toString();
    }

    private void broadcastTyping(UUID conversationId) {
        broadcaster.broadcast(conversationId, "{\"type\":\"TYPING\", \"senderId\":\"bot_charles\"}");
    }

    /**
     * Lưu tin nhắn của bot rồi broadcast entity thật.
     * Lỗi được ghi log nhưng không ném ra ngoài (chạy trong luồng async).
     */
    private void sendBotReply(UUID conversationId, String content) {
        MessageViewDTO saved = messageService.sendMessage(
                BotConstants.CHARLES_BOT_ID, conversationId, content, null);

        ObjectNode node = objectMapper.valueToTree(saved);
        node.put("type", "CHAT");
        try {
            broadcaster.broadcast(conversationId, objectMapper.writeValueAsString(node));
        } catch (JsonProcessingException e) {
            LOG.error("Không thể broadcast tin nhắn của Charles", e);
        }
    }

    /** Dùng trong catch: không để lỗi khi gửi tin báo lỗi làm sập luồng async. */
    private void sendBotReplyQuietly(UUID conversationId, String content) {
        try {
            sendBotReply(conversationId, content);
        } catch (Exception e) {
            LOG.error("Không thể lưu/broadcast tin nhắn báo lỗi của Charles", e);
        }
    }
}
