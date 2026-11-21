package com.meta.junior.service;
import com.meta.junior.common.ApiResponse;
import com.meta.junior.common.BotConstants;
import com.meta.junior.common.SystemRole;
import com.meta.junior.dto.ChangePasswordRequestDTO;
import com.meta.junior.dto.ForgotPasswordRequestDTO;
import com.meta.junior.dto.PageResponseDTO;
import com.meta.junior.dto.RegisterRequestDTO;
import com.meta.junior.dto.ResetPasswordRequestDTO;
import com.meta.junior.dto.UpdateProfileDTO;
import com.meta.junior.dto.UserDTO;
import com.meta.junior.dto.admin.AdminUserDTO;
import com.meta.junior.entity.User;
import com.meta.junior.exception.ApiException;
import com.meta.junior.repository.UserRepo;
import com.meta.junior.service.admin.AdminAuditService;
import com.meta.junior.service.admin.BannedUserRegistry;
import io.quarkus.elytron.security.common.BcryptUtil;
import io.quarkus.hibernate.orm.panache.PanacheQuery;
import io.quarkus.panache.common.Page;
import jakarta.enterprise.context.ApplicationScoped;
import jakarta.inject.Inject;
import jakarta.transaction.Transactional;
import jakarta.ws.rs.core.Response;
import org.eclipse.microprofile.config.inject.ConfigProperty;
import org.eclipse.microprofile.jwt.JsonWebToken;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;

@ApplicationScoped
public class UserService {

    /** Email dạng đơn giản: có @, không khoảng trắng, có phần tên miền sau dấu chấm. */
    private static final Pattern EMAIL_PATTERN =
            Pattern.compile("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$");

    private static final int USERNAME_MIN_LENGTH = 3;
    private static final int USERNAME_MAX_LENGTH = 50;
    private static final int EMAIL_MAX_LENGTH = 254;
    private static final int PASSWORD_MIN_LENGTH = 6;
    private static final int PASSWORD_MAX_LENGTH = 100;
    /** Thời gian sống của token đặt lại mật khẩu. */
    private static final int RESET_TOKEN_MINUTES = 30;
    private static final int NOTE_MAX_LENGTH = 500;
    private static final int ADDRESS_MAX_LENGTH = 255;
    private static final int AVATAR_URL_MAX_LENGTH = 500;
    private static final Set<String> ALLOWED_GENDERS =
            Set.of("male", "female", "unspecified", "other");
    private static final String DEFAULT_AVATAR_URL =
            "https://cdn-icons-png.flaticon.com/512/149/149071.png";

    @Inject
    UserRepo userRepo;

    @Inject
    JsonWebToken jwt;

    @Inject
    EmailService emailService;

    /** Ghi nhật ký cho mọi thao tác ghi của quản trị viên. */
    @Inject
    AdminAuditService adminAuditService;

    /** Cache tài khoản bị khóa để filter chặn token cũ ngay lập tức. */
    @Inject
    BannedUserRegistry bannedUserRegistry;

    /** Mặc định bắt buộc xác thực email; đặt false để demo khi chưa có SMTP. */
    @ConfigProperty(name = "app.auth.require-email-verification", defaultValue = "true")
    boolean requireEmailVerification;

    public List<User> getAll(){
        // Loại tài khoản bot Charles khỏi danh sách người dùng (trang admin, gợi ý...).
        List<User> list = userRepo.find("id <> ?1", BotConstants.CHARLES_BOT_ID).list();
        return list;
    }

    /**
     * Danh sách người dùng cho trang quản trị, lọc theo keyword/role/status và
     * phân trang ngay ở DB. Status: active (không bị khóa), banned, online.
     */
    public PageResponseDTO<AdminUserDTO> searchUsersForAdmin(
            String keyword, String role, String status, int page, int size) {
        return searchUsersForAdmin(keyword, role, status, null, page, size);
    }

