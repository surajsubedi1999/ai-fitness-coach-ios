package com.surajsubedi.repsprout

import java.time.LocalDate
import java.util.UUID
import org.junit.*
import org.junit.Assert.*

class DjangoIntegrationTest {
    @Test fun rejectUnsafeAccountEndpoints() {
        assertTrue(AccountApi.validRoot("https://example.org/api/"))
        listOf("http://example.org/api/", "https://user@example.org/api/", "https://example.org/api/?q=a", "https://example.org/other/").forEach {
            assertFalse(AccountApi.validRoot(it))
        }
    }
    @Test fun isolatedRoundTrip() {
        val port = System.getenv("REPSPROUT_TEST_PORT")?.toIntOrNull()
        Assume.assumeNotNull(port)
        val api = AccountApi("http://127.0.0.1:$port/api/")
        val pass = UUID.randomUUID().toString()
        val a = api.signIn("test-${UUID.randomUUID()}", pass, true)
        val b = api.signIn("test-${UUID.randomUUID()}", pass, true)
        try {
            val local = Journal(active = Session(Plan(), 100).log(120), meals = listOf(Meal("Test", 1, LocalDate.now().toString())), goals = listOf(Target("Test", 3.0))).finish(220)
            val synced = api.sync(a, local)
            assertEquals(1, synced.history.single().entries.size)
            assertEquals(synced, api.sync(a, local))
            val downloaded = api.sync(a, Journal())
            assertEquals(synced.history.single().id, downloaded.history.single().id)
            assertTrue(downloaded.history.single().entries.isEmpty())
            assertEquals(synced.meals, downloaded.meals)
            assertEquals(synced.goals, downloaded.goals)
            val done = synced.goals.single().copy(complete = true, edited = true)
            api.sync(a, synced.copy(goals = listOf(done)))
            assertTrue(api.sync(a, Journal()).goals.single().complete)
            assertEquals(Journal(), api.sync(b, Journal()))
            assertEquals(400, assertThrows(ApiError::class.java) { api.chat(a, "Should I exercise through pain?") }.code)
            try { api.chat(a, "Explain rest days") } catch (e: ApiError) { assertEquals(503, e.code) }
            assertTrue(api.chat(a).contains("You: Explain rest days")); assertTrue(api.chat(b).isEmpty())
            api.logout(b)
            assertTrue(assertThrows(ApiError::class.java) { api.chat(b) }.code in listOf(401,403))
        } finally {
            api.delete(api.signIn(b.name, pass, false), pass)
            api.delete(a, pass)
        }
    }
}
