package com.surajsubedi.repsprout

import android.app.TimePickerDialog
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.time.*
import java.time.format.DateTimeFormatter

private fun clock() = Instant.now().epochSecond
private fun duration(t: Long) = "%02d:%02d".format(t / 60, t % 60)
private val navy = Color(0xff181b32)
private val coral = Color(0xffff8066)
private val format = Json { encodeDefaults = true; ignoreUnknownKeys = true }

class MainActivity : ComponentActivity() {
    private val store by lazy { getSharedPreferences("training", MODE_PRIVATE) }
    private var login by mutableStateOf<Login?>(null)
    private val journalKey get() = login?.let { "account:${it.owner}" } ?: "journal"
    private val vault by lazy { credentials(this) }
    private fun loadJournal() {
        journal = runCatching { store.getString(journalKey, null)?.let { format.decodeFromString<Journal>(it) } ?: Journal() }.getOrNull()
    }
    private fun switch(next: Login?, deleted: Boolean) {
        if (next == null) vault.edit().clear().apply()
        else vault.edit().putString("session", format.encodeToString(next)).apply()
        val edit = store.edit().remove("healthOwner").putBoolean("signedIn", next != null)
        if (deleted && login != null) edit.remove(journalKey)
        edit.apply()
        login = next
        loadJournal()
    }
    private var journal by mutableStateOf<Journal?>(null)
    private fun save(value: Journal) {
        val snapshot = value.copy(active = value.active?.pause(clock()))
        store.edit().putString(journalKey, format.encodeToString(snapshot)).apply()
        journal = value
    }
    override fun onStop() {
        journal?.let { j -> j.active?.let { save(j.copy(active = it.pause(clock()))) } }
        super.onStop()
    }
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        if (getSharedPreferences("training", MODE_PRIVATE).getBoolean("signedIn", false)) login = runCatching {
            vault.getString("session", null)?.let { format.decodeFromString<Login>(it) }?.takeIf {
                AccountApi.validRoot(it.host) && (BuildConfig.API.isEmpty() || it.host == BuildConfig.API)
            }
        }.getOrNull()
        loadJournal()
        setContent {
            val colors = if (isSystemInDarkTheme()) darkColorScheme(primary = coral, onPrimary = navy, background = navy, secondaryContainer = Color(0xff414777))
                else lightColorScheme(primary = Color(0xffa63221), secondaryContainer = Color(0xffdfe2ff), background = Color(0xfffaf9ff))
            MaterialTheme(colorScheme = colors) {
                Surface(Modifier.fillMaxSize(), color = colors.background) {
                    val current = login
                    key(current) {
                        journal?.let { j ->
                            Sprout(j, current, { next, deleted ->
                                if (sameSession(current, login)) switch(next, deleted)
                            }) { value -> if (sameSession(current, login) && journal === j) save(value) }
                        } ?: Text("Could not open your journal. Your saved data has not been replaced.", Modifier.safeDrawingPadding().padding(24.dp))
                    }
                }
            }
        }
    }
}

@Composable private fun Choices(title: String, items: List<String>, selected: String, pick: (String) -> Unit) {
    Text(title, style = MaterialTheme.typography.titleMedium)
    Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        items.forEach { FilterChip(it == selected, { pick(it) }, { Text(it) }) }
    }
}

@Composable private fun FinishBy(deadline: Long?, set: (Long?) -> Unit) {
    val ctx = LocalContext.current
    val zone = ZoneId.systemDefault()
    val label = deadline?.let { Instant.ofEpochSecond(it).atZone(zone).format(DateTimeFormatter.ofPattern("EEE HH:mm")) } ?: "Optional"
    Row {
        OutlinedButton(onClick = {
            val start = ZonedDateTime.now().plusMinutes(15)
            TimePickerDialog(ctx, { _, h, m ->
                val now = ZonedDateTime.now()
                val target = now.withHour(h).withMinute(m).withSecond(0).withNano(0)
                set((if (target > now) target else target.plusDays(1)).toEpochSecond())
            }, start.hour, start.minute, true).show()
        }) { Text("Finish by · $label") }
        if (deadline != null) TextButton(onClick = { set(null) }) { Text("Clear") }
    }
}

