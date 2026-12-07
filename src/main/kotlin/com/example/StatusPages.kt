package com.example

import com.example.models.ApiError
import com.example.models.ErrorResponse
import io.ktor.http.*
import io.ktor.server.application.*
import io.ktor.server.plugins.BadRequestException
import io.ktor.server.plugins.ContentTransformationException
import io.ktor.server.plugins.statuspages.*
import io.ktor.server.response.*

fun Application.configureStatusPages() {
    install(StatusPages) {

        // 路由里 throw 的业务错误
        exception<ApiException> { call, cause ->
            call.respond(cause.status, ErrorResponse(error = ApiError(cause.code, cause.message)))
        }

        // JSON 格式错误、缺少必填字段
        exception<BadRequestException> { call, _ ->
            call.respond(
                HttpStatusCode.BadRequest,
                ErrorResponse(error = ApiError("VALIDATION_ERROR", "Invalid request data"))
            )
        }

        exception<ContentTransformationException> { call, _ ->
            call.respond(
                HttpStatusCode.BadRequest,
                ErrorResponse(error = ApiError("VALIDATION_ERROR", "A valid JSON request body is required"))
            )
        }

        // 其他没预料到的错误
        exception<Throwable> { call, cause ->
            call.application.log.error("Unhandled error", cause)
            call.respond(
                HttpStatusCode.InternalServerError,
                ErrorResponse(error = ApiError("INTERNAL_ERROR", "Internal server error"))
            )
        }
    }
}
