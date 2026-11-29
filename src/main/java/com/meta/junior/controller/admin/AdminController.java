package com.meta.junior.controller.admin;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ArrayNode;
import com.fasterxml.jackson.databind.node.ObjectNode;
import com.meta.junior.common.ApiResponse;
import com.meta.junior.dto.admin.AdminNotifyRequestDTO;
import com.meta.junior.dto.admin.AdminReportUpdateDTO;
import com.meta.junior.dto.admin.AnnouncementRequestDTO;
import com.meta.junior.dto.admin.BanUserRequestDTO;
import com.meta.junior.dto.admin.BotConfigUpdateDTO;
import com.meta.junior.dto.admin.UpdateRoleRequestDTO;
import com.meta.junior.repository.PostRepo;
import com.meta.junior.service.ConversationService;
import com.meta.junior.service.MessageService;
import com.meta.junior.service.NotificationService;
import com.meta.junior.service.PresenceService;
import com.meta.junior.service.ReportService;
import com.meta.junior.service.UserService;
import com.meta.junior.service.admin.AdminAuditService;
import com.meta.junior.service.admin.AdminExportService;
import com.meta.junior.service.admin.AdminPostService;
import com.meta.junior.service.admin.AdminStatsService;
import com.meta.junior.service.admin.AdminUserDetailService;
import com.meta.junior.service.admin.AnnouncementService;
import com.meta.junior.service.admin.SystemConfigService;
import com.meta.junior.service.admin.SystemHealthService;
import jakarta.annotation.security.RolesAllowed;
import jakarta.inject.Inject;
import jakarta.validation.Valid;
import jakarta.ws.rs.*;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import org.eclipse.microprofile.jwt.JsonWebToken;

import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.Map;
import java.util.UUID;

/**
 * API quản trị hệ thống. Mọi endpoint đều yêu cầu role ADMIN.
 * Các endpoint cũ (/dashboard, /users/list, /rooms/list, /bot/toggle) được giữ
 * nguyên để FE cũ tiếp tục chạy; endpoint mới trả ApiResponse + PageResponseDTO.
 */
@Path("/api/admin")
@Produces(MediaType.APPLICATION_JSON)
@Consumes(MediaType.APPLICATION_JSON)
@RolesAllowed("ADMIN")
public class AdminController {

    @Inject
    UserService userService;

    @Inject
    MessageService messageService;

    @Inject
    ConversationService conversationService;

    @Inject
    PresenceService presenceService;

    @Inject
    PostRepo postRepo;

    @Inject
    AdminStatsService adminStatsService;

    @Inject
    AdminAuditService adminAuditService;

    @Inject
    SystemConfigService systemConfigService;

    @Inject
    AdminPostService adminPostService;

    @Inject
    AdminUserDetailService adminUserDetailService;

    @Inject
    AdminExportService adminExportService;

    @Inject
    AnnouncementService announcementService;

    @Inject
    SystemHealthService systemHealthService;

    @Inject
    ReportService reportService;

    @Inject
    NotificationService notificationService;

    @Inject
    ObjectMapper objectMapper;

    @Inject
    JsonWebToken jwt;

    /**
     * Trạng thái bot đọc từ SystemConfig (cache trong bộ nhớ, cập nhật khi toggle).
     * Giữ method static để BotReplyService cũ vẫn dùng được nếu cần.
     */
    public static boolean isBotActive() {
        return SystemConfigService.isBotEnabledCached();
    }

    private UUID currentAdminId() {
        return UUID.fromString(jwt.getSubject());
    }

    @GET
    @Path("/dashboard")
    public Response getDashboardData() {
        ObjectNode response = objectMapper.createObjectNode();

        // Dọn trạng thái online hết hạn trước khi đếm để dashboard không hiển thị
        // những user đã tắt app từ lâu.
        presenceService.expireStalePresence();

        response.put("totalUsers", userService.countAllUsers());
        response.put("onlineUsers", userService.countOnlineUsers());
        response.put("totalPosts", postRepo.count("isDeleted = false"));
        response.put("totalMessages", messageService.countAllMessages());
        response.put("totalMessagesToday", messageService.countMessagesToday());
        response.put("totalRooms", conversationService.countAllConversations());

        response.put("isBotEnabled", systemConfigService.isBotEnabled());
        // Số token thật do BotReplyService cộng dồn trong SystemConfig.
        response.put("botTokensUsed", systemConfigService.getLong(SystemConfigService.KEY_BOT_ESTIMATED_TOKENS));

        // Backend chưa lưu phiên làm việc nên KHÔNG bịa "số giờ sử dụng": trả null
        // để frontend hiển thị "Chưa có dữ liệu".
        response.putNull("totalUsageHours");

        // Biểu đồ 7 ngày dùng dữ liệu thật (đếm tin nhắn theo ngày), thay cho số giả lập.
        ArrayNode chartData = objectMapper.createArrayNode();
        LocalDate today = LocalDate.now();
        DateTimeFormatter formatter = DateTimeFormatter.ofPattern("dd/MM");
        Map<LocalDate, Long> messagesByDay = messageService.countMessagesByDay(7);
        for (int i = 6; i >= 0; i--) {
            LocalDate day = today.minusDays(i);
            ObjectNode dayNode = objectMapper.createObjectNode();
            dayNode.put("date", day.format(formatter));
            dayNode.put("messages", messagesByDay.getOrDefault(day, 0L));
            chartData.add(dayNode);
        }
        response.set("chartData", chartData);

        return Response.ok(response).build();
    }

