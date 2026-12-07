package com.example.models

import kotlinx.serialization.Serializable

@Serializable
data class Club(
    val id: String,
    val clubName: String,
    val category: String,
    val description: String,
    val advisorName: String,
    val capacity: Int,
    val memberCount: Int,
    val posterUrl: String?,
    val myMembershipStatus: MembershipStatus?,
    val myRequestedPosition: ClubPosition?,
    val isRecruiting: Boolean = false,
    val recruitmentStatus: String = "CLOSED"
)
