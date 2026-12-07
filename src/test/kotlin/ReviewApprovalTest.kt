package com.example

import com.example.models.Activity
import com.example.models.User
import com.example.models.UserRole
import io.ktor.client.request.*
import io.ktor.http.*
import io.ktor.server.testing.testApplication
import java.nio.file.Files
import java.time.LocalDateTime
import kotlin.test.*

class ReviewApprovalTest {
    @Test
    fun `approval accepts optional comments and rejects malformed bodies`() {
        val file = Files.createTempFile("review-approval-", ".db")
        System.setProperty("club.database.url", "jdbc:sqlite:${file.toAbsolutePath()}")
        try {
            testApplication {
                application { rootModule() }
                startApplication()
                Database.saveUser(User("reviewer", "reviewer", "pw", UserRole.REVIEWER))
                Database.saveUser(User("student", "student", "pw", UserRole.PARTICIPANT))
                val start = LocalDateTime.of(2099, 1, 1, 14, 0)
                fun addActivity(id: String, day: Long) {
                    Database.saveActivity(Activity(
                        id = id, title = id, location = "North Campus Hall",
                        startTime = start.plusDays(day).toString(),
                        endTime = start.plusDays(day).plusHours(2).toString(),
                        capacity = 30, deadline = start.minusDays(1).toString(),
                        organizerId = "owner", clubName = "club", venueId = "venue001"
                    ))
                }
                suspend fun approve(id: String, body: String? = null): HttpStatusCode =
                    client.post("/api/reviews/$id/approve") {
                        bearerAuth("reviewer")
                        if (body != null) {
                            contentType(ContentType.Application.Json)
                            setBody(body)
                        }
                    }.status

                addActivity("comment", 0)
                assertEquals(HttpStatusCode.OK, approve("comment", """{"comment":"  Approved with comment  "}"""))
                assertEquals("Approved with comment", Database.getActivityById("comment")!!.reviewComment)
                assertEquals("reviewer", Database.getActivityById("comment")!!.reviewerId)
                assertEquals(HttpStatusCode.Conflict, approve("comment"))
                addActivity("empty-body", 1)
                assertEquals(HttpStatusCode.BadRequest, approve("empty-body"))
                assertEquals("PENDING", Database.getActivityById("empty-body")!!.status)
                assertNull(Database.getActivityById("empty-body")!!.reviewComment)
                addActivity("empty-object", 2)
                assertEquals(HttpStatusCode.OK, approve("empty-object", "{}"))
                addActivity("blank-comment", 3)
                assertEquals(HttpStatusCode.OK, approve("blank-comment", """{"comment":"   "}"""))
                assertNull(Database.getActivityById("blank-comment")!!.reviewComment)
                addActivity("invalid", 4)
                assertEquals(HttpStatusCode.BadRequest, approve("invalid", "{"))
                assertEquals(HttpStatusCode.BadRequest, approve("invalid", """{"comment":{}}"""))
                assertEquals("PENDING", Database.getActivityById("invalid")!!.status)
                addActivity("conflicting", 0)
                assertEquals(HttpStatusCode.Conflict, approve("conflicting", """{"comment":"Conflict"}"""))
                assertEquals("PENDING", Database.getActivityById("conflicting")!!.status)
                assertNull(Database.getActivityById("conflicting")!!.reviewComment)
                assertEquals(HttpStatusCode.Forbidden, client.post("/api/reviews/invalid/approve") {
                    bearerAuth("student")
                }.status)
            }
        } finally {
            System.clearProperty("club.database.url")
            Files.deleteIfExists(file)
        }
    }
}