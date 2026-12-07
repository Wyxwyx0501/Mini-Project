package com.example

import com.example.models.ClubPosition
import com.example.models.User
import com.example.models.UserRole
import io.ktor.client.request.*
import io.ktor.client.request.forms.*
import io.ktor.client.statement.*
import io.ktor.http.*
import io.ktor.server.testing.testApplication
import kotlinx.serialization.json.*
import java.awt.image.BufferedImage
import java.io.ByteArrayOutputStream
import java.io.File
import java.net.URI
import java.nio.file.Files
import java.sql.DriverManager
import java.util.concurrent.Callable
import java.util.concurrent.Executors
import javax.imageio.ImageIO
import kotlin.test.*

class RecruitmentTest {
    @Test
    fun `organizers manage memberships with ownership status and capacity checks`() {
        val databaseFile = Files.createTempFile("club-management-", ".db")
        val url = "jdbc:sqlite:${databaseFile.toAbsolutePath()}"
        System.setProperty("club.database.url", url)
        try {
            testApplication {
                application { rootModule() }
                startApplication()
                seedClubs(url)
                executeSql(url, "UPDATE clubs SET is_recruiting = 1, capacity = 1 WHERE id = 'club'")
                val first = Database.applyToClub("club", ClubPosition.CLUB_MEMBER, Database.getUserById("student")!!)
                val second = Database.applyToClub("club", ClubPosition.CLUB_MEMBER, Database.getUserById("other-student")!!)
                val firstPath = "/api/clubs/my/members/${first.id}"
                val secondPath = "/api/clubs/my/members/${second.id}"
                assertEquals(HttpStatusCode.Unauthorized, client.post("$firstPath/approve").status)
                assertEquals(HttpStatusCode.Forbidden, client.post("$firstPath/approve") { bearerAuth("student") }.status)
                assertEquals(HttpStatusCode.Forbidden, client.post("$firstPath/approve") { bearerAuth("other-owner") }.status)
                assertEquals(HttpStatusCode.NotFound, client.post("/api/clubs/my/members/missing/approve") { bearerAuth("owner") }.status)
                assertEquals(HttpStatusCode.Conflict, client.delete(firstPath) { bearerAuth("owner") }.status)
                val executor = Executors.newFixedThreadPool(2)
                try {
                    val results = executor.invokeAll(listOf(first.id, second.id).map { id ->
                        Callable {
                            try { Database.approveClubMember(id, "owner"); "APPROVED" }
                            catch (cause: ApiException) { cause.code }
                        }
                    }).map { it.get() }
                    assertEquals(1, results.count { it == "APPROVED" })
                    assertEquals(1, results.count { it == "CLUB_FULL" })
                } finally { executor.shutdownNow() }
                val approved = Database.getClubMembers("owner", com.example.models.MembershipStatus.APPROVED).single()
                val pendingId = if (approved.id == first.id) second.id else first.id
                val approvedPath = "/api/clubs/my/members/${approved.id}"
                assertNotNull(approved.decidedAt)
                assertEquals(HttpStatusCode.Conflict, client.post("$approvedPath/reject") { bearerAuth("owner") }.status)
                val invalid = client.patch("$approvedPath/position") {
                    bearerAuth("owner"); contentType(ContentType.Application.Json)
                    setBody("""{"position":"INVALID"}""")
                }
                assertEquals("INVALID_CLUB_POSITION", errorCode(invalid.bodyAsText()))
                val changed = client.patch("$approvedPath/position") {
                    bearerAuth("owner"); contentType(ContentType.Application.Json)
                    setBody("""{"position":"CLUB_MANAGER"}""")
                }
                assertEquals(HttpStatusCode.OK, changed.status)
                val changedData = data(changed.bodyAsText()).jsonObject
                assertEquals("CLUB_MANAGER", changedData["position"]!!.jsonPrimitive.content)
                assertEquals(approved.decidedAt, changedData["decidedAt"]!!.jsonPrimitive.content)
                assertEquals(HttpStatusCode.OK, client.delete(approvedPath) { bearerAuth("owner") }.status)
                assertEquals(HttpStatusCode.Conflict, client.delete(approvedPath) { bearerAuth("owner") }.status)
                val rejected = client.post("/api/clubs/my/members/$pendingId/reject") { bearerAuth("owner") }
                assertEquals(HttpStatusCode.OK, rejected.status)
                assertEquals("REJECTED", data(rejected.bodyAsText()).jsonObject["status"]!!.jsonPrimitive.content)
                val reapplied = Database.applyToClub("club", ClubPosition.DEPARTMENT_MANAGER,
                    Database.getUserById(if (pendingId == first.id) "student" else "other-student")!!)
                val response = client.post("/api/clubs/my/members/${reapplied.id}/approve") { bearerAuth("owner") }
                assertEquals(HttpStatusCode.OK, response.status)
                val result = data(response.bodyAsText()).jsonObject
                assertEquals("APPROVED", result["status"]!!.jsonPrimitive.content)
                assertTrue(result["participant"]!!.jsonObject.containsKey("studentId"))
                assertEquals(1, Database.getClubs(Database.getUserById("owner")!!).first { it.id == "club" }.memberCount)
            }
        } finally {
            System.clearProperty("club.database.url")
            Files.deleteIfExists(databaseFile)
        }
    }

