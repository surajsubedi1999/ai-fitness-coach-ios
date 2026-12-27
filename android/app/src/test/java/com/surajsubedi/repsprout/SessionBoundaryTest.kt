package com.surajsubedi.repsprout

import org.junit.Assert.*
import org.junit.Test

class SessionBoundaryTest {
    @Test fun delayedCallbacksBelongOnlyToTheOriginalLogin() {
        val first = Login(1, "A", "fake", "https://example.invalid")
        val second = Login(1, "A", "fake", "https://example.invalid")
        assertEquals(first.owner, second.owner)
        assertFalse(sameSession(first, second))
        assertFalse(sameSession(first, null))
        assertFalse(sameSession(null, second))
        assertTrue(sameSession(second, second))
        assertTrue(sameSession(null, null))
    }
}