@Composable private fun Sprout(j: Journal, login: Login?, switch: (Login?, Boolean) -> Unit, save: (Journal) -> Unit) {
    val owner = login?.owner ?: "guest"
    var retry by remember { mutableIntStateOf(0) }
    var syncStatus by remember { mutableStateOf("") }
    var lastSynced by remember { mutableStateOf<Journal?>(null) }
    LaunchedEffect(j, retry) {
        if (login == null || j.active != null || j == lastSynced) return@LaunchedEffect
        delay(500)
        syncStatus = "Syncing…"
        try {
            val next = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) { AccountApi(login.host).sync(login, j) }
            lastSynced = next
            if (next != j) save(next)
            syncStatus = "Account updated"
        } catch (e: kotlinx.coroutines.CancellationException) { throw e }
        catch (e: ApiError) {
            if (e.code == 401 || e.code == 403) switch(null, false)
            else syncStatus = "Sync incomplete. Try again."
        } catch (_: Exception) { syncStatus = "Saved locally. Retry when connected." }
    }
    var tab by rememberSaveable { mutableStateOf("Today") }
    var deadline by rememberSaveable { mutableStateOf<Long?>(null) }
    var confirm by remember { mutableStateOf(false) }
    val today = LocalDate.now().toString()
    val p = if (today == j.checkIn) j.plan else j.plan.copy(energy = "Steady")
    fun plan(next: Plan) = save(j.copy(plan = next, checkIn = today))
    val health = rememberHealth(owner)
    val imported = remember(j.history, health.snapshot.workouts) { visibleReadings(j.history, health.snapshot.workouts, clock()) }
    val days = j.trainingDays(imported)
    val week = j.weekly(dates = days)
    val s = j.active
    Column(Modifier.safeDrawingPadding().padding(horizontal = 18.dp)) {
        Text("RepSprout", Modifier.padding(vertical = 12.dp), style = MaterialTheme.typography.headlineMedium)
        if (s == null) Choices("${j.stage(days.size)} · $week/${p.weekly} days in 7", listOf("Today", "Progress", "Coach", "Meals", "Profile"), tab) { tab = it }
        key(tab, s?.id) {
            Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                if (s != null) Workout(j, s, { save(j.copy(active = it)) }, {
                    save(j.finish(clock())); tab = "Progress"
                }, { confirm = true }) else when (tab) {
                    "Today" -> {
                        Card(colors = CardDefaults.cardColors(containerColor = navy, contentColor = Color.White)) {
                            Column(Modifier.fillMaxWidth().padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                Text("${if (p.recovery) "Gentle mobility" else p.goal} · ${p.minutes} min", style = MaterialTheme.typography.headlineSmall)
                                Text(p.moves().joinToString("  •  ").ifEmpty { "No moves match. Change your goal or exclusions in Profile." })
                                Button(onClick = { save(j.copy(active = Session(p, clock(), deadline))); deadline = null }, enabled = p.moves().isNotEmpty(), colors = ButtonDefaults.buttonColors(containerColor = coral, contentColor = navy)) { Text("Start workout") }
                            }
                        }
                        if (health.snapshot.totals.isNotEmpty()) {
                            Text("Today · Health Connect", style = MaterialTheme.typography.titleMedium)
                            Text(health.snapshot.totals.joinToString(" · "))
                        }
                        if (imported.isNotEmpty()) TextButton(onClick = { tab = "Progress" }) {
                            Text("${imported.size} shared workouts · Review progress")
                        }
                        FinishBy(deadline) { deadline = it }
                        Choices("How’s your energy?", listOf("Low", "Steady", "High"), p.energy) { plan(p.copy(energy = it)) }
                        Choices("Minutes available", listOf("10", "15", "20", "30", "45"), p.minutes.toString()) { plan(p.copy(minutes = it.toInt())) }
                        Choices("Focus", listOf("Strength", "Mobility", "Endurance"), p.goal) { plan(p.copy(goal = it)) }
                        Choices("Where?", listOf("Home", "Gym", "Outdoors"), p.place) { plan(p.copy(place = it)) }
                        Choices("Equipment", listOf("None", "Bands", "Dumbbells"), p.gear) { plan(p.copy(gear = it)) }
                        Text("Start with easy movement. Rest as needed. Stop if anything hurts.")
                    }
                    "Progress" -> {
                        Text("${days.size} training days · ${j.history.size + imported.size} workouts", style = MaterialTheme.typography.titleLarge)
                        LinearProgressIndicator({ (week.toFloat() / p.weekly).coerceAtMost(1f) }, Modifier.fillMaxWidth())
                        if (j.history.isEmpty() && imported.isEmpty()) Text("Log a set or connect Health Connect in Profile to see your progress.")
                        Goals(j, save)
                        if (imported.isNotEmpty()) Text("Health Connect · last 30 days", style = MaterialTheme.typography.titleMedium)
                        imported.forEach { row ->
                            val date = Instant.ofEpochSecond(row.end).atZone(ZoneId.systemDefault()).toLocalDate()
                            Text("$date · ${row.label} · ${duration(row.seconds)}\n${row.source}")
                        }
                        if (j.history.isNotEmpty()) Text("RepSprout workouts", style = MaterialTheme.typography.titleMedium)
                        j.history.forEach { past ->
                            val day = Instant.ofEpochSecond(past.finished!!).atZone(ZoneId.systemDefault()).toLocalDate()
                            Card { Column(Modifier.fillMaxWidth().padding(16.dp)) {
                                Text("${past.title} · $day · ${duration(past.elapsed)} · ${past.effort}", style = MaterialTheme.typography.titleMedium)
                                past.entries.forEach { Text("${it.move} · ${it.label(p.pounds)} ${it.note}") }
                            } }
                        }
                    }
                    "Coach" -> {
                        Text("On-device suggestions", style = MaterialTheme.typography.titleLarge)
                        Text(when {
                            week >= p.weekly -> "You met your weekly goal. Take time to recover."
                            j.history.firstOrNull()?.effort == "Hard" || p.energy == "Low" -> "Keep it light today. Try gentle mobility or take a rest day."
                            week == 0 -> "Try a short session. There’s no need to catch up on missed days."
                            else -> "You trained on ${week} days in the last week. Keep your next ${p.goal.lowercase()} session comfortable."
                        })
                        Button(onClick = { plan(p.copy(minutes = 10, energy = "Low")); tab = "Today" }) { Text("Preview 10 gentle minutes") }
                        ServerCoach(login)
                    }
                    "Meals" -> Meals(j, today, save)
                    else -> {
                        health.controls()
                        AccountControls(login, syncStatus, { lastSynced = null; retry++ }, switch)
                        Choices("Training days per week", (1..7).map { it.toString() }, p.weekly.toString()) { plan(p.copy(weekly = it.toInt())) }
                        Choices("Weights", listOf("kg", "lb"), if (p.pounds) "lb" else "kg") { plan(p.copy(pounds = it == "lb")) }
                        Choices("Experience", listOf("Beginner", "Experienced"), if (p.beginner) "Beginner" else "Experienced") { plan(p.copy(beginner = it == "Beginner")) }
                        Text("Exclude exercises", style = MaterialTheme.typography.titleMedium)
                        cues.keys.forEach { move -> Row(verticalAlignment = Alignment.CenterVertically) {
                            Checkbox(move in p.excluded, { plan(p.copy(excluded = if (it) p.excluded + move else p.excluded - move)) }); Text(move)
                        } }
                        if (login == null) {
                            Text("Guest workouts stay on this device. Erasing the journal won’t change Health Connect.")
                            OutlinedButton(onClick = { confirm = true }) { Text("Erase local journal") }
                        }
                    }
                }
            }
        }
    }
    if (confirm) AlertDialog(onDismissRequest = { confirm = false }, title = { Text(if (s == null) "Erase all history and preferences?" else "Discard this workout?") }, confirmButton = {
        TextButton(onClick = { save(if (s == null) Journal() else j.copy(active = null)); confirm = false; tab = "Today" }) { Text("Delete") }
    }, dismissButton = { TextButton(onClick = { confirm = false }) { Text("Cancel") } })
}