    /**
     * Như trên, kèm sắp xếp (P10):
     * {@code newest} (mặc định), {@code active} (hoạt động gần nhất) hoặc
     * {@code name} (tên A-Z). Giá trị khác trả 400.
     */
    public PageResponseDTO<AdminUserDTO> searchUsersForAdmin(
            String keyword, String role, String status, String sort, int page, int size) {
        int safePage = Math.max(0, page);
        int safeSize = size <= 0 ? 20 : Math.min(size, 100);

        StringBuilder hql = new StringBuilder("id <> :botId");
        Map<String, Object> params = new HashMap<>();
        params.put("botId", BotConstants.CHARLES_BOT_ID);

        if (keyword != null && !keyword.isBlank()) {
            hql.append(" and (lower(username) like :keyword or lower(email) like :keyword)");
            params.put("keyword", "%" + keyword.trim().toLowerCase(Locale.ROOT) + "%");
        }
        if (role != null && !role.isBlank()) {
            String normalizedRole = role.trim().toUpperCase(Locale.ROOT);
            if (!isValidRole(normalizedRole)) {
                throw new ApiException(400, "Vai trò không hợp lệ");
            }
            hql.append(" and role = :role");
            params.put("role", SystemRole.valueOf(normalizedRole));
        }
        if (status != null && !status.isBlank()) {
            switch (status.trim().toLowerCase(Locale.ROOT)) {
                case "active" -> hql.append(" and is_active = true and (is_banned = false or is_banned is null)");
                case "banned" -> hql.append(" and is_banned = true");
                case "online" -> hql.append(" and is_online = true and (is_banned = false or is_banned is null)");
                default -> throw new ApiException(400, "Trạng thái lọc không hợp lệ");
            }
        }
        hql.append(orderByForUsers(sort));

        PanacheQuery<User> query = userRepo.find(hql.toString(), params);
        long total = query.count();
        List<AdminUserDTO> items = query.page(Page.of(safePage, safeSize)).list()
                .stream()
                .map(AdminUserDTO::from)
                .toList();
        int totalPages = total == 0 ? 0 : (int) ((total + safeSize - 1) / safeSize);
        return PageResponseDTO.of(items, safePage, safeSize, total, totalPages);
    }

    /** Mệnh đề ORDER BY theo lựa chọn sắp xếp của trang quản trị. */
    private String orderByForUsers(String sort) {
        String normalized = sort == null ? "" : sort.trim().toLowerCase(Locale.ROOT);
        if (normalized.isEmpty() || "newest".equals(normalized)) {
            return " order by created_at desc, username asc";
        }
        if ("active".equals(normalized)) {
            // NULL last_seen xuống cuối, không phụ thuộc NULLS LAST của từng DB.
            return " order by case when last_seen is null then 1 else 0 end asc,"
                    + " last_seen desc, username asc";
        }
        if ("name".equals(normalized)) {
            return " order by lower(username) asc";
        }
        throw new ApiException(400, "Kiểu sắp xếp không hợp lệ (newest|active|name)");
    }

    /**
     * Khóa/mở khóa tài khoản. Không cho admin tự khóa mình hoặc khóa ADMIN khác.
     * Khi khóa, đặt is_online=false và cập nhật cache để filter chặn token cũ.
     */
    @Transactional
    public Response setUserBanned(UUID userId, boolean banned, UUID actorId) {
        User user = userRepo.findById(userId);
        if (user == null) {
            return notFound("Không tìm thấy người dùng");
        }
        if (actorId != null && actorId.equals(userId)) {
            return badRequest("Bạn không thể khóa tài khoản của chính mình");
        }
        if (BotConstants.CHARLES_BOT_ID.equals(userId)) {
            return badRequest("Không thể khóa tài khoản chatbot");
        }
        if (banned && SystemRole.ADMIN.equals(user.getRole())) {
            return badRequest("Không thể khóa tài khoản quản trị viên");
        }

        user.setIs_banned(banned);
        if (banned) {
            user.set_online(false);
            user.setLast_seen(LocalDateTime.now());
            bannedUserRegistry.markBanned(userId);
        } else {
            bannedUserRegistry.markUnbanned(userId);
        }

        adminAuditService.log(actorId, banned ? "BAN_USER" : "UNBAN_USER", "USER", userId.toString(),
                (banned ? "Khóa tài khoản " : "Mở khóa tài khoản ") + user.getUsername());
        return Response.ok(ApiResponse.success(
                banned ? "Đã khóa tài khoản" : "Đã mở khóa tài khoản",
                AdminUserDTO.from(user))).build();
    }

