package com.example

import com.example.models.User
import com.example.models.UserRole
import io.ktor.client.request.*
import io.ktor.http.*
import io.ktor.server.testing.testApplication
import java.nio.file.Files
import kotlin.test.*

class AdminUsersTest {
    @Test
    fun `admin manages users and rejects conflicting accounts`() {
        val file = Files.createTempFile("admin-users-", ".db")
        System.setProperty("club.database.url", "jdbc:sqlite:${file.toAbsolutePath()}")
        try {
            testApplication {
                application { rootModule() }
                startApplication()
                Database.saveUser(User("participant-test", "participant-test", "demo123", UserRole.PARTICIPANT))

                assertEquals(HttpStatusCode.Unauthorized, client.get("/api/admin/users").status)
                assertEquals(HttpStatusCode.Forbidden, client.get("/api/admin/users") {
                    bearerAuth("participant-test")
                }.status)
                val body = """{"username":"new-user","password":"demo123","displayName":"New Student","role":"PARTICIPANT","studentId":"S001"}"""
                assertEquals(HttpStatusCode.Created, client.post("/api/admin/users") {
                    bearerAuth("admin-001")
                    contentType(ContentType.Application.Json)
                    setBody(body)
                }.status)
                assertEquals(HttpStatusCode.Conflict, client.post("/api/admin/users") {
                    bearerAuth("admin-001")
                    contentType(ContentType.Application.Json)
                    setBody(body)
                }.status)
                val id = Database.getUserByUsername("new-user")!!.id
                assertEquals(HttpStatusCode.OK, client.get("/api/admin/users/$id") {
                    bearerAuth("admin-001")
                }.status)
                assertEquals(HttpStatusCode.OK, client.put("/api/admin/users/$id") {
                    bearerAuth("admin-001")
                    contentType(ContentType.Application.Json)
                    setBody("""{"username":"new-user","displayName":"Updated Student","role":"PARTICIPANT","studentId":"S001"}""")
                }.status)
                assertEquals("demo123", Database.getUserById(id)!!.password)
                assertEquals("Updated Student", Database.getUserById(id)!!.displayName)
                assertEquals(HttpStatusCode.OK, client.patch("/api/admin/users/$id/status") {
                    bearerAuth("admin-001")
                    contentType(ContentType.Application.Json)
                    setBody("""{"isActive":false}""")
                }.status)
                assertEquals(HttpStatusCode.Forbidden, client.get("/api/me") { bearerAuth(id) }.status)
                assertTrue(Database.searchUsers("Updated", UserRole.PARTICIPANT, false).any { it.id == id })

                val organizer = """{"username":"organizer-new","password":"demo123","displayName":"Club Organizer","role":"ORGANIZER","clubName":"club"}"""
                assertEquals(HttpStatusCode.Created, client.post("/api/admin/users") {
                    bearerAuth("admin-001")
                    contentType(ContentType.Application.Json)
                    setBody(organizer)
                }.status)
                assertEquals(HttpStatusCode.Conflict, client.post("/api/admin/users") {
                    bearerAuth("admin-001")
                    contentType(ContentType.Application.Json)
                    setBody(organizer.replace("organizer-new", "organizer-other"))
                }.status)
                assertEquals(HttpStatusCode.BadRequest, client.post("/api/admin/users") {
                    bearerAuth("admin-001")
                    contentType(ContentType.Application.Json)
                    setBody(body.replace("PARTICIPANT", "INVALID"))
                }.status)
                assertEquals(HttpStatusCode.OK, client.delete("/api/admin/users/$id") {
                    bearerAuth("admin-001")
                }.status)
                assertNull(Database.getUserById(id))
                assertEquals(HttpStatusCode.NotFound, client.get("/api/admin/users/$id") {
                    bearerAuth("admin-001")
                }.status)
                assertEquals(HttpStatusCode.Unauthorized, client.get("/api/me") { bearerAuth(id) }.status)
            }
        } finally {
            System.clearProperty("club.database.url")
            Files.deleteIfExists(file)
        }
    }
}