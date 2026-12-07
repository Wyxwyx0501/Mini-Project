package com.example

import java.time.LocalDateTime
import java.time.format.DateTimeParseException
import java.util.UUID
import java.time.format.DateTimeFormatter

import com.example.models.Activity
import com.example.models.LoginRequest
import com.example.models.UserRole
import com.example.models.ReviewResponse
import com.example.models.ReviewResult
import com.example.models.ApproveReviewRequest

import com.example.models.RegistrationRequest
import com.example.models.UpdateActivityRequest

import io.ktor.http.HttpStatusCode
import io.ktor.server.application.*
import io.ktor.server.request.* // 必须加这个，用来接收数据
import io.ktor.server.response.*
import io.ktor.server.routing.*

import com.example.models.User
import com.example.models.CreateUserRequest
import com.example.models.UpdateUserRequest
import com.example.models.UpdateUserStatusRequest
import com.example.models.toAdminResponse
import com.example.models.ApiResponse
import com.example.models.LoginData
import com.example.models.MessageData
import com.example.models.toUserResponse
import com.example.models.ClubPosition
import com.example.models.MembershipRequest
import com.example.models.MembershipStatus
import com.example.models.UpdateMemberPositionRequest
import io.ktor.http.ContentType
import io.ktor.http.content.*
import io.ktor.server.http.content.staticFiles
import io.ktor.utils.io.readAvailable
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext
import java.io.File
import java.net.URI

private val clubPosterDirectory = File("uploads/clubs")
private const val MAX_CLUB_POSTER_BYTES = 5 * 1024 * 1024

// 活动类型选项
// Activity category options
private val activityCategories = listOf(
    "Workshop",
    "Technology",
    "Music",
    "Community",
    "Skills",
    "Arts",
    "Culture",
    "Sports"
)