    /**
     * Đổi vai trò USER/ADMIN. Không cho admin tự đổi vai trò của chính mình để
     * tránh tự hạ quyền và mất quyền quản trị.
     */
    @Transactional
    public Response changeUserRole(UUID userId, String role, UUID actorId) {
        User user = userRepo.findById(userId);
        if (user == null) {
            return notFound("Không tìm thấy người dùng");
        }
        if (actorId != null && actorId.equals(userId)) {
            return badRequest("Bạn không thể đổi vai trò của chính mình");
        }
        if (BotConstants.CHARLES_BOT_ID.equals(userId)) {
            return badRequest("Không thể đổi vai trò của chatbot");
        }
        String normalizedRole = role == null ? "" : role.trim().toUpperCase(Locale.ROOT);
        if (!isValidRole(normalizedRole)) {
            return badRequest("Vai trò không hợp lệ");
        }

        SystemRole oldRole = user.getRole();
        user.setRole(SystemRole.valueOf(normalizedRole));
        adminAuditService.log(actorId, "UPDATE_ROLE", "USER", userId.toString(),
                "Đổi vai trò " + user.getUsername() + " từ "
                        + (oldRole == null ? "null" : oldRole.name()) + " sang " + normalizedRole);
        return Response.ok(ApiResponse.success("Đã cập nhật vai trò", AdminUserDTO.from(user))).build();
    }
    @Transactional
    public Response addUser(UserDTO dto){
        if (dto == null) {
            return badRequest("Dữ liệu người dùng không hợp lệ");
        }
        String username = normalize(dto.username);
        String email = normalize(dto.email);
        String password = dto.password == null ? "" : dto.password;
        String invalid = validateAccountFields(username, email, password);
        if (invalid != null) {
            return badRequest(invalid);
        }
        User existing_user = userRepo.find("email = ?1 or username = ?2", email, username).firstResult();
        if(existing_user!=null)
            return badRequest("Email hoặc tên đăng nhập đã tồn tại");

        User newUser = new User();
        newUser.setUsername(username);
        newUser.setEmail(email);
        // Không bao giờ lưu mật khẩu thô.
        newUser.setPassword(BcryptUtil.bcryptHash(password));
        newUser.setRole(dto.role == null ? SystemRole.USER : dto.role);
        newUser.set_online(false);
        newUser.setCreated_at(LocalDateTime.now());
        newUser.set_active(true);

        userRepo.persist(newUser);
        // Tạo tài khoản qua /api/users là thao tác ghi của admin -> ghi nhật ký.
        adminAuditService.log(currentActorId(), "CREATE_USER", "USER", newUser.getId().toString(),
                "Tạo tài khoản " + newUser.getUsername() + " với vai trò " + newUser.getRole());
        return Response.ok(
                Map.of("message", "Adding successfully")
        ).build();
    }
    @Transactional
    public Response updateUser(UUID id, UpdateProfileDTO dto){
        if (dto == null) {
            return badRequest("Dữ liệu hồ sơ không hợp lệ");
        }
        UUID myUserId = UUID.fromString(jwt.getSubject());
        if(!id.equals(myUserId)){
            // Chỉ cho phép tự sửa hồ sơ của chính mình; lỗi quyền trả 403 JSON.
            return Response.status(Response.Status.FORBIDDEN)
                    .entity(Map.of("message", "Bạn không có quyền cập nhật hồ sơ của người khác"))
                    .build();
        }
        User existing_user = userRepo.findById(id);
        if(existing_user==null)
            return Response.status(404)
                    .entity(
                            Map.of("message", "User not found")
                    )
                    .build();

        String username = normalize(dto.username);
        String email = normalize(dto.email);
        String avatarUrl = trimToNull(dto.avatar_url);
        String note = trimToNull(dto.note);
        String address = trimToNull(dto.address);
        String gender = trimToNull(dto.gender);

        if (username.length() < USERNAME_MIN_LENGTH || username.length() > USERNAME_MAX_LENGTH) {
            return badRequest("Tên đăng nhập phải có từ " + USERNAME_MIN_LENGTH + " đến "
                    + USERNAME_MAX_LENGTH + " ký tự");
        }
        if (email.length() > EMAIL_MAX_LENGTH || !EMAIL_PATTERN.matcher(email).matches()) {
            return badRequest("Email không hợp lệ");
        }
        if (avatarUrl != null && (avatarUrl.length() > AVATAR_URL_MAX_LENGTH
                || !(avatarUrl.startsWith("http://") || avatarUrl.startsWith("https://")))) {
            return badRequest("Ảnh đại diện phải là URL http/https hợp lệ");
        }
        if (note != null && note.length() > NOTE_MAX_LENGTH) {
            return badRequest("Tiểu sử tối đa " + NOTE_MAX_LENGTH + " ký tự");
        }
        if (address != null && address.length() > ADDRESS_MAX_LENGTH) {
            return badRequest("Địa chỉ tối đa " + ADDRESS_MAX_LENGTH + " ký tự");
        }
        if (gender != null) {
            gender = gender.toLowerCase(Locale.ROOT);
            if (!ALLOWED_GENDERS.contains(gender)) {
                return badRequest("Giới tính không hợp lệ");
            }
        }
        if (dto.birthday != null && dto.birthday.isAfter(LocalDate.now())) {
            return badRequest("Ngày sinh không được ở tương lai");
        }

        User checkEmail_Username = userRepo
                .find("(email = ?1 or username = ?2) and id <> ?3", email, username, id)
                .firstResult();
        if(checkEmail_Username!=null)
            return badRequest("Email hoặc tên đăng nhập đã tồn tại");

        existing_user.setEmail(email);
        existing_user.setUsername(username);
        existing_user.setAvatar_url(avatarUrl);
        // Các cột hồ sơ mở rộng đã có trong bảng users; null nghĩa là xoá giá trị.
        existing_user.setNote(note);
        existing_user.setBirthday(dto.birthday);
        existing_user.setAddress(address);
        existing_user.setGender(gender);

        return Response.ok(
                Map.of("message", "Updating successfully")
        ).build();
    }

