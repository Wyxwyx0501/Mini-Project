package com.example

import com.example.models.*
import io.ktor.client.request.*
import io.ktor.client.statement.bodyAsText
import io.ktor.http.*
import io.ktor.server.testing.testApplication
import kotlinx.serialization.json.*
import java.nio.file.Files
import java.time.LocalDate
import kotlin.test.*

class ActivityDetailsTest {
    @Test
    fun `details enforce visibility and calculate registration state`() {
        val file = Files.createTempFile("activity-details-", ".db")
        System.setProperty("club.database.url", "jdbc:sqlite:${file.toAbsolutePath()}")
        try {
            testApplication {
                application { rootModule() }
                startApplication()
                val student = User("student", "student", "pw", UserRole.PARTICIPANT)
                Database.saveUser(student)
                Database.saveUser(User("other-student", "other-student", "pw", UserRole.PARTICIPANT))
                Database.saveUser(User("owner", "owner", "pw", UserRole.ORGANIZER, clubName = "club"))
                Database.saveUser(User("other-owner", "other-owner", "pw", UserRole.ORGANIZER, clubName = "other"))
                Database.saveUser(User("reviewer", "reviewer", "pw", UserRole.REVIEWER))
                val activity = Activity("event", "Event", "Hall", "2099-01-01T14:00:00",
                    "2099-01-01T16:00:00", 1, LocalDate.now().plusDays(2).atTime(23, 59, 59).toString(),
                    "PENDING", "owner", "club", reviewComment = "Review comment",
                    description = "Description", category = "Skills", venueId = "venue001",
                    coordinatorName = "Alex", schedule = "Practice")
                Database.saveActivity(activity)
                suspend fun fetch(userId: String, id: String = "event") =
                    client.get("/api/activities/$id") { bearerAuth(userId) }
                suspend fun details(userId: String): JsonObject {
                    val response = fetch(userId)
                    assertEquals(HttpStatusCode.OK, response.status)
                    return Json.parseToJsonElement(response.bodyAsText()).jsonObject["data"]!!.jsonObject
                }
                assertEquals(HttpStatusCode.Unauthorized, client.get("/api/activities/event").status)
                assertEquals(HttpStatusCode.NotFound, fetch("student", "missing").status)
                assertEquals(HttpStatusCode.Forbidden, fetch("student").status)
                assertEquals(HttpStatusCode.Forbidden, fetch("other-owner").status)
                assertEquals(HttpStatusCode.Forbidden, fetch("admin-001").status)
                val ownerDetails = details("owner")
                assertEquals("Review comment", ownerDetails["reviewerComment"]!!.jsonPrimitive.content)
                assertEquals("club", ownerDetails["organizer"]!!.jsonObject["clubName"]!!.jsonPrimitive.content)
                assertEquals("UNAVAILABLE", ownerDetails["registrationState"]!!.jsonPrimitive.content)
                assertTrue(ownerDetails["registeredCount"] == null || ownerDetails["registeredCount"] == JsonNull)
                details("reviewer")
                Database.updateActivityStatus("event", "APPROVED")
                assertEquals("AVAILABLE", details("student")["registrationState"]!!.jsonPrimitive.content)
                assertEquals(0, details("student")["registeredCount"]!!.jsonPrimitive.int)
                details("admin-001")
                Database.registerForActivity("event", student)
                assertEquals("REGISTERED", details("student")["registrationState"]!!.jsonPrimitive.content)
                assertEquals("FULL", details("other-student")["registrationState"]!!.jsonPrimitive.content)
                val reviewerDetails = details("reviewer")
                assertTrue(reviewerDetails["registeredCount"] == null || reviewerDetails["registeredCount"] == JsonNull)
                Database.saveActivity(activity.copy(id = "closed", status = "APPROVED",
                    deadline = LocalDate.now().minusDays(1).atTime(23, 59, 59).toString()))
                val closed = Json.parseToJsonElement(fetch("student", "closed").bodyAsText()).jsonObject["data"]!!.jsonObject
                assertEquals("CLOSED", closed["registrationState"]!!.jsonPrimitive.content)
            }
        } finally {
            System.clearProperty("club.database.url")
            Files.deleteIfExists(file)
        }
    }
}