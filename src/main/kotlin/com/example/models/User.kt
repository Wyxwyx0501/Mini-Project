package com.example.models

import kotlinx.serialization.Serializable

@Serializable
enum class UserRole {
    PARTICIPANT,
    ORGANIZER,
    REVIEWER,
    ADMIN
}

data class User(
    val id: String,
    val username: String,
    val password: String,
    val role: UserRole,
    val clubName: String? = null,
    val isActive: Boolean = true,
    val displayName: String = "",
    val studentId: String? = null,   // 学号，只有 PARTICIPANT 有
    val createdAt: String = "",
    val updatedAt: String = "",
    val isDeleted: Boolean = false
)

@Serializable
data class LoginRequest(
    val username: String,
    val password: String
)

@Serializable
data class UserResponse(
    val id: String,
    val username: String,
    val displayName: String,
    val role: UserRole,
    val clubName: String?,
    val studentId: String?,
    val isActive: Boolean
)

fun User.toUserResponse() = UserResponse(
    id = id,
    username = username,
    displayName = displayName,
    role = role,
    clubName = clubName,
    studentId = studentId,
    isActive = isActive
)

@Serializable
data class LoginData(
    val token: String,
    val user: UserResponse
)
// ===== 管理员接口用的类 =====

@Serializable
data class CreateUserRequest(
    val username: String,
    val password: String,
    val displayName: String,
    val role: String,              // 用 String 接收，角色不合法时能返回清楚的错误
    val clubName: String? = null,
    val studentId: String? = null
)

@Serializable
data class UpdateUserRequest(
    val username: String,
    val password: String? = null,  // 不传表示保留原密码
    val displayName: String,
    val role: String,
    val clubName: String? = null,
    val studentId: String? = null
)

@Serializable
data class UpdateUserStatusRequest(
    val isActive: Boolean
)

// 返回给管理员的用户信息，不含密码
@Serializable
data class AdminUserResponse(
    val id: String,
    val username: String,
    val displayName: String,
    val role: UserRole,
    val clubName: String?,
    val studentId: String?,
    val isActive: Boolean,
    val createdAt: String,
    val updatedAt: String
)

fun User.toAdminResponse() = AdminUserResponse(
    id = id,
    username = username,
    displayName = displayName,
    role = role,
    clubName = clubName,
    studentId = studentId,
    isActive = isActive,
    createdAt = createdAt,
    updatedAt = updatedAt
)