    /**
     * Đổi mật khẩu: bắt buộc xác thực mật khẩu hiện tại trước khi đặt mật khẩu mới.
     * Tách riêng khỏi luồng cập nhật hồ sơ để tránh vô tình ghi đè mật khẩu.
     */
    @Transactional
    public Response changePassword(UUID userId, ChangePasswordRequestDTO dto) {
        User user = userRepo.findById(userId);
        if (user == null) {
            return Response.status(404)
                    .entity(Map.of("message", "User not found"))
                    .build();
        }

        String currentPassword = dto.currentPassword == null ? "" : dto.currentPassword;
        String newPassword = dto.newPassword == null ? "" : dto.newPassword.trim();

        // Hỗ trợ cả hash bcrypt cũ lẫn plaintext (dữ liệu seed) để di trú dần.
        if (!matchesStoredPassword(currentPassword, user.getPassword())) {
            return Response.status(400)
                    .entity(Map.of("message", "Mật khẩu hiện tại không đúng"))
                    .build();
        }
        if (newPassword.length() < PASSWORD_MIN_LENGTH || newPassword.length() > PASSWORD_MAX_LENGTH) {
            return Response.status(400)
                    .entity(Map.of("message", "Mật khẩu mới phải có từ " + PASSWORD_MIN_LENGTH
                            + " đến " + PASSWORD_MAX_LENGTH + " ký tự"))
                    .build();
        }
        if (newPassword.equals(currentPassword)) {
            return Response.status(400)
                    .entity(Map.of("message", "Mật khẩu mới phải khác mật khẩu hiện tại"))
                    .build();
        }

        user.setPassword(BcryptUtil.bcryptHash(newPassword));
        return Response.ok(ApiResponse.success("Đổi mật khẩu thành công", null)).build();
    }
    public boolean isValidRole(String role){
        for(SystemRole r : SystemRole.values()){
            if(r.name().equals(role))
                return true;
        }
        return false;
    }

