package com.surajsubedi.repsprout

import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import kotlinx.coroutines.*

enum class CoachSection(val title: String, val path: String, val limit: Int, val empty: String) {
    Plans("Workout Plans", "workout-plans/?ordering=-created_at", 5, "No generated plans yet."),
    Library("Exercise Library", "exercises/library/", 6, "No exercises available yet."),
    Badges("Badges", "badges/", 6, "No badges available yet.")
}

@Composable internal fun CoachPanel(login: Login, plan: Plan) {
    val api = remember(login) { AccountApi(login.host) }
    var optedIn by remember(login) { mutableStateOf(false) }
    var refresh by remember { mutableIntStateOf(0) }
    Panel {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("Use my workout history and messages for AI coaching", Modifier.weight(1f))
            Switch(optedIn, { optedIn = it })
        }
        TextButton({ refresh++ }) { Text("Refresh coach data") }
    }
    if (optedIn) {
        Panel { ServerCoach(login) }
        Panel {
            val scope = rememberCoroutineScope()
            var goal by remember { mutableStateOf(plan.goal) }
            var equipment by remember { mutableStateOf(if (plan.gear == "None") "bodyweight" else plan.gear) }
            var duration by remember { mutableIntStateOf(plan.minutes.coerceIn(10, 90)) }
            var status by remember { mutableStateOf("") }
            var generating by remember { mutableStateOf(false) }
            Text("Generate Workout", style = MaterialTheme.typography.titleLarge)
            Choices("Goal", listOf("Strength", "Hypertrophy", "Endurance", "Mobility"), goal) { if (!generating) goal = it }
            OutlinedTextField(equipment, { equipment = it.take(80) }, enabled = !generating, label = { Text("Equipment") })
            Row(verticalAlignment = Alignment.CenterVertically) {
                OutlinedButton({ duration -= 5 }, enabled = !generating && duration > 10) { Text("−") }
                Text("  $duration min  ")
                OutlinedButton({ duration += 5 }, enabled = !generating && duration < 90) { Text("+") }
            }
            Text("Build sends your training preferences and excluded movements to your account server. A template is used if the model is unavailable.")
            Action(if (generating) "Building…" else "Build Workout", !generating) {
                generating = true; status = ""
                scope.launch {
                    try {
                        withContext(Dispatchers.IO) { api.generate(login, plan, goal, equipment, duration) }
                        status = "Added to Workout Plans."; refresh++
                    } catch (e: CancellationException) { throw e }
                    catch (e: ApiError) { status = if (e.code == 400) "Check your preferences or try Today." else "Couldn’t generate a workout. Try again." }
                    catch (_: Exception) { status = "Check Workout Plans before retrying. The server didn’t confirm." }
                    finally { generating = false }
                }
            }
            if (status.isNotEmpty()) Text(status)
        }
    }
    CoachSection.entries.forEach { section ->
        Panel {
            Text(section.title, style = MaterialTheme.typography.titleLarge)
            var rows by remember(login, refresh) { mutableStateOf(listOf("Loading…")) }
            LaunchedEffect(login, refresh) {
                rows = try { withContext(Dispatchers.IO) { api.coachPage(login, section) }.ifEmpty { listOf(section.empty) } }
                catch (e: CancellationException) { throw e }
                catch (_: Exception) { listOf("Couldn’t load ${section.title}. Refresh to retry.") }
            }
            rows.forEach { Text(it) }
        }
    }
}