// 路由注册入口
// Route registration entry point
fun Application.configureRouting(){
    routing {
        // 海报上传、删除与静态文件访问
        // Poster upload, deletion and static file access
        posterRoutes()

        // 社团海报静态文件访问
        // Static file access for club posters
        if (!clubPosterDirectory.isDirectory && !clubPosterDirectory.mkdirs()) {
            error("Cannot create club poster directory")
        }
        staticFiles("/uploads/clubs", clubPosterDirectory)

        // ===== 服务状态 =====
        // ===== Service status =====

        get("/") {
            call.respondText("Server is running!")
        }

        // ===== 登录、当前用户与退出 =====
        // ===== Login, current user and logout =====

        post("/api/login") {
            val request = call.receive<LoginRequest>()

            if (request.username.isBlank() || request.password.isBlank()) {
                throw ApiException(
                    HttpStatusCode.BadRequest, "VALIDATION_ERROR",
                    "Username and password cannot be blank")
            }

            val user = Database.getUserByUsername(request.username.trim())

            if (user == null || user.password != request.password) {
                throw ApiException(
                    HttpStatusCode.Unauthorized, "INVALID_CREDENTIALS",
                    "Invalid username or password")
            }
            if (!user.isActive) {
                throw ApiException(
                    HttpStatusCode.Forbidden, "ACCOUNT_INACTIVE",
                    "User account is inactive")
            }

            // 约定：token 就是用户 id
            call.respond(ApiResponse(data = LoginData(token = user.id, user = user.toUserResponse())))
        }

        get("/api/me") {
            val user = call.requireUser()
            call.respond(ApiResponse(data = user.toUserResponse()))
        }

        post("/api/logout") {
            call.requireUser()
            // 服务器端不让 token 失效，由前端删除本地保存的 token（已知限制）
            call.respond(ApiResponse(data = MessageData("Logged out successfully")))
        }

        // ===== 管理员用户管理 =====
        // ===== Administrator user management =====

        route("/api/admin/users") {
            get {
                call.requireUser(UserRole.ADMIN)
                val role = call.request.queryParameters["role"]?.let { parseManagedRole(it) }
                val active = call.request.queryParameters["isActive"]?.let {
                    it.toBooleanStrictOrNull()
                        ?: throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
                            "isActive must be true or false")
                }
                val users = Database.searchUsers(
                    call.request.queryParameters["search"]?.trim()?.ifBlank { null }, role, active
                )
                call.respond(ApiResponse(data = users.map { it.toAdminResponse() }))
            }

            get("/{userId}") {
                call.requireUser(UserRole.ADMIN)
                val user = Database.getUserById(call.parameters["userId"]!!)
                    ?: throw ApiException(HttpStatusCode.NotFound, "NOT_FOUND", "User not found")
                call.respond(ApiResponse(data = user.toAdminResponse()))
            }

            post {
                call.requireUser(UserRole.ADMIN)
                val request = call.receive<CreateUserRequest>()
                val role = validateManagedUser(request.username, request.password,
                    request.displayName, request.role, request.clubName, request.studentId)
                val now = Database.nowText()
                val user = Database.createManagedUser(User(
                    id = UUID.randomUUID().toString(),
                    username = request.username.trim(),
                    password = request.password,
                    displayName = request.displayName.trim(),
                    role = role,
                    clubName = request.clubName?.trim(),
                    studentId = request.studentId?.trim(),
                    createdAt = now,
                    updatedAt = now
                ))
                call.respond(HttpStatusCode.Created, ApiResponse(data = user.toAdminResponse()))
            }

            put("/{userId}") {
                call.requireUser(UserRole.ADMIN)
                val request = call.receive<UpdateUserRequest>()
                validateManagedUser(request.username, request.password, request.displayName,
                    request.role, request.clubName, request.studentId)
                val user = Database.updateManagedUser(call.parameters["userId"]!!, request)
                call.respond(ApiResponse(data = user.toAdminResponse()))
            }

            patch("/{userId}/status") {
                call.requireUser(UserRole.ADMIN)
                val request = call.receive<UpdateUserStatusRequest>()
                val user = Database.setManagedUserStatus(call.parameters["userId"]!!, request.isActive)
                call.respond(ApiResponse(data = user.toAdminResponse()))
            }

            delete("/{userId}") {
                call.requireUser(UserRole.ADMIN)
                Database.deleteManagedUser(call.parameters["userId"]!!)
                call.respond(ApiResponse(data = MessageData("User deleted successfully")))
            }
        }

        // ===== 活动类型与场地 =====
        // ===== Activity categories and venues =====

        get("/api/activity-categories") {
            call.requireUser()

            call.respond(
                ApiResponse(
                    data = activityCategories
                )
            )
        }

        get("/api/venues") {
            call.requireUser()

            val isActiveText = call.request.queryParameters["isActive"]

            val isActive = isActiveText?.let {
                it.toBooleanStrictOrNull()
                    ?: throw ApiException(
                        HttpStatusCode.BadRequest,
                        "VALIDATION_ERROR",
                        "isActive must be true or false"
                    )
            }

            call.respond(
                ApiResponse(
                    data = Database.getVenues(isActive)
                )
            )
        }

        // ===== 首页活动、轮播与详情 =====
        // ===== Homepage activities, featured activities and details =====

        get("/api/activities") {
            val user = call.requireUser()

            val pageText = call.request.queryParameters["page"]
            val pageSizeText = call.request.queryParameters["pageSize"]

            val page = pageText?.toIntOrNull() ?: if (pageText == null) {
                1
            } else {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "page must be an integer"
                )
            }

            val pageSize = pageSizeText?.toIntOrNull() ?: if (pageSizeText == null) {
                20
            } else {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "pageSize must be an integer"
                )
            }

            if (page < 1 || pageSize !in 1..100) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "page must be positive and pageSize must be between 1 and 100"
                )
            }

            val search = call.request.queryParameters["search"]
                ?.trim()
                .orEmpty()

            val category = call.request.queryParameters["category"]
                ?.trim()
                .orEmpty()

            if (category.isNotEmpty() && category !in activityCategories) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "Invalid activity category"
                )
            }

            val result = Database.getApprovedActivitiesPage(
                page = page,
                pageSize = pageSize,
                user = user,
                search = search,
                category = category
            )

            call.respond(
                ApiResponse(data = result)
            )
        }

        get("/api/activities/featured") {
            val user = call.requireUser()

            val limitText = call.request.queryParameters["limit"]

            val limit = if (limitText == null) {
                5
            } else {
                limitText.toIntOrNull()
                    ?: throw ApiException(
                        HttpStatusCode.BadRequest,
                        "VALIDATION_ERROR",
                        "limit must be an integer"
                    )
            }

            if (limit !in 1..5) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "limit must be between 1 and 5"
                )
            }

            call.respond(
                ApiResponse(
                    data = Database.getFeaturedActivities(limit, user)
                )
            )
        }

        get("/api/activities/{activityId}") {
            val user = call.requireUser()
            val activity = Database.getActivityById(call.parameters["activityId"]!!)
                ?: throw ApiException(HttpStatusCode.NotFound, "NOT_FOUND", "Activity not found")

            val ownsActivity = user.role == UserRole.ORGANIZER && activity.organizerId == user.id
            if (activity.status != "APPROVED" && !ownsActivity && user.role != UserRole.REVIEWER) {
                throw ApiException(HttpStatusCode.Forbidden, "FORBIDDEN",
                    "You do not have permission to view this activity")
            }

            val count = Database.countActiveRegistrations(activity.id)
            val registrationState = when {
                user.role != UserRole.PARTICIPANT -> "UNAVAILABLE"
                Database.hasActiveRegistration(activity.id, user.id) -> "REGISTERED"
                activity.status != "APPROVED" -> "CLOSED"
                !LocalDateTime.parse(activity.deadline).isAfter(LocalDateTime.now()) -> "CLOSED"
                count >= activity.capacity -> "FULL"
                else -> "AVAILABLE"
            }

            val details = activity.copy(
                registeredCount = if (activity.status == "APPROVED" && user.role != UserRole.REVIEWER) count else null,
                registrationState = registrationState,
                organizer = com.example.models.ActivityOrganizer(activity.organizerId, activity.clubName)
            )
            call.respond(ApiResponse(data = details))
        }

        // ===== 组织者活动管理与报名名单 =====
        // ===== Organizer activity management and attendee lists =====

        get("/api/activities/my") {

            val user = call.requireUser(UserRole.ORGANIZER)

            // Return only activities belonging to the current organizer.
            val status = call.request.queryParameters["status"]
            if (status != null && status !in listOf("PENDING", "APPROVED", "REJECTED", "CANCELLED")) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Invalid activity status")
            }
            val activities = Database.getActivitiesByOrganizerId(user.id, status)

            call.respond(
                ApiResponse(
                    data = activities
                )
            )
        }

        post("/api/activities") {
            val user = call.requireUser(UserRole.ORGANIZER)

            val newActivity = call.receive<UpdateActivityRequest>()
            val venue = validateActivityVenue(
                title = newActivity.title,
                description = newActivity.description,
                category = newActivity.category,
                venueId = newActivity.venueId,
                coordinatorName = newActivity.coordinatorName,
                schedule = newActivity.schedule
            )

            // 1. 检查必填字段是否为空
            if (newActivity.title.isBlank() ||
                newActivity.startTime.isBlank() ||
                newActivity.endTime.isBlank()
            ) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Required fields cannot be blank")
            }

            // 检查起始时间
            val startTime = try {
                LocalDateTime.parse(newActivity.startTime)
            } catch (e: DateTimeParseException) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Start time must use yyyy-MM-ddTHH:mm format")
            }

            val endTime = try {
                LocalDateTime.parse(newActivity.endTime)
            } catch (e: DateTimeParseException) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "End time must use yyyy-MM-ddTHH:mm format")
            }

            if (!startTime.isBefore(endTime)) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "End time must be later than start time")
            }

            // 2. 检查活动人数
            if (newActivity.capacity <= 0) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "Capacity must be greater than zero"
                )
            }

            // 3. 检查日期格式和是否已经过期
            val deadline = try {
                LocalDateTime.parse(newActivity.deadline)
            } catch (e: DateTimeParseException) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Deadline must use yyyy-MM-ddTHH:mm:ss format")
            }

            if (!deadline.isAfter(LocalDateTime.now())) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "Registration deadline must be in the future"
                )
            }

            if (deadline.isAfter(startTime)) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "Registration deadline cannot be later than the activity start time"
                )
            }


            val formatter = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss")

