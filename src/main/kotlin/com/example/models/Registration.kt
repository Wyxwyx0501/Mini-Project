package com.example.models

import kotlinx.serialization.Serializable

@Serializable
data class Registration(
    val id: String,           // 报名记录自己的 ID
    val activityId: String,   // 关联的活动 ID
    val studentId: String,    // Participant user ID; the student number is stored in users.student_id.
    val studentName: String,  // 姓名
    val registerTime: String,  // 报名时间
    val status: String = "REGISTERED"
)
@Serializable
data class RegistrationRequest(
    val activityId: String
)

@Serializable
data class RegistrationResult(
    val id: String,
    val activityId: String,
    val status: String,
    val registeredAt: String,
    val registeredCount: Int,
    val capacity: Int
)
@Serializable
data class MyRegistrationResponse(
    val id: String,
    val status: String,
    val registeredAt: String,
    val activity: Activity
)

@Serializable
data class RegistrationParticipant(
    val id: String,
    val displayName: String,
    val studentId: String?
)

@Serializable
data class ActivityRegistrationResponse(
    val id: String,
    val participant: RegistrationParticipant,
    val registeredAt: String,
    val status: String
)
