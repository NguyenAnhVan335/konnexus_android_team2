package com.meta.junior.controller;

import com.meta.junior.common.ApiResponse;
import com.meta.junior.dto.ReportRequestDTO;
import com.meta.junior.dto.ReportResponseDTO;
import com.meta.junior.service.ReportService;
import io.quarkus.security.Authenticated;
import jakarta.inject.Inject;
import jakarta.validation.Valid;
import jakarta.ws.rs.Consumes;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import org.eclipse.microprofile.jwt.JsonWebToken;

import java.util.UUID;

/** Người dùng gửi báo cáo vi phạm bài viết/bình luận/tài khoản. */
@Path("/api/v1/reports")
@Produces(MediaType.APPLICATION_JSON)
@Consumes(MediaType.APPLICATION_JSON)
@Authenticated
public class ReportController {

    @Inject
    ReportService reportService;

    @Inject
    JsonWebToken jwt;

    @POST
    public Response createReport(@Valid ReportRequestDTO dto) {
        UUID currentUserId = UUID.fromString(jwt.getSubject());
        ReportResponseDTO result = reportService.createReport(currentUserId, dto);
        return Response.status(Response.Status.CREATED)
                .entity(ApiResponse.success("Đã gửi báo cáo vi phạm", result))
                .build();
    }
}
