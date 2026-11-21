package com.meta.junior.common;

/**
 * Mức API của backend, dùng cho màn "Sức khỏe hệ thống".
 *
 * <p>Tăng mỗi khi bổ sung nhóm endpoint công khai mới để client/QA đối chiếu
 * phiên bản. P10 (chi tiết người dùng, cấu hình bot, export CSV, health,
 * lịch sử thông báo, lọc nâng cao) nâng từ 1 lên 2.</p>
 */
public final class ApiVersion {

    public static final int API_LEVEL = 2;

    private ApiVersion() {
    }
}
