package com.surajsubedi.repsprout

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.*
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import kotlinx.coroutines.delay

// A disposable session keeps practice out of the journal, health data and sync.
@Composable internal fun WorkoutTour(close: () -> Unit) {
    var step by rememberSaveable { mutableIntStateOf(0) }
    var started by rememberSaveable { mutableLongStateOf(0L) }
    var paused by rememberSaveable { mutableLongStateOf(0L) }
    var resumed by rememberSaveable { mutableLongStateOf(0L) }
    var finished by rememberSaveable { mutableLongStateOf(0L) }
    fun now() = android.os.SystemClock.elapsedRealtime() / 1000
    var tick by remember { mutableLongStateOf(now()) }
    LaunchedEffect(step) {
        while (step == 1 || step == 3 || step == 4) { tick = now(); delay(500) }
    }
    val session = remember(started, paused, resumed, finished, step) {
        var demo = Session(Plan(), started)
        if (step >= 2) demo = demo.pause(paused)
        if (step >= 3) demo = demo.resume(resumed)
        if (step >= 4) demo = demo.copy(index = 1)
        if (step == 5) demo = demo.pause(finished)
        demo
    }
    val hints = listOf("Start a practice timer. You don’t need to exercise now.", "Tap Pause to stop the clock for a break.", "Notice the time has stopped. Resume when ready.", "Try another movement without entering reps.", "Finish this practice now. In a real workout you can save time alone after one active minute.", "Real workouts appear in Progress. Two workouts on the same day count as one active day.")
    val actions = listOf("Start workout", "Pause", "Resume", "Next exercise", "Finish practice", "Done")
    Dialog(onDismissRequest = close, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(Modifier.fillMaxSize()) {
            Column(Modifier.safeDrawingPadding().padding(20.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("Try it out · ${step + 1} of 6", Modifier.weight(1f), style = MaterialTheme.typography.titleLarge)
                    TextButton(onClick = close) { Text("Skip") }
                }
                LinearProgressIndicator(progress = { (step + 1) / 6f }, modifier = Modifier.fillMaxWidth())
                Column(Modifier.weight(1f).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                    Text("Practice only — not saved")
                    Panel {
                        Text(when (step) { 0 -> "Today"; 5 -> "Progress"; else -> session.current }, style = MaterialTheme.typography.headlineMedium)
                        if (step == 0) Text("Bodyweight strength · No equipment")
                        else {
                            val seconds = session.time(tick)
                            Text("%02d:%02d".format(seconds / 60, seconds % 60), style = MaterialTheme.typography.displayMedium)
                            Text(if (step == 5) "Practice time" else cues.getValue(session.current))
                        }
                    }
                }
                Text(hints[step], Modifier.semantics { liveRegion = LiveRegionMode.Polite })
                Action(actions[step]) {
                    tick = now()
                    when (step) { 0 -> started = tick; 1 -> paused = tick; 2 -> resumed = tick; 4 -> finished = tick }
                    if (step == 5) close() else step++
                }
            }
        }
    }
}
