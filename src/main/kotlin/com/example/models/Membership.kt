package com.example.models

import kotlinx.serialization.Serializable

@Serializable
enum class ClubPosition {
    CLUB_MEMBER,
    DEPARTMENT_MANAGER,
    CLUB_MANAGER
}

@Serializable
enum class MembershipStatus {
    PENDING,
    APPROVED,
    REJECTED,
    LEFT,
    REMOVED
}

@Serializable
data class MembershipRequest(
    val clubId: String,
    val position: String
)

@Serializable
data class UpdateMemberPositionRequest(
    val position: String
)

@Serializable
data class MyMembership(
    val id: String,
    val clubId: String,
    val clubName: String,
    val position: ClubPosition,
    val status: MembershipStatus,
    val appliedAt: String,
    val decidedAt: String?
)

@Serializable
data class MyClubMembership(
    val id: String,
    val status: MembershipStatus,
    val position: ClubPosition,
    val appliedAt: String,
    val approvedAt: String?,
    val club: Club
)

@Serializable
data class ClubMember(
    val id: String,
    val participant: RegistrationParticipant,
    val position: ClubPosition,
    val status: MembershipStatus,
    val appliedAt: String,
    val decidedAt: String?
)
