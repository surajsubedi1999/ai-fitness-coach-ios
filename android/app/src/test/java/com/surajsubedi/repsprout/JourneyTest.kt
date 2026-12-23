package com.surajsubedi.repsprout

import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import org.junit.*
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class JourneyTest {
    @get:Rule val ui = createAndroidComposeRule<MainActivity>()
    private fun tap(text: String) { ui.onNodeWithText(text).performScrollTo().performClick() }
    @Test fun interruptedWorkoutRestoresPaused() {
        tap("Start workout"); tap("Log set")
        ui.activityRule.scenario.recreate()
        ui.onNodeWithText("Paused. Your sets are saved here.").assertExists()
        tap("Resume"); tap("Skip rest"); tap("Log set"); tap("Finish & save")
        ui.onNodeWithText("Shoulder blade squeezes · 8 reps", substring = true).assertExists()
    }
    @Test fun logRescueSave() {
        tap("Start workout"); tap("Log set"); tap("10 min left"); tap("Pause"); tap("Resume")
        tap("Finish & save")
        ui.onNodeWithText("Comfortable squats · 8 reps", substring = true).assertExists()
        ui.activityRule.scenario.recreate()
        tap("Progress")
        ui.onNodeWithText("Comfortable squats · 8 reps", substring = true).assertExists()
    }
}
