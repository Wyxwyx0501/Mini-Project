package com.example.models

import kotlinx.serialization.Serializable

@Serializable
data class ApproveReviewRequest(
    val comment: String? = null
)

@Serializable
data class RejectReviewRequest(val comment: String)

@Serializable
data class ReviewDetails(
    val activityId: String,
    val decision: String,
    val reviewerComment: String?,
    val reviewerId: String?,
    val reviewedAt: String?,
    val hasPoster: Boolean,
    val posterUrl: String?,
    val hasVenueConflict: Boolean,
    val conflicts: List<VenueConflict>,
    val activity: Activity
)

@Serializable
data class ReviewVenueConflicts(
    val activityId: String,
    val hasVenueConflict: Boolean,
    val conflicts: List<VenueConflict>
)

@Serializable
data class ReviewResponse(
    val success: Boolean,
    val data: ReviewResult
)

@Serializable
data class ReviewResult(
    val activityId: String,
    val status: String,
    val message: String
)