    //Update user'status
    @Transactional
    public void updateUserStatus(UUID userId, boolean isOnline) {
        User user = userRepo.findById(userId);
        if (user == null) {
            return;
        }
        // Tài khoản bị khóa không được phép chuyển sang online.
        if (Boolean.TRUE.equals(user.getIs_banned())) {
            user.set_online(false);
            user.setLast_seen(LocalDateTime.now());
            return;
        }
        user.set_online(isOnline);
        user.setLast_seen(LocalDateTime.now());
    }

    @Transactional
    public Response registerUser(RegisterRequestDTO dto) {
        if (dto == null) {
            return badRequest("Dữ liệu đăng ký không hợp lệ");
        }
        String username = normalize(dto.username);
        String email = normalize(dto.email);
        String password = dto.password == null ? "" : dto.password;
        String invalid = validateAccountFields(username, email, password);
        if (invalid != null) {
            return badRequest(invalid);
        }
        User existing_user = userRepo.find("email = ?1 or username = ?2", email, username).firstResult();
        if(existing_user!=null)
            return badRequest("Email hoặc tên đăng nhập đã tồn tại");

        User newUser = new User();
        newUser.setUsername(username);
        newUser.setEmail(email);
        newUser.setPassword(BcryptUtil.bcryptHash(password));
        newUser.set_online(false);
        newUser.setCreated_at(LocalDateTime.now());
        newUser.setRole(SystemRole.USER);

        String token = null;
        if (requireEmailVerification) {
            // Tài khoản mới chưa xác thực email.
            newUser.set_active(false);
            token = UUID.randomUUID().toString();
            newUser.setVerification_token(token);
        } else {
            // Chế độ demo: không có SMTP nên cho phép dùng ngay.
            newUser.set_active(true);
        }

        userRepo.persist(newUser);

        if (requireEmailVerification) {
            // Gửi email xác thực (hiện ghi log link vì chưa cấu hình SMTP).
            emailService.sendVerificationEmail(newUser.getEmail(), token);
            return Response.ok(
                    Map.of("message", "Đăng ký thành công. Vui lòng kiểm tra email để xác thực tài khoản.")
            ).build();
        }
        return Response.ok(
                Map.of("message", "Đăng ký thành công. Bạn có thể đăng nhập ngay.")
        ).build();
    }

    /** Xác thực email theo token đã gửi. */
    @Transactional
    public Response verifyEmail(String token) {
        if (token == null || token.isBlank()) {
            return Response.status(400)
                    .entity(Map.of("message", "Thiếu mã xác thực"))
                    .build();
        }
        User user = userRepo.find("verification_token = ?1", token).firstResult();
        if (user == null) {
            return Response.status(400)
                    .entity(Map.of("message", "Mã xác thực không hợp lệ hoặc đã hết hạn"))
                    .build();
        }
        user.set_active(true);
        user.setVerification_token(null);
        return Response.ok(ApiResponse.success("Xác thực email thành công. Bạn có thể đăng nhập.", null)).build();
    }

