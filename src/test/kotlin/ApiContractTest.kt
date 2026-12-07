package com.example

import com.example.models.*
import io.ktor.client.request.*
import io.ktor.client.statement.bodyAsText
import io.ktor.http.*
import io.ktor.server.testing.testApplication
import kotlinx.serialization.json.*
import java.nio.file.Files
import java.time.LocalDateTime
import kotlin.test.*

class ApiContractTest {
    @Test
    fun `registration counts organizer filters and review queries follow the contract`() {
        val file = Files.createTempFile("api-contract-", ".db")
        System.setProperty("club.database.url", "jdbc:sqlite:${file.toAbsolutePath()}")
        try {
            testApplication {
                application { rootModule() }
                startApplication()
                Database.saveUser(User("owner", "owner", "pw", UserRole.ORGANIZER, clubName = "club"))
                Database.saveUser(User("student", "student", "pw", UserRole.PARTICIPANT))
                Database.saveUser(User("reviewer", "reviewer", "pw", UserRole.REVIEWER))
                val start = LocalDateTime.of(2099, 1, 10, 14, 0)
                val activity = Activity("approved", "Approved", "North Campus Hall", start.toString(),
                    start.plusHours(2).toString(), 2, start.minusDays(2).toString(),
                    "APPROVED", "owner", "club", venueId = "venue001")
                Database.saveActivity(activity)
                Database.saveActivity(activity.copy(id = "pending", title = "Pending", status = "PENDING"))
                fun payload(text: String) = Json.parseToJsonElement(text).jsonObject

                val registration = client.post("/api/registrations") {
                    bearerAuth("student")
                    contentType(ContentType.Application.Json)
                    setBody("""{"activityId":"approved"}""")
                }
                assertEquals(HttpStatusCode.Created, registration.status)
                val data = payload(registration.bodyAsText())["data"]!!.jsonObject
                assertTrue(data["id"]!!.jsonPrimitive.content.isNotBlank())
                assertEquals("approved", data["activityId"]!!.jsonPrimitive.content)
                assertEquals("REGISTERED", data["status"]!!.jsonPrimitive.content)
                LocalDateTime.parse(data["registeredAt"]!!.jsonPrimitive.content)
                assertEquals(1, data["registeredCount"]!!.jsonPrimitive.int)
                assertEquals(2, data["capacity"]!!.jsonPrimitive.int)

                val duplicate = client.post("/api/registrations") {
                    bearerAuth("student")
                    contentType(ContentType.Application.Json)
                    setBody("""{"activityId":"approved"}""")
                }
                assertEquals(HttpStatusCode.Conflict, duplicate.status)
                assertEquals("ALREADY_REGISTERED", payload(duplicate.bodyAsText())["error"]!!.jsonObject["code"]!!.jsonPrimitive.content)
                val blank = client.post("/api/registrations") {
                    bearerAuth("student")
                    contentType(ContentType.Application.Json)
                    setBody("""{"activityId":""}""")
                }
                assertEquals(HttpStatusCode.BadRequest, blank.status)
                val blankBody = payload(blank.bodyAsText())
                assertEquals(false, blankBody["success"]!!.jsonPrimitive.boolean)
                assertEquals("VALIDATION_ERROR", blankBody["error"]!!.jsonObject["code"]!!.jsonPrimitive.content)

                val approved = client.get("/api/activities/my?status=APPROVED") { bearerAuth("owner") }
                assertEquals(HttpStatusCode.OK, approved.status)
                val approvedItems = payload(approved.bodyAsText())["data"]!!.jsonArray
                assertEquals(1, approvedItems.size)
                assertEquals(1, approvedItems.single().jsonObject["registeredCount"]!!.jsonPrimitive.int)
                val pending = client.get("/api/activities/my?status=PENDING") { bearerAuth("owner") }
                val pendingItems = payload(pending.bodyAsText())["data"]!!.jsonArray
                assertEquals(1, pendingItems.size)
                assertTrue(pendingItems.single().jsonObject["registeredCount"] in listOf(null, JsonNull))
                assertEquals(HttpStatusCode.BadRequest, client.get("/api/activities/my?status=BAD") { bearerAuth("owner") }.status)

                val review = client.get("/api/reviews/pending") { bearerAuth("reviewer") }
                assertEquals(HttpStatusCode.OK, review.status)
                val detail = client.get("/api/reviews/pending/venue-conflicts") { bearerAuth("reviewer") }
                assertEquals(HttpStatusCode.OK, detail.status)
                val conflicts = payload(detail.bodyAsText())["data"]!!.jsonObject
                assertEquals(true, conflicts["hasVenueConflict"]!!.jsonPrimitive.boolean)
                assertEquals("approved", conflicts["conflicts"]!!.jsonArray.single().jsonObject["activityId"]!!.jsonPrimitive.content)
                assertEquals("venue001", conflicts["conflicts"]!!.jsonArray.single().jsonObject["venueId"]!!.jsonPrimitive.content)
                val reviewDetail = client.get("/api/reviews/pending") { bearerAuth("reviewer") }
                assertTrue(payload(reviewDetail.bodyAsText())["data"] is JsonArray)
                // Use an ID that does not collide with the literal pending route.
                Database.saveActivity(activity.copy(id = "review-target", status = "PENDING"))
                val target = client.get("/api/reviews/review-target") { bearerAuth("reviewer") }
                assertEquals(HttpStatusCode.OK, target.status)
                val targetData = payload(target.bodyAsText())["data"]!!.jsonObject
                assertEquals("review-target", targetData["activityId"]!!.jsonPrimitive.content)
                assertEquals("PENDING", targetData["decision"]!!.jsonPrimitive.content)
                assertEquals(true, targetData["hasVenueConflict"]!!.jsonPrimitive.boolean)
                assertTrue(targetData["activity"]!!.jsonObject["registeredCount"] in listOf(null, JsonNull))
                assertEquals(HttpStatusCode.Forbidden, client.get("/api/reviews/review-target") { bearerAuth("student") }.status)
                assertEquals(HttpStatusCode.NotFound, client.get("/api/reviews/missing/venue-conflicts") { bearerAuth("reviewer") }.status)

                val createBody = """{"title":"New activity","description":"Description","category":"Skills","venueId":"venue002","coordinatorName":"Alex","schedule":"Practice","startTime":"2099-02-01T14:00:00","endTime":"2099-02-01T16:00:00","registrationDeadline":"2099-01-30T23:59:00","capacity":10}"""
                val created = client.post("/api/activities") {
                    bearerAuth("owner")
                    contentType(ContentType.Application.Json)
                    setBody(createBody)
                }
                assertEquals(HttpStatusCode.Created, created.status)
                val invalid = client.post("/api/activities") {
                    bearerAuth("owner")
                    contentType(ContentType.Application.Json)
                    setBody(createBody.replace("2099-02-01T14:00:00", "invalid-time"))
                }
                assertEquals(HttpStatusCode.BadRequest, invalid.status)
                assertTrue(payload(invalid.bodyAsText())["error"] is JsonObject)
                val rejected = client.post("/api/reviews/review-target/reject") {
                    bearerAuth("reviewer")
                    contentType(ContentType.Application.Json)
                    setBody("""{"comment":" "}""")
                }
                assertEquals(HttpStatusCode.BadRequest, rejected.status)
                assertTrue(payload(rejected.bodyAsText())["error"] is JsonObject)
            }
        } finally {
            System.clearProperty("club.database.url")
            Files.deleteIfExists(file)
        }
    }
}
