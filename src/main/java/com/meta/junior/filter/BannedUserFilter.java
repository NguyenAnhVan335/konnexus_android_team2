package com.meta.junior.filter;

import com.meta.junior.service.admin.BannedUserRegistry;
import jakarta.annotation.Priority;
import jakarta.inject.Inject;
import jakarta.ws.rs.Priorities;
import jakarta.ws.rs.container.ContainerRequestContext;
import jakarta.ws.rs.container.ContainerRequestFilter;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import jakarta.ws.rs.ext.Provider;
import org.eclipse.microprofile.jwt.JsonWebToken;

import java.util.Map;
import java.util.UUID;

/**
 * Từ chối các request REST của tài khoản đã bị quản trị viên khóa, kể cả khi
 * token cũ vẫn còn hạn. Danh sách UUID bị khóa đọc từ cache trong bộ nhớ
 * (BannedUserRegistry) nên không phát sinh truy vấn DB trên mỗi request.
 */
@Provider
@Priority(Priorities.AUTHENTICATION + 100)
public class BannedUserFilter implements ContainerRequestFilter {

    @Inject
    JsonWebToken jwt;

    @Inject
    BannedUserRegistry bannedUserRegistry;

    @Override
    public void filter(ContainerRequestContext requestContext) {
        String subject;
        try {
            subject = jwt.getSubject();
        } catch (RuntimeException e) {
            // Không có token hợp lệ: để tầng xác thực xử lý như bình thường.
            return;
        }
        if (subject == null || subject.isBlank()) {
            return;
        }
        UUID userId;
        try {
            userId = UUID.fromString(subject);
        } catch (IllegalArgumentException e) {
            return;
        }
        if (bannedUserRegistry.isBanned(userId)) {
            requestContext.abortWith(Response.status(Response.Status.FORBIDDEN)
                    .type(MediaType.APPLICATION_JSON)
                    .entity(Map.of("message", "Tài khoản đã bị khóa"))
                    .build());
        }
    }
}