// Normalize times and assign server-controlled fields.
            val activityToSave = Activity(
                id = UUID.randomUUID().toString(),
                title = newActivity.title.trim(),
                location = venue.name,
                venueId = venue.id,
                description = newActivity.description.trim(),
                category = newActivity.category,
                coordinatorName = newActivity.coordinatorName.trim(),
                schedule = newActivity.schedule.trim(),
                startTime = startTime.format(formatter),
                endTime = endTime.format(formatter),
                deadline = deadline.format(formatter),
                capacity = newActivity.capacity,
                status = "PENDING",
                organizerId = user.id,
                clubName = user.clubName ?: "",
                hasPoster = false,
                posterPath = null,
                reviewComment = null,
                reviewerId = null,
                reviewedAt = null,
                registeredCount = null,
                registrationState = null
            )

            if (Database.hasDuplicateActivity(
                    organizerId = user.id,
                    title = activityToSave.title,
                    location = activityToSave.location,
                    startTime = activityToSave.startTime,
                    endTime = activityToSave.endTime
                )
            ) {
                throw ApiException(
                    HttpStatusCode.Conflict,
                    "DUPLICATE_ACTIVITY",
                    "This activity has already been submitted or approved"
                )
            }

            Database.saveActivity(activityToSave)

            call.respond(
                HttpStatusCode.Created,
                ApiResponse(data = activityToSave)
            )
        }

        put("/api/activities/{activityId}") {
            val user = call.requireUser(UserRole.ORGANIZER)
            val activityId = call.parameters["activityId"]!!
            val request = call.receive<UpdateActivityRequest>()
            val venue = validateActivityVenue(
                title = request.title,
                description = request.description,
                category = request.category,
                venueId = request.venueId,
                coordinatorName = request.coordinatorName,
                schedule = request.schedule
            )

            if (request.capacity <= 0) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "Capacity must be greater than zero"
                )
            }

            val startTime: LocalDateTime
            val endTime: LocalDateTime
            val deadline: LocalDateTime

            try {
                startTime = LocalDateTime.parse(request.startTime)
                endTime = LocalDateTime.parse(request.endTime)
                deadline = LocalDateTime.parse(request.deadline)
            } catch (cause: DateTimeParseException) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "Invalid activity date or time format"
                )
            }

            if (!startTime.isBefore(endTime)) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "End time must be later than start time"
                )
            }

            if (!deadline.isAfter(LocalDateTime.now())) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "Deadline cannot be in the past"
                )
            }

            if (deadline.isAfter(startTime)) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "Deadline cannot be later than the activity start date"
                )
            }

            // Normalize equivalent date-time strings before saving.
            val formatter = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss")

            val normalizedRequest = request.copy(
                title = request.title.trim(),
                location = venue.name,
                venueId = venue.id,
                description = request.description.trim(),
                category = request.category,
                coordinatorName = request.coordinatorName.trim(),
                schedule = request.schedule.trim(),
                startTime = startTime.format(formatter),
                endTime = endTime.format(formatter),
                deadline = deadline.format(formatter)
            )

            Database.updateActivity(activityId, user.id, normalizedRequest)

            call.respond(
                ApiResponse(
                    data = MessageData("Activity updated and submitted for review")
                )
            )
        }

        delete("/api/activities/{activityId}") {
            val user = call.requireUser(UserRole.ORGANIZER)
            val activityId = call.parameters["activityId"]!!

            val withdrawn = Database.cancelActivity(
                activityId = activityId,
                organizerId = user.id
            )

            call.respond(
                ApiResponse(
                    data = withdrawn
                )
            )
        }

        get("/api/activities/{activityId}/registrations") {
            val user = call.requireUser(UserRole.ORGANIZER)
            val status = registrationStatus(call.request.queryParameters["status"]) ?: "REGISTERED"
            call.respond(ApiResponse(data = Database.getOrganizerRegistrations(
                call.parameters["activityId"]!!, user.id, status
            )))
        }

        // ===== 参与者报名与取消 =====
        // ===== Participant registration and cancellation =====

        get("/api/registrations/my") {
            val user = call.requireUser(UserRole.PARTICIPANT)
            val status = registrationStatus(call.request.queryParameters["status"])
            call.respond(ApiResponse(data = Database.getMyRegistrations(user.id, status)))
        }

        post("/api/registrations") {
            val user = call.requireUser(UserRole.PARTICIPANT)

            /*
             * 请求体只需要提供 activityId。
             */
            val request = call.receive<RegistrationRequest>()

            if (request.activityId.isBlank()) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Activity id is required")
            }

            // Validate and insert on the same transaction connection.
            val registration = Database.registerForActivity(request.activityId, user)

            /*
             * 使用可序列化的数据类返回响应。
             */
            call.respond(
                io.ktor.http.HttpStatusCode.Created,
                ApiResponse(data = registration)
            )
        }

        delete("/api/registrations/{registrationId}") {
            val user = call.requireUser(UserRole.PARTICIPANT)
            Database.cancelRegistration(call.parameters["registrationId"]!!, user.id)
            call.respond(ApiResponse(data = MessageData("Registration cancelled successfully")))
        }

        // ===== 审核列表、详情、冲突与审批 =====
        // ===== Review lists, details, conflicts and decisions =====

        get("/api/reviews/pending") {
            call.requireUser(UserRole.REVIEWER)

            val hasPoster = call.request.queryParameters["hasPoster"]?.let {
                it.toBooleanStrictOrNull()
                    ?: throw ApiException(
                        HttpStatusCode.BadRequest,
                        "VALIDATION_ERROR",
                        "hasPoster must be true or false"
                    )
            }

            val activities = Database.getPendingActivities()
                .filter { hasPoster == null || it.hasPoster == hasPoster }
                .map { activity ->
                    val conflicts = Database.getVenueConflicts(activity)
                    activity.copy(
                        hasVenueConflict = conflicts.isNotEmpty(),
                        conflicts = conflicts
                    )
                }

            call.respond(ApiResponse(data = activities))
        }

        get("/api/reviews/history") {
            call.requireUser(UserRole.REVIEWER)

            val decision = call.request.queryParameters["decision"]

            if (decision != null &&
                decision !in listOf("APPROVED", "REJECTED")
            ) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "decision must be APPROVED or REJECTED"
                )
            }

            val activities = Database.getReviewHistory(decision)

            call.respond(
                ApiResponse(data = activities)
            )
        }

        get("/api/reviews/{activityId}") {
            call.requireUser(UserRole.REVIEWER)
            val activity = Database.getActivityById(call.parameters["activityId"]!!)
                ?: throw ApiException(HttpStatusCode.NotFound, "NOT_FOUND", "Activity not found")
            val conflicts = Database.getVenueConflicts(activity)
            val details = activity.copy(
                registeredCount = null,
                registrationState = "UNAVAILABLE",
                organizer = com.example.models.ActivityOrganizer(activity.organizerId, activity.clubName),
                hasVenueConflict = conflicts.isNotEmpty(),
                conflicts = conflicts
            )
            call.respond(ApiResponse(data = com.example.models.ReviewDetails(
                activityId = activity.id,
                decision = activity.status,
                reviewerComment = activity.reviewComment,
                reviewerId = activity.reviewerId,
                reviewedAt = activity.reviewedAt,
                hasPoster = activity.hasPoster,
                posterUrl = activity.posterPath,
                hasVenueConflict = conflicts.isNotEmpty(),
                conflicts = conflicts,
                activity = details
            )))
        }

        get("/api/reviews/{activityId}/venue-conflicts") {
            call.requireUser(UserRole.REVIEWER)
            val activity = Database.getActivityById(call.parameters["activityId"]!!)
                ?: throw ApiException(HttpStatusCode.NotFound, "NOT_FOUND", "Activity not found")
            val conflicts = Database.getVenueConflicts(activity)
            call.respond(ApiResponse(data = com.example.models.ReviewVenueConflicts(
                activityId = activity.id,
                hasVenueConflict = conflicts.isNotEmpty(),
                conflicts = conflicts
            )))
        }

        post("/api/reviews/{id}/approve") {
            val user = call.requireUser(UserRole.REVIEWER)

            val activityId = call.parameters["id"]

            if (activityId.isNullOrBlank()) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Activity id is required")
            }

            val activity = Database.getActivityById(activityId)
                ?: throw ApiException(HttpStatusCode.NotFound, "NOT_FOUND", "Activity not found")

            if (activity.status != "PENDING") {
                throw ApiException(HttpStatusCode.Conflict, "INVALID_ACTIVITY_STATUS",
                    "Only pending activities can be reviewed")
            }

            val reviewRequest = call.receive<ApproveReviewRequest>()
            val comment = reviewRequest.comment?.trim()?.takeIf { it.isNotEmpty() }

            val updated = Database.approveActivity(
                activityId = activityId,
                reviewerId = user.id,
                reviewComment = comment
            )
            if (!updated) {
                throw ApiException(HttpStatusCode.Conflict, "INVALID_ACTIVITY_STATUS",
                    "Only pending activities can be reviewed")
            }

            call.respond(
                ReviewResponse(
                    success = true,
                    data = ReviewResult(
                        activityId = activityId,
                        status = "APPROVED",
                        message = "Activity approved successfully"
                    )
                )
            )
        }

        post("/api/reviews/{id}/reject") {
            val user = call.requireUser(UserRole.REVIEWER)

            val activityId = call.parameters["id"]

            if (activityId.isNullOrBlank()) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Activity id is required")
            }

            val request = call.receive<com.example.models.RejectReviewRequest>()
            val comment = request.comment.trim()

            if (comment.isNullOrBlank()) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Rejection comment is required")
            }

            val activity = Database.getActivityById(activityId)
                ?: throw ApiException(HttpStatusCode.NotFound, "NOT_FOUND", "Activity not found")

            if (activity.status != "PENDING") {
                throw ApiException(HttpStatusCode.Conflict, "INVALID_ACTIVITY_STATUS",
                    "Only pending activities can be reviewed")
            }

            val updated = Database.rejectActivity(
                activityId = activityId,
                reviewerId = user.id,
                reviewComment = comment
            )
            if (!updated) {
                throw ApiException(HttpStatusCode.Conflict, "INVALID_ACTIVITY_STATUS",
                    "Only pending activities can be reviewed")
            }

            call.respond(
                ReviewResponse(
                    success = true,
                    data = ReviewResult(
                        activityId = activityId,
                        status = "REJECTED",
                        message = "Activity rejected successfully"
                    )
                )
            )
        }

        // ===== 社团资料与招新 =====
        // ===== Club profiles and recruitment =====

        get("/api/clubs") {
            val user = call.requireUser()
            val (page, pageSize) = call.clubPagination()
            val search = call.request.queryParameters["search"]?.trim().orEmpty()
            val clubs = Database.getClubs(user).filter {
                search.isEmpty() || it.clubName.contains(search, ignoreCase = true) ||
                    it.category.contains(search, ignoreCase = true) ||
                    it.description.contains(search, ignoreCase = true)
            }
            val offset = (page.toLong() - 1) * pageSize
            val items = if (offset >= clubs.size) emptyList() else clubs.drop(offset.toInt()).take(pageSize)
            call.respond(
                ApiResponse(
                    data = items.map { it.frontendProfile() }
                )
            )
        }

        get("/api/clubs/my") {
            val user = call.requireUser(UserRole.ORGANIZER)

            val club = Database.getClubs(
                viewer = user,
                organizerId = user.id
            ).singleOrNull()
                ?: throw ApiException(
                    HttpStatusCode.NotFound,
                    "NOT_FOUND",
                    "Club profile not found"
                )

            call.respond(
                ApiResponse(data = club.frontendProfile())
            )
        }// 查询组织者的社团成员和入社申请
