package com.surajsubedi.repsprout

import java.time.ZoneOffset
import org.junit.Assert.*
import org.junit.Test

class ActivitySummaryTest {
    @Test fun timeOnlyRequiresConfirmationAndExcludesPauses() {
        val session = Session(Plan(), 100).pause(145).resume(300)
        val draft = Journal(active = session)
        assertEquals(draft, draft.finish(314, confirmTime = true))
        assertEquals(draft, draft.finish(315))
        val saved = draft.finish(315, confirmTime = true)
        assertEquals(60L, saved.history.single().elapsed)
        assertTrue(saved.history.single().entries.isEmpty())
        assertEquals(saved, saved.finish(400, confirmTime = true))
    }
    @Test fun countsDistinctDaysAndOnlyVisibleWorkouts() {
        val now = 7 * 86400L + 3600
        val sessions = listOf(0L, 86400L, now, now + 1).map { Session(Plan(), null, elapsed = 300, finished = it) }
        val j = Journal(history = sessions)
        val watch = Reading("a", now, 300, "Strength", "watch", "Weights")
        val imports = visibleReadings(sessions, listOf(watch, watch.copy(id = "b", kind = "Cardio")), now)
        assertEquals(ActivitySummary(2, 3, 900, 1), j.recent(imports, now, ZoneOffset.UTC))
    }
}
