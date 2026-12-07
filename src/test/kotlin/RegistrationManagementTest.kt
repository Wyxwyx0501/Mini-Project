package com.example

import com.example.models.*
import io.ktor.client.request.*
import io.ktor.client.statement.bodyAsText
import io.ktor.http.*
import io.ktor.server.testing.testApplication
import java.nio.file.Files
import java.time.LocalDate
import kotlin.test.*

class RegistrationManagementTest {
    @Test
    fun `participants cancel their own bookings and organizers see their own attendees`() {
        val file = Files.createTempFile("registration-management-", ".db")
        System.setProperty("club.database.url", "jdbc:sqlite:${file.toAbsolutePath()}")
        try {
            testApplication {
                application { rootModule() }
                startApplication()
                val student = User("student", "student", "demo123", UserRole.PARTICIPANT,
                    displayName = "Test Student", studentId = "S001")
                Database.saveUser(student)
                Database.saveUser(User("other-student", "other-student", "demo123", UserRole.PARTICIPANT))
                Database.saveUser(User("owner", "owner", "demo123", UserRole.ORGANIZER, clubName = "club"))
                Database.saveUser(User("other-owner", "other-owner", "demo123", UserRole.ORGANIZER, clubName = "other"))
                Database.saveActivity(Activity(
                    id = "event", title = "Event", location = "Hall",
                    startTime = "2099-01-01T14:00:00", endTime = "2099-01-01T16:00:00",
                    capacity = 1, deadline = LocalDate.now().plusDays(2).atTime(23, 59, 59).toString(),
                    status = "APPROVED", organizerId = "owner", clubName = "club"
                ))
                val registration = Database.registerForActivity("event", student)
                assertEquals(HttpStatusCode.Unauthorized, client.get("/api/registrations/my").status)
                assertEquals(HttpStatusCode.Forbidden, client.get("/api/registrations/my") { bearerAuth("owner") }.status)
                val mine = client.get("/api/registrations/my?status=REGISTERED") { bearerAuth("student") }
                assertEquals(HttpStatusCode.OK, mine.status)
                assertTrue(mine.bodyAsText().contains(registration.id))
                assertTrue(mine.bodyAsText().contains("\"registeredCount\":1"))
                assertTrue(Database.getMyRegistrations("other-student", null).isEmpty())
                val attendees = client.get("/api/activities/event/registrations") { bearerAuth("owner") }
                assertEquals(HttpStatusCode.OK, attendees.status)
                assertTrue(attendees.bodyAsText().contains("Test Student"))
                assertTrue(attendees.bodyAsText().contains("S001"))
                assertEquals(HttpStatusCode.Forbidden, client.get("/api/activities/event/registrations") {
                    bearerAuth("other-owner")
                }.status)
                assertEquals(HttpStatusCode.BadRequest, client.get("/api/registrations/my?status=INVALID") {
                    bearerAuth("student")
                }.status)
                assertEquals(HttpStatusCode.Forbidden, client.delete("/api/registrations/${registration.id}") {
                    bearerAuth("other-student")
                }.status)
                assertEquals(HttpStatusCode.OK, client.delete("/api/registrations/${registration.id}") {
                    bearerAuth("student")
                }.status)
                assertEquals(0, Database.countActiveRegistrations("event"))
                assertEquals(HttpStatusCode.Conflict, client.delete("/api/registrations/${registration.id}") {
                    bearerAuth("student")
                }.status)
                assertEquals("CANCELLED", Database.getMyRegistrations("student", "CANCELLED").single().status)
                assertTrue(Database.getOrganizerRegistrations("event", "owner", "REGISTERED").isEmpty())
                assertEquals(HttpStatusCode.NotFound, client.delete("/api/registrations/missing") {
                    bearerAuth("student")
                }.status)
                val second = Database.registerForActivity("event", student)
                assertNotEquals(registration.id, second.id)
                assertEquals(1, Database.countActiveRegistrations("event"))
                Database.updateActivityStatus("event", "PENDING")
                assertEquals(HttpStatusCode.Conflict, client.get("/api/activities/event/registrations") {
                    bearerAuth("owner")
                }.status)
            }
        } finally {
            System.clearProperty("club.database.url")
            Files.deleteIfExists(file)
        }
    }
}