package com.example.models

import kotlinx.serialization.Serializable
import kotlinx.serialization.SerialName

@Serializable
data class Activity(
    val id: String,
    val title: String,
    val location: String = "",

    val startTime: String,
    val endTime: String,

    val capacity: Int,
    @SerialName("registrationDeadline")
    val deadline: String,

    val status: String = "PENDING",

    val organizerId: String,
    val clubName: String,

    // Poster information
    val hasPoster: Boolean = false,
    @SerialName("posterUrl")
    val posterPath: String? = null,

    // Review information
    @SerialName("reviewerComment")
    val reviewComment: String? = null,
    val reviewerId: String? = null,
    val reviewedAt: String? = null,
    val registeredCount: Int? = null,
    val registrationState: String? = null,

    val description: String = "",
    val category: String = "",
    val venueId: String? = null,
    val coordinatorName: String = "",
    val schedule: String = "",
    val hasVenueConflict: Boolean? = null,
    val conflicts: List<VenueConflict>? = null,
    val organizer: ActivityOrganizer? = null
)
@Serializable
data class UpdateActivityRequest(
    val title: String,
    val location: String = "",
    val startTime: String,
    val endTime: String,
    val capacity: Int,
    @SerialName("registrationDeadline")
    val deadline: String,

    val description: String,
    val category: String,
    val venueId: String,
    val coordinatorName: String,
    val schedule: String
)

@Serializable
data class WithdrawActivityResult(
    val id: String,
    val status: String = "CANCELLED",
    val cancelledAt: String
)

@Serializable
data class VenueConflict(
    @SerialName("activityId")
    val id: String,
    @SerialName("activityTitle")
    val title: String,
    val location: String,
    val startTime: String,
    val endTime: String,
    val venueId: String,
    val message: String
)

@Serializable
data class ActivityOrganizer(
    val id: String,
    val clubName: String
)