    private fun executeSql(url: String, sql: String, vararg values: Any?) {
        DriverManager.getConnection(url).use { connection ->
            connection.prepareStatement(sql).use { statement ->
                values.forEachIndexed { index, value -> statement.setObject(index + 1, value) }
                statement.executeUpdate()
            }
        }
    }

    private fun seedClubs(url: String) {
        Database.saveUser(User("owner", "owner", "pw", UserRole.ORGANIZER, clubName = "Test Club"))
        Database.saveUser(User("other-owner", "other-owner", "pw", UserRole.ORGANIZER, clubName = "Other Club"))
        Database.saveUser(User("student", "student", "pw", UserRole.PARTICIPANT,
            displayName = "Test Student", studentId = "S001"))
        Database.saveUser(User("other-student", "other-student", "pw", UserRole.PARTICIPANT))
        Database.saveUser(User("reviewer", "reviewer", "pw", UserRole.REVIEWER))
        val insert = """
            INSERT INTO clubs (id, organizer_id, club_name, capacity, is_recruiting, created_at, updated_at)
            VALUES (?, ?, ?, 2, 0, ?, ?)
        """.trimIndent()
        val now = Database.nowText()
        executeSql(url, insert, "club", "owner", "Test Club", now, now)
        executeSql(url, insert, "closed-club", "other-owner", "Other Club", now, now)
    }

    private fun data(text: String) = Json.parseToJsonElement(text).jsonObject["data"]!!

    private fun errorCode(text: String) =
        Json.parseToJsonElement(text).jsonObject["error"]!!.jsonObject["code"]!!.jsonPrimitive.content

    private fun recruitmentForm(
        name: String = "Published Club",
        capacity: Int = 2,
        poster: ByteArray? = null,
        hasPoster: Boolean = poster != null,
        remove: Boolean = false,
        mimeType: String = "image/png"
    ) = MultiPartFormDataContent(formData {
        append("clubName", name)
        append("category", "Arts")
        append("description", "A club for students")
        append("advisorName", "Professor Smith")
        append("capacity", capacity.toString())
        append("hasPoster", hasPoster.toString())
        append("removeExistingPoster", remove.toString())
        if (poster != null) {
            append("poster", poster, Headers.build {
                append(HttpHeaders.ContentType, mimeType)
                append(HttpHeaders.ContentDisposition, "filename=\"poster.png\"")
            })
        }
    })

