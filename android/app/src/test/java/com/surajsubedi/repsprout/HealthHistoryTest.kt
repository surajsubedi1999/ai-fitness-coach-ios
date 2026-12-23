package com.surajsubedi.repsprout

import java.time.*
import org.junit.Assert.*
import org.junit.Test

class HealthHistoryTest {
    private val watch = Reading("abc", 3600, 1200, "Cardio", "watch", "Run")
    @Test fun onlyFinishedAndPositive() {
        assertEquals(listOf(watch), visibleReadings(emptyList(), listOf(watch, watch, watch.copy(id="a", seconds=0), watch.copy(id="b", end=3700)), 3600))
    }
    @Test fun sourcesDedupButDifferentKindsStay() {
        val other = watch.copy(id="b", end=3598, source="phone")
        assertEquals(1, visibleReadings(emptyList(), listOf(watch, other), 4000).size)
        assertEquals(2, visibleReadings(emptyList(), listOf(watch, other.copy(kind="Yoga")), 4000).size)
        assertEquals(2, visibleReadings(emptyList(), listOf(watch, other.copy(seconds=30)), 4000).size)
    }
    @Test fun localWinsAndDayCountsOnce() {
        val j = Journal(history = listOf(Session(Plan(goal="Endurance"), null, finished=3599, elapsed=1200)))
        assertTrue(visibleReadings(j.history, listOf(watch), 4000).isEmpty())
        assertEquals(1, j.trainingDays(listOf(watch), ZoneOffset.UTC).size)
        assertEquals(2, j.trainingDays(listOf(watch.copy(end=90000)), ZoneOffset.UTC).size)
    }
    @Test fun importedDaysAffectMilestonesWithoutChangingJournal() {
        val j = Journal()
        val days = j.trainingDays(listOf(watch), ZoneOffset.UTC)
        assertEquals("First sprout", j.stage(days.size))
        assertEquals(1, j.weekly(LocalDate.ofEpochDay(6), days))
        assertEquals(0, j.weekly(LocalDate.ofEpochDay(7), days))
        assertEquals(Journal(), j)
    }
}
