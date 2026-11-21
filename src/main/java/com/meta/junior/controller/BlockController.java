package com.meta.junior.controller;

import com.meta.junior.service.BlockService;
import io.quarkus.security.Authenticated;
import jakarta.inject.Inject;
import jakarta.ws.rs.*;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import org.eclipse.microprofile.jwt.JsonWebToken;

import java.util.UUID;

/** Quản lý danh sách chặn của người dùng hiện tại. */
@Path("/api/blocks")
@Produces(MediaType.APPLICATION_JSON)
@Consumes(MediaType.APPLICATION_JSON)
@Authenticated
public class BlockController {

    @Inject
    BlockService blockService;

    @Inject
    JsonWebToken jwt;

    @GET
    public Response listBlocked() {
        UUID myId = UUID.fromString(jwt.getSubject());
        return Response.ok(blockService.listBlocked(myId)).build();
    }

    @POST
    @Path("/{userId}")
    public Response block(@PathParam("userId") UUID userId) {
        UUID myId = UUID.fromString(jwt.getSubject());
        return Response.ok(blockService.blockUser(myId, userId)).build();
    }

    @DELETE
    @Path("/{userId}")
    public Response unblock(@PathParam("userId") UUID userId) {
        UUID myId = UUID.fromString(jwt.getSubject());
        return Response.ok(blockService.unblockUser(myId, userId)).build();
    }
}