// Query the organizer's club members and applications
        get("/api/clubs/my/members") {
            val user = call.requireUser(UserRole.ORGANIZER)

            // Reject unknown status values instead of ignoring them.
            val status = call.request.queryParameters["status"]?.let { value ->
                MembershipStatus.entries.firstOrNull { it.name == value }
                    ?: throw ApiException(
                        HttpStatusCode.BadRequest,
                        "VALIDATION_ERROR",
                        "Invalid membership status"
                    )
            }

            val members = Database.getClubMembers(
                organizerId = user.id,
                status = status
            )

            call.respond(
                ApiResponse(data = members)
            )
        }



        // 组织者处理申请和管理成员；审批无需请求体
        // Organizer membership management; decisions require no request body
        post("/api/clubs/my/members/{membershipId}/approve") {
            val user = call.requireUser(UserRole.ORGANIZER)
            val id = call.parameters["membershipId"]!!
            call.respond(ApiResponse(data = Database.approveClubMember(id, user.id)))
        }

        post("/api/clubs/my/members/{membershipId}/reject") {
            val user = call.requireUser(UserRole.ORGANIZER)
            val id = call.parameters["membershipId"]!!
            call.respond(ApiResponse(data = Database.rejectClubMember(id, user.id)))
        }

        patch("/api/clubs/my/members/{membershipId}/position") {
            val user = call.requireUser(UserRole.ORGANIZER)
            val id = call.parameters["membershipId"]!!
            val request = call.receive<UpdateMemberPositionRequest>()
            val position = ClubPosition.entries.firstOrNull { it.name == request.position }
                ?: throw ApiException(HttpStatusCode.BadRequest,
                    "INVALID_CLUB_POSITION", "Invalid club position")
            call.respond(ApiResponse(data = Database.updateClubMemberPosition(id, user.id, position)))
        }

        delete("/api/clubs/my/members/{membershipId}") {
            val user = call.requireUser(UserRole.ORGANIZER)
            val id = call.parameters["membershipId"]!!
            call.respond(ApiResponse(data = Database.removeClubMember(id, user.id)))
        }

        put("/api/clubs/my/recruitment") {
            val user = call.requireUser(UserRole.ORGANIZER)
            if (call.request.contentType().withoutParameters() != ContentType.MultiPart.FormData) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
                    "Recruitment information must use multipart/form-data")
            }

            val currentClub = Database.getClubs(user, user.id).singleOrNull()
                ?: throw ApiException(HttpStatusCode.NotFound, "NOT_FOUND", "Club profile not found")
            val fields = mutableMapOf<String, String>()
            val allowedFields = setOf("clubName", "category", "description", "advisorName",
                "capacity", "hasPoster", "removeExistingPoster")
            val temporaryFile = withContext(Dispatchers.IO) {
                File.createTempFile("club-", ".tmp")
            }
            var receivedPoster = false
            var submittedExtension: String? = null
            var savedFile: File? = null
            var databaseUpdated = false

            try {
                val multipart = call.receiveMultipart(
                    formFieldLimit = MAX_CLUB_POSTER_BYTES.toLong() + 8192
                )
                multipart.forEachPart { part ->
                    try {
                        when (part) {
                            is PartData.FormItem -> {
                                val name = part.name
                                if (name == null || name !in allowedFields || fields.containsKey(name)) {
                                    throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
                                        "Unknown or duplicate form field")
                                }
                                fields[name] = part.value
                            }
                            is PartData.FileItem -> {
                                if (part.name != "poster" || receivedPoster) {
                                    throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
                                        "Upload one file using the poster field")
                                }
                                receivedPoster = true
                                submittedExtension = when (part.contentType?.withoutParameters()?.toString()) {
                                    "image/jpeg" -> "jpg"
                                    "image/png" -> "png"
                                    "image/webp" -> "webp"
                                    else -> throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
                                        "Poster must be JPEG, PNG or WebP")
                                }
                                withContext(Dispatchers.IO) {
                                    val channel = part.provider()
                                    val buffer = ByteArray(8192)
                                    var total = 0L
                                    temporaryFile.outputStream().use { output ->
                                        while (true) {
                                            val read = channel.readAvailable(buffer, 0, buffer.size)
                                            if (read == -1) break
                                            if (read == 0) continue
                                            total += read
                                            if (total > MAX_CLUB_POSTER_BYTES) {
                                                throw ApiException(HttpStatusCode.PayloadTooLarge,
                                                    "POSTER_TOO_LARGE", "Poster must not exceed 5 MB")
                                            }
                                            output.write(buffer, 0, read)
                                        }
                                    }
                                }
                            }
                            else -> throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
                                "Unsupported multipart part")
                        }
                    } finally {
                        part.release()
                    }
                }

                val clubName = requiredClubText(fields, "clubName")
                val category = requiredClubText(fields, "category")
                val description = requiredClubText(fields, "description")
                val advisorName = requiredClubText(fields, "advisorName")
                val capacity = requiredClubText(fields, "capacity").toIntOrNull()
                    ?: throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "capacity must be an integer")
                if (capacity <= 0) {
                    throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Capacity must be greater than zero")
                }
                val hasPoster = requiredClubText(fields, "hasPoster").toBooleanStrictOrNull()
                    ?: throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "hasPoster must be true or false")
                val removeExistingPoster = fields["removeExistingPoster"]?.let {
                    it.trim().toBooleanStrictOrNull()
                        ?: throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
                            "removeExistingPoster must be true or false")
                } ?: false
                if (!hasPoster && receivedPoster) {
                    throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
                        "hasPoster must be true when uploading a poster")
                }
                if (hasPoster && !receivedPoster && (removeExistingPoster || currentClub.posterUrl == null)) {
                    throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "A new poster file is required")
                }

                var posterUrl = if (hasPoster) currentClub.posterUrl else null
                if (receivedPoster) {
                    val extension = withContext(Dispatchers.IO) { detectPosterExtension(temporaryFile) }
                    if (extension == null || extension != submittedExtension) {
                        throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
                            "Poster content does not match its image type")
                    }
                    val filename = "${UUID.randomUUID()}.$extension"
                    val target = File(clubPosterDirectory, filename)
                    withContext(Dispatchers.IO) {
                        java.nio.file.Files.move(temporaryFile.toPath(), target.toPath())
                    }
                    savedFile = target
                    val baseUrl = System.getProperty("club.public.baseUrl", "http://localhost:8080").trimEnd('/')
                    posterUrl = "$baseUrl/uploads/clubs/$filename"
                }

                Database.updateClubRecruitment(
                    organizerId = user.id,
                    clubName = clubName,
                    category = category,
                    description = description,
                    advisorName = advisorName,
                    capacity = capacity,
                    posterUrl = posterUrl,
                    isRecruiting = true,
                    expectedPosterUrl = currentClub.posterUrl
                )
                databaseUpdated = true
                if (currentClub.posterUrl != posterUrl) {
                    withContext(Dispatchers.IO) { call.removeClubPoster(currentClub.posterUrl) }
                }
                val updatedClub = Database.getClubs(user, user.id).singleOrNull()
                    ?: throw ApiException(HttpStatusCode.NotFound, "NOT_FOUND", "Club profile not found")
                call.respond(ApiResponse(data = updatedClub.frontendProfile()))
            } finally {
                withContext(NonCancellable + Dispatchers.IO) {
                    temporaryFile.delete()
                    if (!databaseUpdated) savedFile?.delete()
                }
            }
        }

        // ===== 学生入社申请、查询与退出 =====
        // ===== Participant membership applications, queries and withdrawal =====

        post("/api/memberships") {
            val user = call.requireUser(UserRole.PARTICIPANT)
            val request = call.receive<MembershipRequest>()
            if (request.clubId.isBlank()) {
                throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Club ID is required")
            }
            val position = ClubPosition.entries.firstOrNull { it.name == request.position }
                ?: throw ApiException(HttpStatusCode.BadRequest, "INVALID_CLUB_POSITION", "Invalid club position")
            val membership = Database.applyToClub(request.clubId.trim(), position, user)
            call.respond(HttpStatusCode.Created, ApiResponse(data = membership))
        }

        get("/api/memberships/my") {
            val user = call.requireUser(UserRole.PARTICIPANT)
            val status = call.request.queryParameters["status"]?.let { value ->
                MembershipStatus.entries.firstOrNull { it.name == value }
                    ?: throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Invalid membership status")
            }
            val (page, pageSize) = call.clubPagination()
            call.respond(ApiResponse(data = Database.getMyClubMemberships(user.id, status, page, pageSize)))
        }

        delete("/api/memberships/{membershipId}") {
            val user = call.requireUser(UserRole.PARTICIPANT)
            val membership = Database.leaveClub(call.parameters["membershipId"]!!, user.id)
            call.respond(ApiResponse(data = membership))
        }
    }
}