    /**
     * Gửi yêu cầu đặt lại mật khẩu.
     *
     * Luôn trả CÙNG một thông báo dù email có tồn tại hay không để tránh lộ
     * danh sách tài khoản. Nếu tìm thấy người dùng, tạo token mới + hạn 30 phút
     * rồi nhờ {@link EmailService} ghi link ra log (chưa có SMTP).
     */
    @Transactional
    public Response requestPasswordReset(ForgotPasswordRequestDTO dto) {
        String genericMessage = "Nếu email tồn tại trong hệ thống, chúng tôi đã gửi hướng dẫn "
                + "đặt lại mật khẩu. Vui lòng kiểm tra email.";
        String email = dto == null ? "" : normalize(dto.email);
        if (email.isEmpty() || email.length() > EMAIL_MAX_LENGTH
                || !EMAIL_PATTERN.matcher(email).matches()) {
            return badRequest("Email không hợp lệ");
        }

        User user = userRepo.find("lower(email) = ?1", email.toLowerCase(Locale.ROOT))
                .firstResult();
        if (user != null) {
            String token = UUID.randomUUID().toString();
            user.setReset_token(token);
            user.setReset_token_expiry(LocalDateTime.now().plusMinutes(RESET_TOKEN_MINUTES));
            emailService.sendPasswordResetEmail(user.getEmail(), token);
        }
        return Response.ok(Map.of("message", genericMessage)).build();
    }

    /** Đặt lại mật khẩu bằng token còn hạn (dùng một lần rồi xoá token). */
    @Transactional
    public Response resetPassword(ResetPasswordRequestDTO dto) {
        if (dto == null) {
            return badRequest("Dữ liệu đặt lại mật khẩu không hợp lệ");
        }
        String token = normalize(dto.token);
        String newPassword = dto.new_password == null ? "" : dto.new_password;
        if (token.isEmpty()) {
            return badRequest("Thiếu mã đặt lại mật khẩu");
        }
        if (newPassword.length() < PASSWORD_MIN_LENGTH || newPassword.length() > PASSWORD_MAX_LENGTH) {
            return badRequest("Mật khẩu phải có từ " + PASSWORD_MIN_LENGTH + " đến "
                    + PASSWORD_MAX_LENGTH + " ký tự");
        }
        User user = userRepo.find("reset_token = ?1", token).firstResult();
        if (user == null || user.getReset_token_expiry() == null
                || user.getReset_token_expiry().isBefore(LocalDateTime.now())) {
            return badRequest("Mã đặt lại mật khẩu không hợp lệ hoặc đã hết hạn");
        }
        user.setPassword(BcryptUtil.bcryptHash(newPassword));
        user.setReset_token(null);
        user.setReset_token_expiry(null);
        return Response.ok(ApiResponse.success(
                "Đặt lại mật khẩu thành công. Bạn có thể đăng nhập.", null)).build();
    }


    /**
     * Tìm người dùng theo username rồi tự so mật khẩu (không còn so sánh trong
     * câu query). Nếu mật khẩu đang lưu là plaintext (dữ liệu seed cũ) và khớp
     * thì băm lại bằng bcrypt ngay trong lần đăng nhập này (di trú dần).
     */
    @Transactional
    public User login(String username, String password) {
        if (username == null || username.isBlank() || password == null) {
            return null;
        }
        User existing_user = userRepo.find("username", username.trim()).firstResult();
        if (existing_user == null) {
            return null;
        }
        String storedPassword = existing_user.getPassword();
        if (!matchesStoredPassword(password, storedPassword)) {
            return null;
        }
        if (storedPassword != null && !storedPassword.startsWith("$2")) {
            existing_user.setPassword(BcryptUtil.bcryptHash(password));
        }
        return existing_user;
    }

    public long countAllUsers() {
        // Không tính tài khoản bot Charles trong thống kê người dùng.
        return userRepo.count("id <> ?1", BotConstants.CHARLES_BOT_ID);
    }

    /** Số người dùng đang online (`is_online = true`). */
    public long countOnlineUsers() {
        return userRepo.count("is_online = true and id <> ?1", BotConstants.CHARLES_BOT_ID);
    }

