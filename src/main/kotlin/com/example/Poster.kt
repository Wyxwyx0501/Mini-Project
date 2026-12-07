package com.example

import com.example.models.ApiResponse
import com.example.models.UserRole
import io.ktor.http.*
import io.ktor.http.content.*
import io.ktor.server.application.*
import io.ktor.server.http.content.*
import io.ktor.server.request.*
import io.ktor.server.response.*
import io.ktor.server.routing.*
import io.ktor.utils.io.readAvailable
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import java.io.File
import java.net.URI
import java.util.UUID

private const val MAX_POSTER_BYTES = 5 * 1024 * 1024

private val posterDirectory = File("uploads/posters")

@Serializable
data class PosterResponse(
    val activityId: String,
    val hasPoster: Boolean,
    val posterUrl: String?,
    val status: String = "PENDING"
)

private fun ApplicationCall.checkPosterOwner(activityId: String): String {
    val user = requireUser(UserRole.ORGANIZER)
    val activity = Database.getActivityById(activityId)
        ?: throw ApiException(
            HttpStatusCode.NotFound,
            "NOT_FOUND",
            "Activity not found"
        )

    if (activity.organizerId != user.id) {
        throw ApiException(
            HttpStatusCode.Forbidden,
            "FORBIDDEN",
            "You can only manage posters for your own activities"
        )
    }

    if (activity.status !in listOf("PENDING", "APPROVED", "REJECTED")) {
        throw ApiException(
            HttpStatusCode.Conflict,
            "INVALID_ACTIVITY_STATUS",
            "Poster cannot be changed in the current activity status"
        )
    }

    return user.id
}

// Check the file signature as well as the submitted content type.
internal fun detectPosterExtension(file: File): String? {
    val header = ByteArray(12)
    val length = file.inputStream().use { it.read(header) }

    fun byteAt(index: Int) = header[index].toInt() and 255

    if (length >= 3 &&
        byteAt(0) == 255 &&
        byteAt(1) == 216 &&
        byteAt(2) == 255
    ) {
        return "jpg"
    }

    val pngSignature = listOf(137, 80, 78, 71, 13, 10, 26, 10)

    if (length >= 8 &&
        pngSignature.indices.all { byteAt(it) == pngSignature[it] }
    ) {
        return "png"
    }

    if (length >= 12 &&
        String(header, 0, 4, Charsets.US_ASCII) == "RIFF" &&
        String(header, 8, 4, Charsets.US_ASCII) == "WEBP"
    ) {
        return "webp"
    }

    return null
}

// Only remove files created by this poster implementation.
private fun ApplicationCall.removeOldPoster(url: String?) {
    if (url == null) return

    runCatching {
        val path = URI(url).path
        if (!path.startsWith("/uploads/posters/")) return@runCatching

        val filename = path.removePrefix("/uploads/posters/")
        val allowed = Regex("[0-9a-f-]{36}\\.(jpg|png|webp)")

        if (allowed.matches(filename)) {
            val file = File(posterDirectory, filename)
            if (file.exists() && !file.delete()) {
                application.log.warn("Could not delete old poster: {}", filename)
            }
        }
    }.onFailure {
        application.log.warn("Could not clean up old poster", it)
    }
}

fun Route.posterRoutes() {
    if (!posterDirectory.isDirectory &&
        !posterDirectory.mkdirs()
    ) {
        error("Cannot create poster directory")
    }

    staticFiles("/uploads/posters", posterDirectory)

    post("/api/activities/{activityId}/poster") {
        val activityId = call.parameters["activityId"]!!
        val organizerId = call.checkPosterOwner(activityId)

        val temporaryFile = withContext(Dispatchers.IO) {
            File.createTempFile("poster-", ".tmp", posterDirectory)
        }

        var savedFile: File? = null
        var databaseUpdated = false

        try {
            var foundPoster = false
            var submittedExtension: String? = null

            val multipart = call.receiveMultipart(
                formFieldLimit = MAX_POSTER_BYTES.toLong() + 1
            )

            multipart.forEachPart { part ->
                try {
                    if (part is PartData.FileItem) {
                        if (part.name != "poster" || foundPoster) {
                            throw ApiException(
                                HttpStatusCode.BadRequest,
                                "VALIDATION_ERROR",
                                "Upload exactly one file using the poster field"
                            )
                        }

                        foundPoster = true

                        submittedExtension = when (
                            part.contentType?.withoutParameters()?.toString()
                        ) {
                            "image/jpeg" -> "jpg"
                            "image/png" -> "png"
                            "image/webp" -> "webp"
                            else -> throw ApiException(
                                HttpStatusCode.BadRequest,
                                "VALIDATION_ERROR",
                                "Poster must be JPEG, PNG or WebP"
                            )
                        }

                        // Stream to disk and enforce the file size limit.
                        withContext(Dispatchers.IO) {
                            val channel = part.provider()
                            val buffer = ByteArray(8192)
                            var total = 0L

                            temporaryFile.outputStream().use { output ->
                                while (true) {
                                    val read = channel.readAvailable(
                                        buffer, 0, buffer.size
                                    )

                                    if (read == -1) break
                                    if (read == 0) continue

                                    total += read

                                    if (total > MAX_POSTER_BYTES) {
                                        throw ApiException(
                                            HttpStatusCode.PayloadTooLarge,
                                            "POSTER_TOO_LARGE",
                                            "Poster must not exceed 5 MB"
                                        )
                                    }

                                    output.write(buffer, 0, read)
                                }
                            }
                        }
                    }
                } finally {
                    part.dispose()
                }
            }

            if (!foundPoster || temporaryFile.length() == 0L) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "A non-empty poster file is required"
                )
            }

            val extension = withContext(Dispatchers.IO) {
                detectPosterExtension(temporaryFile)
            }

            if (extension == null || extension != submittedExtension) {
                throw ApiException(
                    HttpStatusCode.BadRequest,
                    "VALIDATION_ERROR",
                    "Poster content does not match its image type"
                )
            }

            val filename = "${UUID.randomUUID()}.$extension"
            val target = File(posterDirectory, filename)

            withContext(Dispatchers.IO) {
                java.nio.file.Files.move(
                    temporaryFile.toPath(),
                    target.toPath()
                )
            }

            savedFile = target

            val publicBaseUrl = System.getProperty(
                "club.public.baseUrl",
                "http://localhost:8080"
            ).trimEnd('/')

            val posterUrl = "$publicBaseUrl/uploads/posters/$filename"

            // Recheck ownership and activity status in the database transaction.
            val oldPosterUrl = Database.replaceActivityPoster(
                activityId,
                organizerId,
                posterUrl
            )

            databaseUpdated = true
            call.removeOldPoster(oldPosterUrl)

            call.respond(
                ApiResponse(
                    data = PosterResponse(
                        activityId = activityId,
                        hasPoster = true,
                        posterUrl = posterUrl
                    )
                )
            )
        } finally {
            withContext(Dispatchers.IO) {
                temporaryFile.delete()

                // Remove the uploaded file if it was never attached successfully.
                if (!databaseUpdated) {
                    savedFile?.delete()
                }
            }
        }
    }

    delete("/api/activities/{activityId}/poster") {
        val activityId = call.parameters["activityId"]!!
        val organizerId = call.checkPosterOwner(activityId)

        val oldPosterUrl = Database.replaceActivityPoster(
            activityId,
            organizerId,
            null
        )

        call.removeOldPoster(oldPosterUrl)

        call.respond(
            ApiResponse(
                data = PosterResponse(
                    activityId = activityId,
                    hasPoster = false,
                    posterUrl = null
                )
            )
        )
    }
}
