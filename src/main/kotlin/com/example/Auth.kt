package com.example

import com.example.models.User
import com.example.models.UserRole
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.server.application.ApplicationCall

class ApiException(
    val status: HttpStatusCode,
    val code: String,
    override val message: String
) : RuntimeException(message)

fun ApplicationCall.currentUserId(): String? {
    val auth = request.headers[HttpHeaders.Authorization]
    if (auth != null && auth.startsWith("Bearer ")) {
        return auth.removePrefix("Bearer ").trim().ifBlank { null }
    }
    return null
}

// 不传角色：任何登录用户都能访问；传了角色：只有这些角色能访问
fun ApplicationCall.requireUser(vararg allowedRoles: UserRole): User {
    val userId = currentUserId()
        ?: throw ApiException(HttpStatusCode.Unauthorized, "UNAUTHORIZED", "Login required")

    val user = Database.getUserById(userId)
        ?: throw ApiException(HttpStatusCode.Unauthorized, "UNAUTHORIZED", "User not found")

    if (!user.isActive) {
        throw ApiException(HttpStatusCode.Forbidden, "ACCOUNT_INACTIVE", "User account is inactive")
    }
    if (allowedRoles.isNotEmpty() && user.role !in allowedRoles) {
        throw ApiException(HttpStatusCode.Forbidden, "FORBIDDEN", "You do not have permission for this action")
    }
    return user
}