    /**
     * Ẩn danh tài khoản (thay vì xoá cứng) khi admin xoá người dùng.
     * Username dùng tiền tố `deleted_` + 8 ký tự đầu UUID của chính tài khoản
     * nên không vi phạm unique khi xoá nhiều tài khoản (kể cả xoá lại lần hai).
     * Không cho admin tự xoá mình hoặc xoá tài khoản ADMIN khác.
     */
    @Transactional
    public Response anonymizeUser(UUID userId, UUID actorId) {
        User user = userRepo.findById(userId);
        if (user == null) {
            return Response.status(404)
                    .entity(Map.of("message", "Không tìm thấy người dùng"))
                    .build();
        }
        if (actorId != null && actorId.equals(userId)) {
            return badRequest("Bạn không thể xóa tài khoản của chính mình");
        }
        if (SystemRole.ADMIN.equals(user.getRole())) {
            return badRequest("Không thể xóa tài khoản quản trị viên");
        }

        adminAuditService.log(actorId, "DELETE_USER", "USER", userId.toString(),
                "Ẩn danh tài khoản " + user.getUsername());

        String shortId = user.getId().toString().substring(0, 8);
        user.setUsername("deleted_" + shortId);
        user.setEmail("deleted_" + shortId + "@konnexus.local");
        user.setPassword(BcryptUtil.bcryptHash(UUID.randomUUID().toString()));
        user.setAvatar_url(DEFAULT_AVATAR_URL);
        user.set_active(false);
        user.set_online(false);
        user.setLast_seen(LocalDateTime.now());
        user.setVerification_token(null);
        // Xoá thông tin cá nhân còn lại để bảo vệ quyền riêng tư.
        user.setNote(null);
        user.setBirthday(null);
        user.setAddress(null);
        user.setGender(null);

        return Response.ok(Map.of("message", "Đã xóa người dùng thành công")).build();
    }

    /** Kiểm tra username/email/mật khẩu dùng chung cho đăng ký và admin tạo tài khoản. */
    private static String validateAccountFields(String username, String email, String password) {
        if (username.length() < USERNAME_MIN_LENGTH || username.length() > USERNAME_MAX_LENGTH) {
            return "Tên đăng nhập phải có từ " + USERNAME_MIN_LENGTH + " đến "
                    + USERNAME_MAX_LENGTH + " ký tự";
        }
        if (email.length() > EMAIL_MAX_LENGTH || !EMAIL_PATTERN.matcher(email).matches()) {
            return "Email không hợp lệ";
        }
        if (password.length() < PASSWORD_MIN_LENGTH || password.length() > PASSWORD_MAX_LENGTH) {
            return "Mật khẩu phải có từ " + PASSWORD_MIN_LENGTH + " đến "
                    + PASSWORD_MAX_LENGTH + " ký tự";
        }
        return null;
    }

    /**
     * So mật khẩu người dùng nhập với giá trị đang lưu: hỗ trợ bcrypt
     * (`$2a/$2b/$2y`) và plaintext cũ (seed) bằng so sánh hằng thời gian.
     */
    private static boolean matchesStoredPassword(String rawPassword, String storedPassword) {
        if (rawPassword == null || storedPassword == null) {
            return false;
        }
        if (storedPassword.startsWith("$2")) {
            try {
                return BcryptUtil.matches(rawPassword, storedPassword);
            } catch (RuntimeException ex) {
                return false;
            }
        }
        return MessageDigest.isEqual(
                rawPassword.getBytes(StandardCharsets.UTF_8),
                storedPassword.getBytes(StandardCharsets.UTF_8));
    }

    private static String normalize(String value) {
        return value == null ? "" : value.trim();
    }

    /** UUID quản trị viên hiện tại lấy từ JWT; null nếu không có token. */
    private UUID currentActorId() {
        try {
            String subject = jwt == null ? null : jwt.getSubject();
            return subject == null ? null : UUID.fromString(subject);
        } catch (RuntimeException e) {
            return null;
        }
    }

    private static String trimToNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private static Response badRequest(String message) {
        return Response.status(400).entity(Map.of("message", message)).build();
    }

    private static Response notFound(String message) {
        return Response.status(404).entity(Map.of("message", message)).build();
    }

}
