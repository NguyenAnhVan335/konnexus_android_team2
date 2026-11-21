package com.meta.junior.controller.auth;

import com.meta.junior.dto.ForgotPasswordRequestDTO;
import com.meta.junior.dto.LoginRequestDTO;
import com.meta.junior.dto.RegisterRequestDTO;
import com.meta.junior.dto.ResetPasswordRequestDTO;
import com.meta.junior.service.UserService;
import com.meta.junior.service.auth.JwtService;
import jakarta.annotation.security.PermitAll;
import jakarta.inject.Inject;
import jakarta.ws.rs.GET;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.QueryParam;
import jakarta.ws.rs.core.Response;

@Path("/api/auth")
public class AuthController {

    @Inject
    JwtService service;
    @Inject
    UserService user_service;

    @POST
    @Path("/login")
    @PermitAll
    public Response login(LoginRequestDTO dto){
        return service.getToken(dto);
    }

    @POST
    @Path("/register")
    @PermitAll
    public Response sign_up(RegisterRequestDTO dto){
        return user_service.registerUser(dto);
    }

    /** Xác thực email qua link chứa token (mở từ email). */
    @GET
    @Path("/verify")
    @PermitAll
    public Response verify(@QueryParam("token") String token){
        return user_service.verifyEmail(token);
    }

    /** Gửi email đặt lại mật khẩu; luôn trả cùng thông báo để không lộ email. */
    @POST
    @Path("/forgot-password")
    @PermitAll
    public Response forgot_password(ForgotPasswordRequestDTO dto){
        return user_service.requestPasswordReset(dto);
    }

    /** Đặt lại mật khẩu bằng token còn hạn (30 phút). */
    @POST
    @Path("/reset-password")
    @PermitAll
    public Response reset_password(ResetPasswordRequestDTO dto){
        return user_service.resetPassword(dto);
    }

}