    @Test
    fun `publishing validates and manages recruitment posters`() {
        val databaseFile = Files.createTempFile("club-publish-", ".db")
        val url = "jdbc:sqlite:${databaseFile.toAbsolutePath()}"
        val posterFiles = mutableListOf<File>()
        System.setProperty("club.database.url", url)
        try {
            testApplication {
                application { rootModule() }
                startApplication()
                seedClubs(url)
                suspend fun publish(body: MultiPartFormDataContent, userId: String = "owner") =
                    client.put("/api/clubs/my/recruitment") {
                        bearerAuth(userId)
                        setBody(body)
                    }

                assertEquals(HttpStatusCode.Forbidden, publish(recruitmentForm(), "student").status)
                assertEquals(HttpStatusCode.BadRequest, client.put("/api/clubs/my/recruitment") {
                    bearerAuth("owner")
                    contentType(ContentType.Application.Json)
                    setBody("{}")
                }.status)
                assertEquals(HttpStatusCode.BadRequest, publish(recruitmentForm(capacity = 0)).status)
                assertEquals(HttpStatusCode.BadRequest, publish(recruitmentForm(name = " ")).status)
                assertEquals(HttpStatusCode.BadRequest, publish(recruitmentForm(hasPoster = true)).status)
                val published = publish(recruitmentForm())
                assertEquals(HttpStatusCode.OK, published.status)
                assertEquals("Published Club", data(published.bodyAsText()).jsonObject["clubName"]!!.jsonPrimitive.content)
                assertEquals("Published Club", Database.getUserById("owner")!!.clubName)
                // A successful application verifies that publication opened recruitment.
                Database.applyToClub("club", ClubPosition.CLUB_MEMBER, Database.getUserById("student")!!)

                val png = ByteArrayOutputStream().use { output ->
                    ImageIO.write(BufferedImage(2, 2, BufferedImage.TYPE_INT_RGB), "png", output)
                    output.toByteArray()
                }
                val uploaded = publish(recruitmentForm(poster = png))
                assertEquals(HttpStatusCode.OK, uploaded.status)
                val firstUrl = data(uploaded.bodyAsText()).jsonObject["posterUrl"]!!.jsonPrimitive.content
                val firstFile = File("uploads/clubs", URI(firstUrl).path.substringAfterLast('/'))
                posterFiles.add(firstFile)
                assertTrue(firstFile.exists())
                val imageResponse = client.get(URI(firstUrl).rawPath)
                assertEquals(HttpStatusCode.OK, imageResponse.status)
                assertContentEquals(png, imageResponse.bodyAsBytes())

                val kept = publish(recruitmentForm(hasPoster = true))
                assertEquals(HttpStatusCode.OK, kept.status)
                assertEquals(firstUrl, data(kept.bodyAsText()).jsonObject["posterUrl"]!!.jsonPrimitive.content)
                assertEquals(HttpStatusCode.BadRequest,
                    publish(recruitmentForm(hasPoster = true, remove = true)).status)
                val replaced = publish(recruitmentForm(poster = png, remove = true))
                assertEquals(HttpStatusCode.OK, replaced.status)
                val secondUrl = data(replaced.bodyAsText()).jsonObject["posterUrl"]!!.jsonPrimitive.content
                val secondFile = File("uploads/clubs", URI(secondUrl).path.substringAfterLast('/'))
                posterFiles.add(secondFile)
                assertNotEquals(firstUrl, secondUrl)
                assertFalse(firstFile.exists())
                assertTrue(secondFile.exists())

                val conflict = publish(recruitmentForm(name = "Other Club", poster = png))
                assertEquals(HttpStatusCode.Conflict, conflict.status)
                assertEquals("CLUB_NAME_EXISTS", errorCode(conflict.bodyAsText()))
                assertEquals(secondUrl, URI(Database.getClubs(Database.getUserById("owner")!!, "owner").single().posterUrl!!).path)
                assertTrue(secondFile.exists())
                val stale = assertFailsWith<ApiException> {
                    Database.updateClubRecruitment("owner", "Published Club", "Arts", "Description",
                        "Advisor", 2, null, true, firstUrl)
                }
                assertEquals("CLUB_UPDATED", stale.code)

                assertEquals(HttpStatusCode.BadRequest,
                    publish(recruitmentForm(poster = "invalid image".toByteArray())).status)
                assertEquals(HttpStatusCode.BadRequest,
                    publish(recruitmentForm(poster = png, mimeType = "image/jpeg")).status)
                assertEquals(HttpStatusCode.BadRequest,
                    publish(recruitmentForm(poster = png, hasPoster = false)).status)
                val tooLarge = publish(recruitmentForm(poster = ByteArray(5 * 1024 * 1024 + 1)))
                assertEquals(HttpStatusCode.PayloadTooLarge, tooLarge.status)
                assertEquals("POSTER_TOO_LARGE", errorCode(tooLarge.bodyAsText()))

                val removed = publish(recruitmentForm(remove = true))
                assertEquals(HttpStatusCode.OK, removed.status)
                assertTrue(data(removed.bodyAsText()).jsonObject["posterUrl"] in listOf(null, JsonNull))
                assertFalse(secondFile.exists())
            }
        } finally {
            posterFiles.forEach { it.delete() }
            System.clearProperty("club.database.url")
            Files.deleteIfExists(databaseFile)
        }
    }

