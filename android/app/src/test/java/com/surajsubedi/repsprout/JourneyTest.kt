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
    private fun tap(text: String) {
        if (text in tabs) ui.onNode(hasText(text) and isSelectable()).performClick()
        else if (text == "Finish and save") ui.onNodeWithText(text).performClick()
        else ui.onNodeWithText(text).performScrollTo().performClick()
    }
    @Test fun guidedPracticeNeverWritesAWorkout() {
        tap("Use local journal"); tap("Profile"); tap("Try the guided practice")
        ui.onNodeWithText("Skip").performClick()
        tap("Try the guided practice")
        listOf("Start workout", "Pause", "Resume", "Next exercise", "Finish practice", "Done").forEach {
            ui.onNodeWithText(it).performClick()
        }
        tap("Progress")
        ui.onNodeWithText("0 training days · 0 workouts").assertExists()
    }
    @Test fun loginAndRegistrationFields() {
        ui.onNodeWithText("Username").assertExists()
        ui.onNodeWithText("Sign in").assertIsNotEnabled()
        ui.onNodeWithText("Register").performScrollTo().performSemanticsAction(androidx.compose.ui.semantics.SemanticsActions.OnClick)
        ui.onNodeWithText("Register").assertIsSelected()
        listOf("First name", "Last name", "Email", "Password").forEach { ui.onNodeWithText(it).assertExists() }
        ui.onNodeWithText("Create Account").assertIsNotEnabled()
        ui.onNodeWithText("Login").performScrollTo().performSemanticsAction(androidx.compose.ui.semantics.SemanticsActions.OnClick)
        ui.onNodeWithText("Email").assertDoesNotExist()
    }
    @Test fun manualEntries() {
        tap("Use local journal"); tap("Workout"); tap("Log a finished workout"); tap("Zone 2 run"); tap("Save")
        ui.onNodeWithText("1 training day · 1 workout").assertExists()
        tap("Progress"); tap("Add Goal")
        ui.onNodeWithText("Title").performTextInput("Walk daily"); tap("Save")
        ui.onNodeWithText("Walk daily:", substring = true).assertExists()
        tap("Profile"); tap("Meals and nutrition"); tap("Egg bowl"); tap("Add meal")
        ui.onNodeWithText("Today · 420 kcal logged").assertExists()
    }
    @Test fun practiceDoesNotWriteGuestJournal() {
        tap("Try a workout without signing in")
        tap("Start workout"); tap("Record a set"); tap("Log set")
        ui.activityRule.scenario.recreate()
        ui.onNodeWithText("Paused. Practice only — not saved").assertExists()
        tap("Finish practice")
        ui.onNodeWithText("Practice only — not saved").assertExists()
        ui.onNodeWithText("Exit").performClick(); ui.onNodeWithText("Leave practice").performClick()
        tap("Use local journal")
        ui.onNode(hasText("Progress") and isSelectable()).performClick()
        ui.onNodeWithText("0 training days · 0 workouts").assertExists()
    }
    @Test fun tabOrderEnergyAndMeals() {
        tap("Use local journal")
        Assert.assertEquals(listOf("Today", "Workout", "Coach", "Progress", "Profile"), tabs)
        tabs.forEach { ui.onNode(hasText(it) and isSelectable()).assertIsDisplayed() }
        tap("Low")
        ui.onNodeWithText("Gentle mobility").assertExists()
        tap("Workout"); ui.onNodeWithText("Last 7 days").assertExists()
        tap("Coach"); ui.onNodeWithText("Fitness Coach").assertExists()
        tap("Profile"); tap("Meals and nutrition"); ui.onNodeWithText("Add meal").assertExists()
        tap("Today"); tap("Adjust time or preferences"); tap("Show my workout")
        ui.onNodeWithText("View workout").assertExists()
    }
    @Test fun profileExplainsReadOnlyAccessAndGuestStillWorks() {
        tap("Use local journal")
        tap("Profile")
        ui.onNodeWithText("Health Connect").assertExists()
        ui.onNodeWithText("never writes to Health Connect", substring = true).assertExists()
        tap("Today"); tap("View workout"); tap("Start workout")
        tap("Next exercise")
        ui.onNodeWithText("Shoulder blade squeezes").assertExists()
        tap("Record a set")
        ui.onNodeWithText("Log set").assertExists()
    }
    @Test fun createAndCompleteGoal() {
        tap("Use local journal")
        tap("Progress"); tap("Set goal: 3 sessions in the next 7 days")
        tap("Mark complete"); ui.activityRule.scenario.recreate()
        ui.onNodeWithText("Completed · Undo").assertExists()
    }
    @Test fun interruptedWorkoutRestoresPaused() {
        tap("Use local journal")
        tap("View workout"); tap("Start workout"); tap("Record a set"); tap("Log set")
        ui.activityRule.scenario.recreate()
        ui.onNodeWithText("Paused. Your sets are saved here.").assertExists()
        tap("Resume"); tap("Skip rest"); tap("Record a set"); tap("Log set"); tap("Finish workout"); tap("Finish and save")
        ui.onNodeWithText("Shoulder blade squeezes · 8 reps", substring = true).assertExists()
    }
    @Test fun logRescueSave() {
        tap("Use local journal")
        tap("View workout"); tap("Start workout"); tap("Record a set"); tap("Log set"); tap("Adjust workout"); tap("10 min left"); tap("Pause"); tap("Resume")
        tap("Finish workout"); tap("Finish and save")
        ui.onNodeWithText("Comfortable squats · 8 reps", substring = true).assertExists()
        ui.activityRule.scenario.recreate()
        tap("Progress")
        ui.onNodeWithText("Comfortable squats · 8 reps", substring = true).assertExists()
    }
}