// 社团列表分页参数校验
// Validate club and membership list pagination
private fun com.example.models.Club.frontendProfile() = copy(
    posterUrl = posterUrl?.let { URI(it).path }
)

private fun ApplicationCall.clubPagination(): Pair<Int, Int> {
    fun integer(name: String, default: Int): Int {
        val value = request.queryParameters[name] ?: return default
        return value.toIntOrNull()
            ?: throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "$name must be an integer")
    }
    val page = integer("page", 1)
    val pageSize = integer("pageSize", 20)
    if (page < 1 || pageSize !in 1..100) {
        throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
            "page must be positive and pageSize must be between 1 and 100")
    }
    return page to pageSize
}

// 管理员请求校验
// Administrator request validation
private fun parseManagedRole(value: String): UserRole =
    UserRole.entries.firstOrNull { it.name == value }
        ?: throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Invalid user role")

private fun validateManagedUser(
    username: String,
    password: String?,
    displayName: String,
    roleText: String,
    clubName: String?,
    studentId: String?
): UserRole {
    if (username.isBlank() || displayName.isBlank() || password?.isBlank() == true) {
        throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
            "Username, display name and supplied password cannot be blank")
    }
    val role = parseManagedRole(roleText)
    if (role == UserRole.ORGANIZER && clubName.isNullOrBlank()) {
        throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
            "Organizer requires a club name")
    }
    if (role == UserRole.PARTICIPANT && studentId.isNullOrBlank()) {
        throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR",
            "Participant requires a student ID")
    }
    return role
}
// 报名状态参数校验
// Registration status parameter validation
private fun registrationStatus(value: String?): String? {
    if (value != null && value !in listOf("REGISTERED", "CANCELLED")) {
        throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "Invalid registration status")
    }
    return value
}

