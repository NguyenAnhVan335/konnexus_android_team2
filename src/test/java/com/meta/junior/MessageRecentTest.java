package com.meta.junior;

import com.meta.junior.common.BotConstants;
import com.meta.junior.dto.chat.message.MessageResponseDTO;
import com.meta.junior.entity.Message;
import com.meta.junior.entity.User;
import com.meta.junior.repository.MessageRepo;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.MessageService;
import io.quarkus.test.TestTransaction;
import io.quarkus.test.junit.QuarkusTest;
import jakarta.inject.Inject;
import org.junit.jupiter.api.Test;

import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;

/**
 * Kiểm thử MessageService.getRecentMessages trên H2.
 *
 * Bao phủ 3 lỗi cũ:
 * 1. SELECT trả (content, username) đảo so với constructor (username, content).
 * 2. Lấy 20 tin CŨ nhất thay vì 20 tin MỚI nhất.
 * 3. INNER JOIN làm mất tin của user không tồn tại (bot Charles).
 */
@QuarkusTest
@TestTransaction
class MessageRecentTest {

    @Inject
    MessageService messageService;

    @Inject
    MessageRepo messageRepo;

    @Inject
    UserRepo userRepo;

    @Test
    void returnsLatestTwentyInChronologicalOrderWithCorrectFields() {
        UUID conversationId = UUID.randomUUID();

        User alice = new User();
        String suffix = UUID.randomUUID().toString().substring(0, 8);
        alice.setUsername("alice_" + suffix);
        alice.setEmail("alice_" + suffix + "@test.local");
        alice.setPassword("secret");
        alice.set_active(true);
        userRepo.persist(alice);

        // user không tồn tại trong bảng users: phải hiển thị tên "Charles".
        UUID missingUserId = UUID.randomUUID();
        LocalDateTime baseTime = LocalDateTime.of(2026, 1, 1, 12, 0);
        UUID botId = BotConstants.CHARLES_BOT_ID;

        // 25 tin nhắn: chẵn -> alice, lẻ -> user không tồn tại.
        for (int i = 1; i <= 25; i++) {
            UUID senderId = (i % 2 == 0) ? alice.getId() : missingUserId;
            if (i == 25) {
                // Tin mới nhất dùng đúng ID bot để kiểm tra nhánh CASE của bot.
                senderId = botId;
            }
            persistMessage(conversationId, senderId, "tin " + i, null, baseTime.plusMinutes(i));
        }

        // Tin có tệp đính kèm bị loại khỏi lịch sử tóm tắt, dù mới nhất.
        persistMessage(conversationId, alice.getId(), "tin kèm ảnh", "https://cdn.test/a.png",
                baseTime.plusMinutes(26));

        List<MessageResponseDTO> recent = messageService.getRecentMessages(conversationId);

        // Chỉ 20 tin MỚI nhất: tin 6..25 (bỏ tin 1..5 và tin kèm ảnh).
        assertEquals(20, recent.size());
        assertEquals("tin 6", recent.get(0).content);
        assertEquals("alice_" + suffix, recent.get(0).username);
        assertEquals("tin 25", recent.get(19).content);
        assertEquals(BotConstants.CHARLES_BOT_NAME, recent.get(19).username);

        // Thứ tự thời gian tăng dần.
        for (int i = 0; i < recent.size(); i++) {
            assertEquals("tin " + (i + 6), recent.get(i).content);
        }

        // Tin của user không tồn tại vẫn còn trong danh sách với tên Charles.
        assertEquals(BotConstants.CHARLES_BOT_NAME, recent.get(1).username);
        assertEquals("tin 7", recent.get(1).content);
    }

    private void persistMessage(UUID conversationId, UUID senderId, String content,
                                String attachmentUrl, LocalDateTime createdAt) {
        Message message = new Message();
        message.setConversation_id(conversationId);
        message.setUser_id(senderId);
        message.setContent(content);
        message.setAttachment_url(attachmentUrl);
        message.setCreated_at(createdAt);
        messageRepo.persist(message);
    }
}
