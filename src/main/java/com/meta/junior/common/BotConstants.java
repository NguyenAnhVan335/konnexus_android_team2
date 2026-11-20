package com.meta.junior.common;

import java.util.UUID;

/**
 * Hằng số dùng chung cho chatbot "Charles".
 *
 * Đặt ở package common để cả repository (loại bot khỏi danh sách/tìm kiếm)
 * và service đều dùng được mà không phụ thuộc vòng tròn.
 */
public final class BotConstants {

    /** ID cố định của user bot "Charles" trong bảng users. */
    public static final UUID CHARLES_BOT_ID = UUID.fromString("2d61b0d1-1512-494b-ba1d-bf1c55de1173");

    /** Tên hiển thị của bot. */
    public static final String CHARLES_BOT_NAME = "Charles";

    /** Email cố định của bot (dùng khi tự tạo tài khoản lúc khởi động). */
    public static final String CHARLES_BOT_EMAIL = "charles@bot.konnexus.local";

    /** Tiền tố kích hoạt bot trong tin nhắn. */
    public static final String CHARLES_MENTION = "@charles";

    private BotConstants() {
        // Utility class - ngăn ngừa khởi tạo đối tượng
    }
}
