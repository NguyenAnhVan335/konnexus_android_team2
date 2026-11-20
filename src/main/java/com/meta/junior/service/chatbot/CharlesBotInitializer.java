package com.meta.junior.service.chatbot;

import com.meta.junior.common.BotConstants;
import com.meta.junior.repository.UserRepo;
import io.quarkus.narayana.jta.QuarkusTransaction;
import io.quarkus.runtime.StartupEvent;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.enterprise.event.Observes;
import jakarta.inject.Inject;
import org.jboss.logging.Logger;

import java.time.LocalDateTime;
import java.util.UUID;

/**
 * Bảo đảm tài khoản bot "Charles" luôn tồn tại trong bảng users.
 *
 * Lý do: MessageService lưu tin nhắn của bot với user_id = CHARLES_BOT_ID.
 * Nếu DB chưa có user này (ví dụ DB cũ chưa từng chat với bot) thì khóa ngoại
 * hoặc màn hình chat sẽ lỗi. Observer chạy lúc khởi động và chèn bằng native
 * INSERT để không phụ thuộc entity/validation.
 */
@ApplicationScoped
public class CharlesBotInitializer {

    private static final Logger LOG = Logger.getLogger(CharlesBotInitializer.class);

    @Inject
    UserRepo userRepo;

    void onStart(@Observes StartupEvent event) {
        try {
            boolean exists = QuarkusTransaction.requiringNew()
                    .call(() -> userRepo.findById(BotConstants.CHARLES_BOT_ID) != null);
            if (exists) {
                return;
            }

            QuarkusTransaction.requiringNew().run(() -> userRepo.getEntityManager()
                    .createNativeQuery("""
                            insert into users
                                (id, username, email, password, role, is_online, is_active, created_at)
                            values
                                (:id, :username, :email, :password, :role, false, false, :createdAt)
                            """)
                    .setParameter("id", BotConstants.CHARLES_BOT_ID)
                    .setParameter("username", BotConstants.CHARLES_BOT_NAME)
                    .setParameter("email", BotConstants.CHARLES_BOT_EMAIL)
                    // Mật khẩu ngẫu nhiên: bot không đăng nhập bằng tài khoản này.
                    .setParameter("password", UUID.randomUUID().toString())
                    .setParameter("role", "USER")
                    .setParameter("createdAt", LocalDateTime.now())
                    .executeUpdate());

            LOG.info("Đã tạo tài khoản bot Charles trong bảng users.");
        } catch (Exception e) {
            // Không chặn khởi động ứng dụng nếu việc tạo bot thất bại.
            LOG.error("Không thể khởi tạo tài khoản bot Charles", e);
        }
    }
}