    /** Bật/tắt chatbot; trạng thái lưu ở SystemConfig key bot.enabled. */
    @POST
    @Path("/bot/toggle")
    public Response toggleBot(Map<String, Boolean> request) {
        Boolean enabled = request == null ? null : request.get("enabled");
        if (enabled == null) {
            return Response.status(Response.Status.BAD_REQUEST)
                    .entity(Map.of("message", "Thiếu trạng thái bật/tắt bot"))
                    .build();
        }
        systemConfigService.setBotEnabled(enabled);
        adminAuditService.log(currentAdminId(),
                enabled ? "ENABLE_BOT" : "DISABLE_BOT",
                "SYSTEM_CONFIG",
                SystemConfigService.KEY_BOT_ENABLED,
                enabled ? "Bật chatbot Charles" : "Tắt chatbot Charles");
        return Response.ok(ApiResponse.success(
                enabled ? "Đã bật chatbot Charles" : "Đã tắt chatbot Charles",
                Map.of("enabled", enabled))).build();
    }

    /**
     * Thống kê thật cho dashboard quản trị.
     * {@code days} = 7 hoặc 30 (giá trị khác được kẹp về 1..90).
     */
    @GET
    @Path("/stats")
    public Response getStats(@QueryParam("days") Integer days) {
        int window = days == null || days <= 0 ? 7 : Math.min(days, 90);
        return Response.ok(ApiResponse.success(adminStatsService.getStats(window))).build();
    }

    /** Danh sách người dùng có lọc + phân trang ở server. */
    @GET
    @Path("/users")
    public Response getUsers(@QueryParam("keyword") String keyword,
                             @QueryParam("role") String role,
                             @QueryParam("status") String status,
                             @QueryParam("sort") String sort,
                             @QueryParam("page") @DefaultValue("0") int page,
                             @QueryParam("size") @DefaultValue("20") int size) {
        return Response.ok(ApiResponse.success(
                userService.searchUsersForAdmin(keyword, role, status, sort, page, size))).build();
    }

    /** Hồ sơ + thống kê + 5 hoạt động gần nhất của một người dùng. */
    @GET
    @Path("/users/{id}/detail")
    public Response getUserDetail(@PathParam("id") UUID userId) {
        return Response.ok(ApiResponse.success(
                adminUserDetailService.getDetail(userId))).build();
    }

    /** Gửi thông báo SYSTEM riêng cho một người dùng và ghi audit. */
    @POST
    @Path("/users/{id}/notify")
    public Response notifyUser(@PathParam("id") UUID userId,
                               @Valid AdminNotifyRequestDTO dto) {
        if (dto == null || dto.message() == null || dto.message().isBlank()) {
            return Response.status(Response.Status.BAD_REQUEST)
                    .entity(Map.of("message", "Nội dung thông báo không được để trống"))
                    .build();
        }
        adminUserDetailService.notifyUser(currentAdminId(), userId, dto.message());
        return Response.ok(ApiResponse.success("Đã gửi thông báo riêng",
                Map.of("sent", true))).build();
    }

    /** Khóa/mở khóa tài khoản người dùng. */
    @PUT
    @Path("/users/{id}/ban")
    public Response banUser(@PathParam("id") UUID userId, BanUserRequestDTO dto) {
        if (dto == null || dto.banned() == null) {
            return Response.status(Response.Status.BAD_REQUEST)
                    .entity(Map.of("message", "Thiếu trạng thái khóa tài khoản"))
                    .build();
        }
        return userService.setUserBanned(userId, dto.banned(), currentAdminId());
    }