// 活动业务字段与场地校验
// Activity business field and venue validation
private fun validateActivityVenue(
    title: String,
    description: String,
    category: String,
    venueId: String?,
    coordinatorName: String,
    schedule: String
): com.example.models.Venue {
    if (title.isBlank() ||
        description.isBlank() ||
        coordinatorName.isBlank() ||
        schedule.isBlank()
    ) {
        throw ApiException(
            HttpStatusCode.BadRequest,
            "VALIDATION_ERROR",
            "Title, description, coordinator name and schedule are required"
        )
    }

    if (category !in activityCategories) {
        throw ApiException(
            HttpStatusCode.BadRequest,
            "VALIDATION_ERROR",
            "Invalid activity category"
        )
    }

    if (venueId.isNullOrBlank()) {
        throw ApiException(
            HttpStatusCode.BadRequest,
            "VALIDATION_ERROR",
            "Venue ID is required"
        )
    }

    val venue = Database.getVenueById(venueId.trim())
        ?: throw ApiException(
            HttpStatusCode.BadRequest,
            "VALIDATION_ERROR",
            "Selected venue does not exist"
        )

    if (!venue.isActive) {
        throw ApiException(
            HttpStatusCode.BadRequest,
            "VALIDATION_ERROR",
            "Selected venue is inactive"
        )
    }

    return venue
}

// 读取并校验招新表单必填文字
// Read and validate required recruitment form text
private fun requiredClubText(fields: Map<String, String>, name: String): String {
    return fields[name]?.trim()?.takeIf { it.isNotEmpty() }
        ?: throw ApiException(HttpStatusCode.BadRequest, "VALIDATION_ERROR", "$name is required")
}

// 仅清理本功能创建的社团海报文件
// Delete only club poster files created by this feature
private fun ApplicationCall.removeClubPoster(url: String?) {
    if (url == null) return
    runCatching {
        val path = URI(url).path ?: return@runCatching
        val prefix = "/uploads/clubs/"
        if (!path.startsWith(prefix)) return@runCatching
        val filename = path.removePrefix(prefix)
        if (Regex("[0-9a-f-]{36}\\.(jpg|png|webp)").matches(filename)) {
            val file = File(clubPosterDirectory, filename)
            if (file.exists() && !file.delete()) {
                application.log.warn("Could not delete club poster: {}", filename)
            }
        }
    }.onFailure {
        application.log.warn("Could not clean up club poster", it)
    }
}
