package com.example.models

import kotlinx.serialization.Serializable

@Serializable
data class ApiResponse<T>(
    val success: Boolean = true,
    val data: T
)

@Serializable
data class ApiError(
    val code: String,
    val message: String
)

@Serializable
data class ErrorResponse(
    val success: Boolean = false,
    val error: ApiError
)

@Serializable
data class MessageData(
    val message: String
)
@Serializable
data class PageData<T>(
    val items: List<T>,
    val page: Int,
    val pageSize: Int,
    val total: Int,
    val totalPages: Int
)