    /** Đổi vai trò USER/ADMIN của một tài khoản. */
    @PUT
    @Path("/users/{id}/role")
    public Response updateUserRole(@PathParam("id") UUID userId, UpdateRoleRequestDTO dto) {
        if (dto == null || dto.role() == null || dto.role().isBlank()) {
            return Response.status(Response.Status.BAD_REQUEST)
                    .entity(Map.of("message", "Thiếu vai trò cần cập nhật"))
                    .build();
        }
        return userService.changeUserRole(userId, dto.role(), currentAdminId());
    }

    @GET
    @Path("/users/list")
    public Response getManageUsers() {
        return Response.ok(userService.getAll()).build();
    }

    @DELETE
    @Path("/users/{id}")
    public Response deleteUserByAdmin(@PathParam("id") UUID userId) {
        // actorId để service chặn admin tự xoá chính mình.
        UUID actorId = UUID.fromString(jwt.getSubject());
        return userService.anonymizeUser(userId, actorId);
    }

    /** Danh sách phòng chat kèm số thành viên/tin nhắn + phân trang ở server. */
    @GET
    @Path("/rooms")
    public Response getRooms(@QueryParam("keyword") String keyword,
                             @QueryParam("page") @DefaultValue("0") int page,
                             @QueryParam("size") @DefaultValue("20") int size) {
        return Response.ok(ApiResponse.success(
                conversationService.getAdminRooms(keyword, page, size))).build();
    }

    @GET
    @Path("/rooms/list")
    public Response getManageRooms() {
        return Response.ok(conversationService.getAllRooms()).build();
    }

    @DELETE
    @Path("/rooms/{id}")
    public Response deleteRoomByAdmin(@PathParam("id") UUID conversation_id) {
        // Admin hệ thống không đi qua kiểm tra quyền của chủ phòng.
        // deleteGroupInternal đã dọn message_reads -> messages -> participants -> conversation.
        conversationService.deleteGroupInternal(conversation_id);
        adminAuditService.log(currentAdminId(), "DELETE_ROOM", "CONVERSATION",
                conversation_id.toString(), "Xóa phòng chat và toàn bộ tin nhắn liên quan");
        return Response.ok(ApiResponse.success("Đã xóa phòng chat", null)).build();
    }

    /** Nhật ký thao tác quản trị, mới nhất trước, kèm username admin. */
    @GET
    @Path("/audit")
    public Response getAuditLogs(@QueryParam("page") @DefaultValue("0") int page,
                                 @QueryParam("size") @DefaultValue("20") int size) {
        return Response.ok(ApiResponse.success(
                adminAuditService.getAuditLogs(page, size))).build();
    }

    /** Danh sách bài viết cho kiểm duyệt, lọc theo từ khóa + trạng thái xóa. */
    @GET
    @Path("/posts")
    public Response getPosts(@QueryParam("keyword") String keyword,
                             @QueryParam("deleted") @DefaultValue("all") String deleted,
                             @QueryParam("author") String author,
                             @QueryParam("from") String from,
                             @QueryParam("to") String to,
                             @QueryParam("page") @DefaultValue("0") int page,
                             @QueryParam("size") @DefaultValue("20") int size) {
        return Response.ok(ApiResponse.success(
                adminPostService.getPosts(keyword, deleted, author, from, to, page, size))).build();
    }

    /** Xóa mềm bài viết, gửi thông báo SYSTEM cho tác giả và ghi audit. */
    @DELETE
    @Path("/posts/{id}")
    public Response deletePostByAdmin(@PathParam("id") UUID postId) {
        return Response.ok(ApiResponse.success("Đã xóa bài viết",
                adminPostService.softDelete(currentAdminId(), postId))).build();
    }

    /** Khôi phục bài viết đã xóa mềm và ghi audit. */
    @POST
    @Path("/posts/{id}/restore")
    @Consumes(MediaType.WILDCARD)
    public Response restorePostByAdmin(@PathParam("id") UUID postId) {
        return Response.ok(ApiResponse.success("Đã khôi phục bài viết",
                adminPostService.restore(currentAdminId(), postId))).build();
    }

    /** Danh sách báo cáo vi phạm kèm trích đoạn đối tượng + tên người báo cáo. */
    @GET
    @Path("/reports")
    public Response getReports(@QueryParam("status") String status,
                               @QueryParam("target_type") String targetType,
                               @QueryParam("page") @DefaultValue("0") int page,
                               @QueryParam("size") @DefaultValue("20") int size) {
        return Response.ok(ApiResponse.success(
                reportService.getReports(status, targetType, page, size))).build();
    }

