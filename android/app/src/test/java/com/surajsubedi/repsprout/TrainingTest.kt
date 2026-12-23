package com.surajsubedi.repsprout

import org.junit.Assert.*
import org.junit.Test
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

class TrainingTest {
    private val s = Session(Plan(gear = "Bands"), 100L, 500L)
    @Test fun rescuePreservesRecords() {
        val logged = s.copy(kg = 5.0).log(110).log(141)
        val short = logged.rescue("10", 150).rescue("No equipment", 151)
        assertEquals(2, short.entries.size)
        assertEquals(logged.entries, short.entries)
        assertEquals(350L, short.left(150))
        assertFalse(short.moves.any { it.contains("band") })
    }
    @Test fun clockSurvivesPause() {
        val paused = s.log(110).pause(115)
        assertEquals(25L, paused.rest(300)); assertEquals(0L, paused.left(510))
        assertEquals(paused, paused.log(300)); assertEquals(0L, paused.resume(300).rest(325))
    }
    @Test fun progressCountsDaysNotSessions() {
        val one = Journal(active = s.log(120)).finish(150)
        assertEquals(one, one.finish(160))
        assertEquals(1, one.copy(active = Session(Plan(), 160).log(170)).finish(180).days().size)
        assertTrue(Journal(active = s).finish(200).history.isEmpty())
    }
    @Test fun recovery() {
        val json = Json { encodeDefaults = true }
        val draft = Journal(active = s.log(110).pause(112))
        assertEquals(draft, json.decodeFromString<Journal>(json.encodeToString(draft)))
    }
    @Test fun exclusions() {
        val p = Plan(excluded = setOf("Comfortable squats"))
        assertFalse(Session(p, 100).rescue("No equipment", 120).moves.contains("Comfortable squats"))
        assertTrue(p.copy(excluded = cues.keys).moves().isEmpty())
    }
}