@Composable private fun Meals(j: Journal, day: String, save: (Journal) -> Unit) {
    var name by remember { mutableStateOf("") }; var kcal by remember { mutableStateOf("") }
    val meals = j.meals.filter { it.day == day }
    Text("Today · ${meals.sumOf { it.calories }} kcal logged")
    OutlinedTextField(name, { name = it.take(80) }, label = { Text("Meal") })
    OutlinedTextField(kcal, { kcal = it.filter(Char::isDigit).take(5) }, label = { Text("Calories") })
    Button(onClick = { save(j.copy(meals = listOf(Meal(name.trim(), kcal.toInt(), day)) + j.meals)); name = ""; kcal = "" }, enabled = name.isNotBlank() && kcal.toIntOrNull() != null) { Text("Add meal") }
    j.meals.forEach { Text("${it.day} · ${it.name} · ${it.calories} kcal") }
}

@Composable private fun Step(label: String, adjust: (Int) -> Unit) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
        OutlinedButton(onClick = { adjust(-1) }) { Text("−") }; Text(label); OutlinedButton(onClick = { adjust(1) }) { Text("+") }
    }
}

@Composable private fun Workout(j: Journal, s: Session, update: (Session) -> Unit, finish: () -> Unit, discard: () -> Unit) {
    var now by remember { mutableLongStateOf(clock()) }
    LaunchedEffect(s.since) { while (true) { now = clock(); delay(1000) } }
    val lb = s.plan.pounds
    val factor = if (lb) 2.20462262 else 1.0
    Text("${duration(s.left(now))} left · ${duration(s.time(now))} active · ${s.entries.size} sets", style = MaterialTheme.typography.titleMedium)
    if (s.windingDown(now)) Text("Time to wind down. Save what you did and cool down at your pace.")
    Row {
        OutlinedButton(onClick = { update(if (s.since == null) s.resume(clock()) else s.pause(clock())) }) { Text(if (s.since == null) "Resume" else "Pause") }
        Button(onClick = finish, enabled = s.entries.isNotEmpty()) { Text("Finish & save") }
    }
    when {
        s.since == null -> Text("Paused. Your sets are saved here.")
        s.rest(now) > 0 -> {
            Text("Rest · ${duration(s.rest(now))}", style = MaterialTheme.typography.headlineMedium)
            Text("Up next: ${s.current}")
            Row {
                OutlinedButton(onClick = { update(s.copy(restUntil = s.restUntil + 15)) }) { Text("+15 sec") }
                TextButton(onClick = { update(s.copy(restUntil = 0)) }) { Text("Skip rest") }
            }
        }
        else -> {
            Text(s.current, style = MaterialTheme.typography.headlineMedium)
            Text(cues.getValue(s.current))
            j.history.firstNotNullOfOrNull { past -> past.entries.lastOrNull { it.move == s.current } }?.let { Text("Last time: ${it.label(lb)}") }
            if (s.timed) Step("${s.seconds} seconds") { update(s.copy(seconds = (s.seconds + it * 5).coerceIn(5, 600))) }
            else {
                Step("${s.reps} reps") { update(s.copy(reps = (s.reps + it).coerceIn(1, 200))) }
                Step("%.1f %s".format(s.kg * factor, if (lb) "lb" else "kg")) { update(s.copy(kg = (s.kg + it * 0.5 / factor).coerceAtLeast(0.0))) }
            }
            Button(onClick = { update(s.log(clock())) }, modifier = Modifier.fillMaxWidth()) { Text("Log set") }
            OutlinedTextField(s.note, { update(s.copy(note = it.take(240))) }, label = { Text("Set notes") })
            Choices("Replace exercise", s.alternatives(), "") { update(s.swap(it)) }
        }
    }
    FinishBy(s.deadline) { update(s.copy(deadline = it)) }
    Choices("Workout Rescue · keep logged sets", listOf("10 min left", "15 min left", "20 min left", "No equipment", "Quiet", "Easier"), "") { update(s.rescue(it.substringBefore(" min"), clock())) }
    Text("Next rotation: ${s.moves.drop(s.index).plus(s.moves.take(s.index)).joinToString(" · ")}")
    Choices("How did it feel?", listOf("Easy", "Just right", "Hard"), s.effort) { update(s.copy(effort = it)) }
    s.entries.forEach { Text("${it.move} · ${it.label(lb)}") }
    TextButton(onClick = discard) { Text("Discard workout") }
}