    /** Xử lý báo cáo: RESOLVED/DISMISSED kèm hành động DELETE_TARGET/BAN_USER/NONE. */
    @PUT
    @Path("/reports/{id}")
    public Response handleReport(@PathParam("id") UUID reportId, AdminReportUpdateDTO dto) {
        if (dto == null || dto.status() == null) {
            return Response.status(Response.Status.BAD_REQUEST)
                    .entity(Map.of("message", "Thiếu trạng thái xử lý báo cáo"))
                    .build();
        }
        return Response.ok(ApiResponse.success("Đã xử lý báo cáo",
                reportService.handleReport(currentAdminId(), reportId, dto.status(), dto.action()))).build();
    }

    /** Gửi thông báo hệ thống cho mọi user đang active, lưu lịch sử và ghi audit. */
    @POST
    @Path("/announcements")
    public Response createAnnouncement(@Valid AnnouncementRequestDTO dto) {
        UUID adminId = currentAdminId();
        int created = announcementService.announce(adminId, dto.message());
        adminAuditService.log(adminId, "CREATE_ANNOUNCEMENT", "ANNOUNCEMENT", "ALL_USERS",
                "Gửi thông báo tới " + created + " người dùng: " + dto.message());
        return Response.status(Response.Status.CREATED)
                .entity(ApiResponse.success("Đã gửi thông báo hệ thống",
                        Map.of("created", created)))
                .build();
    }

    /** Lịch sử thông báo hệ thống đã gửi, mới nhất trước. */
    @GET
    @Path("/announcements")
    public Response getAnnouncements(@QueryParam("page") @DefaultValue("0") int page,
                                     @QueryParam("size") @DefaultValue("20") int size) {
        return Response.ok(ApiResponse.success(
                announcementService.getHistory(page, size))).build();
    }

    /** Cấu hình Charles: prompt hệ thống, model và giới hạn lượt/giờ. */
    @GET
    @Path("/bot/config")
    public Response getBotConfig() {
        return Response.ok(ApiResponse.success(
                systemConfigService.getBotConfig())).build();
    }

    /** Lưu cấu hình Charles; trường null giữ nguyên, ghi audit thao tác ghi. */
    @PUT
    @Path("/bot/config")
    public Response updateBotConfig(BotConfigUpdateDTO dto) {
        if (dto == null) {
            return Response.status(Response.Status.BAD_REQUEST)
                    .entity(Map.of("message", "Thiếu dữ liệu cấu hình bot"))
                    .build();
        }
        UUID adminId = currentAdminId();
        boolean modelChanging = dto.model() != null
                && !dto.model().isBlank()
                && !dto.model().trim().equals(systemConfigService.getBotModel());
        var config = systemConfigService.updateBotConfig(
                dto.system_prompt(), dto.model(), dto.max_replies_per_user_per_hour());
        adminAuditService.log(adminId, "UPDATE_BOT_CONFIG", "SYSTEM_CONFIG", "BOT",
                "Cập nhật cấu hình Charles: model=" + config.model()
                        + ", giới hạn/giờ=" + config.max_replies_per_user_per_hour()
                        + (modelChanging ? " (model mới cần restart BE)" : ""));
        return Response.ok(ApiResponse.success("Đã lưu cấu hình Charles", config)).build();
    }

    /** Kiểm tra cấu hình bot (không gọi AI, không lộ API key). */
    @GET
    @Path("/bot/health")
    public Response getBotHealth() {
        return Response.ok(ApiResponse.success(
                systemHealthService.checkBotHealth())).build();
    }

    /** Sức khỏe hệ thống: DB, WebSocket, tin/giờ, bộ nhớ JVM, uptime, bot. */
    @GET
    @Path("/system/health")
    public Response getSystemHealth() {
        return Response.ok(ApiResponse.success(
                systemHealthService.getSystemHealth())).build();
    }

    /** Xuất danh sách người dùng dạng CSV (UTF-8 BOM, chống CSV injection). */
    @GET
    @Path("/export/users.csv")
    @Produces("text/csv")
    public Response exportUsersCsv() {
        return csvResponse(adminExportService.usersCsv(), "users.csv");
    }

    /** Xuất số liệu 30 ngày gần nhất dạng CSV (UTF-8 BOM, chống CSV injection). */
    @GET
    @Path("/export/stats.csv")
    @Produces("text/csv")
    public Response exportStatsCsv() {
        return csvResponse(adminExportService.statsCsv(), "stats.csv");
    }

    private Response csvResponse(byte[] bytes, String fileName) {
        return Response.ok(bytes)
                .type("text/csv;charset=UTF-8")
                .header("Content-Disposition", "attachment; filename=\"" + fileName + "\"")
                .build();
    }

}