    @Test
    fun `students apply query withdraw leave and cannot create duplicate active records`() {
        val databaseFile = Files.createTempFile("club-memberships-", ".db")
        val url = "jdbc:sqlite:${databaseFile.toAbsolutePath()}"
        System.setProperty("club.database.url", url)
        try {
            testApplication {
                application { rootModule() }
                startApplication()
                seedClubs(url)
                suspend fun apply(clubId: String = "club", position: String = "CLUB_MEMBER", userId: String = "student") =
                    client.post("/api/memberships") {
                        bearerAuth(userId)
                        contentType(ContentType.Application.Json)
                        setBody("""{"clubId":"$clubId","position":"$position"}""")
                    }

                assertEquals(HttpStatusCode.Unauthorized, client.get("/api/memberships/my").status)
                assertEquals(HttpStatusCode.Forbidden, apply(userId = "owner").status)
                assertEquals(HttpStatusCode.BadRequest, apply(clubId = "").status)
                val invalidPosition = apply(position = "OTHER")
                assertEquals(HttpStatusCode.BadRequest, invalidPosition.status)
                assertEquals("INVALID_CLUB_POSITION", errorCode(invalidPosition.bodyAsText()))
                assertEquals(HttpStatusCode.NotFound, apply(clubId = "missing").status)
                val closed = apply(clubId = "closed-club")
                assertEquals(HttpStatusCode.Conflict, closed.status)
                assertEquals("RECRUITMENT_CLOSED", errorCode(closed.bodyAsText()))
                executeSql(url, "UPDATE clubs SET is_recruiting = 1 WHERE id = 'club'")

                val applied = apply(position = "DEPARTMENT_MANAGER")
                assertEquals(HttpStatusCode.Created, applied.status)
                val appliedData = data(applied.bodyAsText()).jsonObject
                val membershipId = appliedData["id"]!!.jsonPrimitive.content
                assertEquals("PENDING", appliedData["status"]!!.jsonPrimitive.content)
                assertEquals("DEPARTMENT_MANAGER", appliedData["position"]!!.jsonPrimitive.content)
                val duplicate = apply()
                assertEquals(HttpStatusCode.Conflict, duplicate.status)
                assertEquals("APPLICATION_PENDING", errorCode(duplicate.bodyAsText()))
                val student = Database.getUserById("student")!!
                val club = Database.getClubs(student).first { it.id == "club" }
                assertEquals("PENDING", club.myMembershipStatus!!.name)
                assertEquals("DEPARTMENT_MANAGER", club.myRequestedPosition!!.name)
                assertEquals(0, club.memberCount)

                val mine = client.get("/api/memberships/my?status=PENDING") { bearerAuth("student") }
                assertEquals(HttpStatusCode.OK, mine.status)
                assertEquals(membershipId, data(mine.bodyAsText()).jsonObject["items"]!!.jsonArray.single().jsonObject["id"]!!.jsonPrimitive.content)
                val others = client.get("/api/memberships/my") { bearerAuth("other-student") }
                assertTrue(data(others.bodyAsText()).jsonObject["items"]!!.jsonArray.isEmpty())
                assertEquals(HttpStatusCode.BadRequest, client.get("/api/memberships/my?status=INVALID") {
                    bearerAuth("student")
                }.status)
                assertEquals(HttpStatusCode.Forbidden, client.delete("/api/memberships/$membershipId") {
                    bearerAuth("other-student")
                }.status)
                val withdrawn = client.delete("/api/memberships/$membershipId") { bearerAuth("student") }
                assertEquals(HttpStatusCode.OK, withdrawn.status)
                assertEquals("LEFT", data(withdrawn.bodyAsText()).jsonObject["status"]!!.jsonPrimitive.content)
                assertEquals(HttpStatusCode.Conflict, client.delete("/api/memberships/$membershipId") {
                    bearerAuth("student")
                }.status)
                assertNull(Database.getClubs(student).first { it.id == "club" }.myMembershipStatus)

                val reapplied = apply()
                assertEquals(HttpStatusCode.Created, reapplied.status)
                val nextId = data(reapplied.bodyAsText()).jsonObject["id"]!!.jsonPrimitive.content
                assertNotEquals(membershipId, nextId)
                // Seed an approved state until organizer approval endpoints are implemented.
                val decidedAt = Database.nowText()
                executeSql(url, "UPDATE memberships SET status = 'APPROVED', decided_at = ? WHERE id = ?", decidedAt, nextId)
                executeSql(url, "UPDATE clubs SET capacity = 1 WHERE id = 'club'")
                val alreadyMember = apply()
                assertEquals("ALREADY_MEMBER", errorCode(alreadyMember.bodyAsText()))
                val full = apply(userId = "other-student")
                assertEquals(HttpStatusCode.Conflict, full.status)
                assertEquals("CLUB_FULL", errorCode(full.bodyAsText()))
                assertEquals(1, Database.getClubs(student).first { it.id == "club" }.memberCount)
                val left = client.delete("/api/memberships/$nextId") { bearerAuth("student") }
                assertEquals(HttpStatusCode.OK, left.status)
                assertEquals(decidedAt, data(left.bodyAsText()).jsonObject["decidedAt"]!!.jsonPrimitive.content)
                assertEquals(0, Database.getClubs(student).first { it.id == "club" }.memberCount)
                assertEquals(HttpStatusCode.NotFound, client.delete("/api/memberships/missing") { bearerAuth("student") }.status)

                val executor = Executors.newFixedThreadPool(4)
                try {
                    val tasks = (1..4).map {
                        Callable {
                            try {
                                Database.applyToClub("club", ClubPosition.CLUB_MEMBER, student)
                                "CREATED"
                            } catch (cause: ApiException) {
                                cause.code
                            }
                        }
                    }
                    val results = executor.invokeAll(tasks).map { it.get() }
                    assertEquals(1, results.count { it == "CREATED" })
                    assertEquals(3, results.count { it == "APPLICATION_PENDING" })
                } finally {
                    executor.shutdownNow()
                }
            }
        } finally {
            System.clearProperty("club.database.url")
            Files.deleteIfExists(databaseFile)
        }
    }
}
