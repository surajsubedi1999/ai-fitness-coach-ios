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
            val local = Journal(active = Session(Plan(), 100, calories = 120, favorite = true).log(120),
                meals = listOf(Meal("Test", 420, LocalDate.now().toString(), type = "Breakfast", protein = 32.0, carbs = 28.0, fat = 18.0)),
                goals = listOf(Target("Test", 3.0, current = 1.0, type = "Endurance", description = "Walking"))).finish(237)
            val synced = api.sync(a, local)
            assertEquals(1, synced.history.single().entries.size)
            assertEquals(synced, api.sync(a, local))
            val second = api.signIn(a.name, pass, false)
            val downloaded = api.sync(second, Journal())
            assertEquals(137L, downloaded.history.single().elapsed)
            api.logout(second)
            assertEquals(synced, api.sync(a, synced))
            assertEquals(synced.history.single().id, downloaded.history.single().id)
            assertTrue(downloaded.history.single().entries.isEmpty())
            assertEquals(120, downloaded.history.single().calories)
            assertTrue(downloaded.history.single().favorite)
            assertEquals(local.meals.single().copy(synced = true), downloaded.meals.single())
            assertEquals(local.goals.single().copy(synced = true), downloaded.goals.single())
            assertEquals(synced.goals, downloaded.goals)
            System.getenv("REPSPROUT_SWIFT_CHECK")?.let { binary ->
                val swift = ProcessBuilder(binary, port.toString()).inheritIO().redirectInput(ProcessBuilder.Redirect.PIPE).start()
                swift.outputStream.bufferedWriter().use { it.write(a.token); it.newLine() }
                assertEquals(0, swift.waitFor())
                val shared = api.sync(a, synced)
                assertEquals(83L, shared.history.single { it.title == "Swift session" }.elapsed)
                assertEquals(137L, shared.history.single { it.id == local.history.single().id }.elapsed)
            }
            val done = synced.goals.single().copy(complete = true, edited = true)
            api.sync(a, synced.copy(goals = listOf(done)))
            assertTrue(api.sync(a, Journal()).goals.single().complete)
            assertEquals(Journal(), api.sync(b, Journal()))
            val generated = api.generate(a, Plan(excluded = setOf("Comfortable squats")), "Strength", "bodyweight", 15)
            assertFalse(generated.contains("squat", ignoreCase = true))
            assertTrue(api.coachPage(a, CoachSection.Plans).contains(generated))
            assertTrue(api.coachPage(b, CoachSection.Plans).isEmpty())
            api.coachPage(a, CoachSection.Library)
            api.coachPage(a, CoachSection.Badges)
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
