package com.example

import com.example.models.*
import io.ktor.client.request.*
import io.ktor.client.statement.*
import io.ktor.http.*
import io.ktor.server.testing.testApplication
import kotlinx.serialization.json.*
import java.nio.file.Files
import java.sql.DriverManager
import kotlin.test.*

class WithdrawAndMyClubsTest {
    @Test
    fun `withdrawal and my clubs follow the updated contract`() {
        val file = Files.createTempFile("withdraw-my-clubs-", ".db")
        val url = "jdbc:sqlite:${file.toAbsolutePath()}"
        System.setProperty("club.database.url", url)
        try {
            testApplication {
                application { rootModule() }
                startApplication()
                Database.saveUser(User("owner", "owner", "pw", UserRole.ORGANIZER, clubName = "Club"))
                Database.saveUser(User("other", "other", "pw", UserRole.ORGANIZER, clubName = "Other"))
                Database.saveUser(User("student", "student", "pw", UserRole.PARTICIPANT))
                fun seed(id: String, status: String) = Database.saveActivity(Activity(
                    id, "Test", "Hall", "2099-01-10T14:00:00", "2099-01-10T16:00:00",
                    10, "2099-01-08T23:59:00", status, "owner", "Club"
                ))
                seed("pending", "PENDING")
                seed("rejected", "REJECTED")
                seed("approved", "APPROVED")
                suspend fun withdraw(id: String, user: String = "owner") =
                    client.delete("/api/activities/$id") { bearerAuth(user) }
                fun data(text: String) = Json.parseToJsonElement(text).jsonObject["data"]!!.jsonObject
                assertEquals(HttpStatusCode.Unauthorized, client.delete("/api/activities/pending").status)
                assertEquals(HttpStatusCode.Forbidden, withdraw("pending", "student").status)
                assertEquals(HttpStatusCode.Forbidden, withdraw("pending", "other").status)
                val missing = withdraw("missing")
                assertEquals(HttpStatusCode.NotFound, missing.status)
                assertTrue(missing.bodyAsText().contains("ACTIVITY_NOT_FOUND"))
                assertEquals(HttpStatusCode.Conflict, withdraw("approved").status)
                val withdrawn = withdraw("pending")
                assertEquals(HttpStatusCode.OK, withdrawn.status)
                val result = data(withdrawn.bodyAsText())
                assertEquals("pending", result["id"]!!.jsonPrimitive.content)
                assertEquals("CANCELLED", result["status"]!!.jsonPrimitive.content)
                val cancelledAt = result["cancelledAt"]!!.jsonPrimitive.content
                assertEquals(HttpStatusCode.Conflict, withdraw("pending").status)
                assertEquals(HttpStatusCode.OK, withdraw("rejected").status)
                assertTrue(Database.getPendingActivities().none { it.id == "pending" || it.id == "rejected" })

                DriverManager.getConnection(url).use { c ->
                    c.prepareStatement("SELECT cancelled_at FROM activities WHERE id='pending'").use { s ->
                        s.executeQuery().use { r -> r.next(); assertEquals(cancelledAt, r.getString(1)) }
                    }
                    c.createStatement().use { s ->
                        s.executeUpdate("""INSERT INTO clubs
                            (id, organizer_id, club_name, category, description, advisor_name,
                             capacity, poster_path, is_recruiting, created_at, updated_at)
                            VALUES ('club','owner','Club','Arts','Description','Advisor',10,
                                    'http://localhost:8080/uploads/clubs/test.png',1,'2026-12-01T10:00:00','2026-12-01T10:00:00')""")
                        s.executeUpdate("""INSERT INTO memberships
                            (id,club_id,participant_id,position,status,applied_at,decided_at)
                            VALUES ('membership','club','student','CLUB_MEMBER','APPROVED',
                                    '2026-12-01T10:00:00','2026-12-02T10:00:00')""")
                    }
                }
                val mine = client.get("/api/memberships/my?status=APPROVED&page=1&pageSize=1") { bearerAuth("student") }
                assertEquals(HttpStatusCode.OK, mine.status)
                val page = data(mine.bodyAsText())
                assertEquals(1, page["total"]!!.jsonPrimitive.int)
                val item = page["items"]!!.jsonArray.single().jsonObject
                assertEquals("2026-12-02T10:00:00", item["approvedAt"]!!.jsonPrimitive.content)
                val club = item["club"]!!.jsonObject
                assertEquals("club", club["id"]!!.jsonPrimitive.content)
                assertEquals(1, club["memberCount"]!!.jsonPrimitive.int)
                assertTrue(club["isRecruiting"]!!.jsonPrimitive.boolean)
                assertEquals("OPEN", club["recruitmentStatus"]!!.jsonPrimitive.content)
                assertEquals("/uploads/clubs/test.png", club["posterUrl"]!!.jsonPrimitive.content)
                val second = client.get("/api/memberships/my?status=APPROVED&page=2&pageSize=1") { bearerAuth("student") }
                assertTrue(data(second.bodyAsText())["items"]!!.jsonArray.isEmpty())
                assertEquals(HttpStatusCode.BadRequest, client.get("/api/memberships/my?page=0") { bearerAuth("student") }.status)
                assertEquals(HttpStatusCode.BadRequest, client.get("/api/clubs?pageSize=101") { bearerAuth("student") }.status)
                assertEquals(HttpStatusCode.BadRequest, client.get("/api/memberships/my?page=abc") { bearerAuth("student") }.status)
                assertEquals(HttpStatusCode.Forbidden, client.get("/api/memberships/my") { bearerAuth("owner") }.status)
                val clubs = client.get("/api/clubs?search=Club&page=1&pageSize=1") { bearerAuth("student") }
                val listed = Json.parseToJsonElement(clubs.bodyAsText()).jsonObject["data"]!!.jsonArray.single().jsonObject
                assertEquals("APPROVED", listed["myMembershipStatus"]!!.jsonPrimitive.content)
                assertEquals("/uploads/clubs/test.png", listed["posterUrl"]!!.jsonPrimitive.content)
                val empty = client.get("/api/clubs?search=missing") { bearerAuth("student") }
                assertTrue(Json.parseToJsonElement(empty.bodyAsText()).jsonObject["data"]!!.jsonArray.isEmpty())
            }
        } finally {
            System.clearProperty("club.database.url")
            Files.deleteIfExists(file)
        }
    }
}
