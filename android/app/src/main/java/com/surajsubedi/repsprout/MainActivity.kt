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
private val appearance = listOf("System", "Light", "Dark")
private val format = Json { encodeDefaults = true; ignoreUnknownKeys = true }

internal class PracticeState : androidx.lifecycle.ViewModel() {
    val session = mutableStateOf<Journal?>(null)
}

class MainActivity : ComponentActivity() {
    private val practice by lazy { androidx.lifecycle.ViewModelProvider(this)[PracticeState::class.java].session }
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
        practice.value?.let { j -> j.active?.let { practice.value = j.copy(active = it.pause(clock())) } }
        super.onStop()
    }
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        if (getSharedPreferences("training", MODE_PRIVATE).getBoolean("signedIn", false)) login = runCatching {
            vault.getString("session", null)?.let { format.decodeFromString<Login>(it) }?.takeIf {
                AccountApi.allowed(it.host) && (BuildConfig.API.isEmpty() || it.host == BuildConfig.API)
            }
        }.getOrNull()
        loadJournal()
        setContent {
            var theme by remember { mutableStateOf(store.getString("theme", "System") ?: "System") }
            val colors = fitnessColors(when(theme) { "Dark" -> true; "Light" -> false; else -> isSystemInDarkTheme() })
            MaterialTheme(colorScheme = colors) {
                Surface(Modifier.fillMaxSize(), color = colors.background) {
                    val current = login
                    key(current) {
                        journal?.let { j ->
                            var local by rememberSaveable { mutableStateOf(j.active != null) }
                            if (current == null && !local) {
                                Welcome(practice, { local = true }, { next, deleted ->
                                    if (login == null) switch(next, deleted)
                                })
                            } else Sprout(j, current, theme, { theme = it; store.edit().putString("theme", it).apply() }, { next, deleted ->
                                if (sameSession(current, login)) switch(next, deleted)
                            }) { value -> if (sameSession(current, login) && journal === j) save(value) }
                        } ?: Text("Could not open your journal. Your saved data has not been replaced.", Modifier.safeDrawingPadding().padding(24.dp))
                    }
                }
            }
        }
    }
}

@Composable internal fun Choices(title: String, items: List<String>, selected: String, pick: (String) -> Unit) {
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

@Composable internal fun Sprout(j: Journal, login: Login?, theme: String, setTheme: (String) -> Unit, switch: (Login?, Boolean) -> Unit, practice: Boolean = false, save: (Journal) -> Unit) {
    val owner = login?.owner ?: "guest"
    val prefs = LocalContext.current.getSharedPreferences("workout_tour", android.content.Context.MODE_PRIVATE)
    val tourKey = login?.let { "${it.host}:${it.user}" }
    var tour by rememberSaveable(tourKey) { mutableStateOf(tourKey != null && !prefs.getBoolean(tourKey, false)) }
    if (tour && j.active == null) WorkoutTour {
        if (tourKey != null) prefs.edit().putBoolean(tourKey, true).apply()
        tour = false
    }
    var retry by remember { mutableIntStateOf(0) }
    var syncStatus by remember { mutableStateOf("") }
    var lastSynced by remember { mutableStateOf<Journal?>(null) }
    androidx.lifecycle.compose.LifecycleEventEffect(androidx.lifecycle.Lifecycle.Event.ON_RESUME) {
        if (login != null && j.active == null) { lastSynced = null; retry++ }
    }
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
    var tooLate by remember(deadline) { mutableStateOf(false) }
    var confirm by remember { mutableStateOf(false) }
    val today = LocalDate.now().toString()
    val p = if (today == j.checkIn) j.plan else j.plan.copy(energy = "Steady")
    fun plan(next: Plan) = save(j.copy(plan = next, checkIn = today))
    val health = if (practice) HealthPanel(Snapshot()) {} else rememberHealth(owner)
    val imported = remember(j.history, health.snapshot.workouts) { visibleReadings(j.history, health.snapshot.workouts, clock()) }
    val days = j.trainingDays(imported)
    val week = j.weekly(dates = days)
    val weekLabel = if (week == 1) "1 training day" else "$week training days"
    val s = j.active
    var parent by rememberSaveable { mutableStateOf("Today") }
    val section = if (tab in tabs) tab else parent
    fun open(page: String) { parent = section; tab = page }
    fun start() {
        if (j.active != null || p.moves().isEmpty()) return
        val now = clock()
        if ((deadline ?: Long.MAX_VALUE) <= now + 120) { tooLate = true; return }
        save(j.copy(active = Session(p, now, deadline, title = p.displayTitle)))
        deadline = null
    }
    androidx.activity.compose.BackHandler(s == null && tab !in tabs) { tab = parent }
    Column(Modifier.fillMaxSize().safeDrawingPadding()) {
        key(tab, s?.id) {
            Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                if (s == null) {
                    if (tab !in tabs) TextButton(onClick = { tab = parent }) { Text("‹ $parent") }
                    val title = when (tab) {
                        "Workout" -> "Workouts"
                        "Preview" -> p.displayTitle
                        "Routine" -> "Your routine"
                        else -> tab
                    }
                    Text(title, style = MaterialTheme.typography.headlineLarge, fontWeight = androidx.compose.ui.text.font.FontWeight.Bold)
                }
                if (s != null) Workout(j, s, practice, { save(j.copy(active = it)) }, {
                    save(j.finish(clock(), confirmTime = true)); tab = if (practice) "Today" else "Progress"
                }, { confirm = true }) else when (tab) {
                    "Today" -> {
                        if (practice && j.history.isNotEmpty()) Text("Practice only — not saved")
                        Panel {
                            Text(p.displayTitle, style = MaterialTheme.typography.headlineMedium, fontWeight = androidx.compose.ui.text.font.FontWeight.Bold)
                            val equipment = when {
                                p.moves().any { it.contains("band", true) } -> "Bands"
                                p.moves().any { it.contains("dumbbell", true) } -> "Dumbbells"
                                else -> "No equipment"
                            }
                            Text("${p.minutes} min · ${p.place} · $equipment", color = MaterialTheme.colorScheme.onSurfaceVariant)
                            if (p.moves().isEmpty()) Text("No moves match your preferences. Change an exercise or take a rest day.")
                            else {
                                Text("Warm up for a minute, then start with ${p.moves().first().lowercase()}. We’ll track your time.")
                                if (deadline != null) FinishBy(deadline) { deadline = it }
                                Action("Start workout", click = ::start)
                                TextButton({ open("Preview") }) { Text("View workout") }
                            }
                            Energy(p, ::plan)
                            TextButton(onClick = { open("Routine") }) { Text("Adjust time or preferences") }
                        }
                        if (practice) return@Column
                        if (health.snapshot.totals.isNotEmpty()) {
                            Text("Today · Health Connect", style = MaterialTheme.typography.titleMedium)
                            Text(health.snapshot.totals.joinToString(" · "))
                        }
                        if (imported.any { Instant.ofEpochSecond(it.end).atZone(ZoneId.systemDefault()).toLocalDate() == LocalDate.now() }) {
                            Text("Health Connect already recorded activity today. No need to log it again.")
                        }
                        Text("Already finished?", style = MaterialTheme.typography.titleMedium)
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            OutlinedButton(onClick = { open("Add Workout") }) { Text("Log workout") }
                            OutlinedButton(onClick = { open("Meals") }) { Text("Log meal") }
                        }
                        GrowthPanel(j, days, LocalDate.now())
                    }
                    "Routine" -> Panel {
                        Text("What fits your day?", style = MaterialTheme.typography.titleLarge)
                        Choices("Goal", listOf("Strength", "Endurance", "Mobility"), p.goal) { plan(p.copy(goal = it)) }
                        Choices("Experience", listOf("Starting out", "Experienced"), if (p.beginner) "Starting out" else "Experienced") { plan(p.copy(beginner = it == "Starting out")) }
                        Choices("Location", listOf("Home", "Gym", "Outdoors"), p.place) { plan(p.copy(place = it)) }
                        Choices("Equipment", listOf("None", "Bands", "Dumbbells"), p.gear) { plan(p.copy(gear = it)) }
                        Step("${p.minutes} minutes") { plan(p.copy(minutes = (p.minutes + it * 5).coerceIn(5,60))) }
                        Energy(p, ::plan)
                        Step("${p.weekly} days a week") { plan(p.copy(weekly = (p.weekly + it).coerceIn(1,7))) }
                        if (p.moves().isEmpty()) Text("Include a move in Profile or change your goal to see a workout.")
                        Action("Show my workout", p.moves().isNotEmpty()) { tab = "Today" }
                    }
                    "Preview" -> Panel {
                        Text("Start with 1 minute of easy walking or marching.")
                        FinishBy(deadline) { deadline = it }
                        p.moves().forEachIndexed { index, move -> Text("${index + 1}.  $move") }
                        Text("Finish with 1 minute at an easy pace. Stop if anything hurts.")
                        if (tooLate) Text("Allow more than two minutes. Change or remove your finish time above.")
                        if (p.moves().isEmpty()) Text("No moves match. Change your goal or exclusions in Profile.")
                        Action("Start workout", p.moves().isNotEmpty(), ::start)
                    }
                    "Add Workout" -> WorkoutEditor(j.history.filter { it.favorite }) { session ->
                        save(j.copy(history = (j.history + session).sortedByDescending { it.finished }))
                        tab = "Workout"
                    }
                    "Add Goal" -> GoalEditor { goal -> save(j.copy(goals = j.goals + goal)); tab = "Progress" }
                    "Workout", "Progress" -> {
                        RecentActivity(j, imported)
                        if (tab == "Progress") {
                            More("Automatic tracking") { Panel { health.controls() } }
                            More("Milestones") { GrowthPanel(j, days, LocalDate.now()) }
                            Action("Add Goal") { open("Add Goal") }
                            Panel { Goals(j, save) }
                        } else {
                            Action("Log a finished workout") { open("Add Workout") }
                            TextButton({ tab = "Today" }) { Text("Start a guided workout from Today") }
                        }
                        Text("Workout Log", style = MaterialTheme.typography.titleLarge)
                        val count = j.history.size + imported.size
                        Text("${days.size} training ${if (days.size == 1) "day" else "days"} · $count ${if (count == 1) "workout" else "workouts"}")
                        if (count == 0) Text("Finished workouts will appear here.")
                        if (imported.isNotEmpty()) Text("Health Connect · last 30 days", style = MaterialTheme.typography.titleMedium)
                        imported.forEach { row ->
                            val date = Instant.ofEpochSecond(row.end).atZone(ZoneId.systemDefault()).toLocalDate()
                            Text("$date · ${row.label} · ${duration(row.seconds)}\n${row.source}")
                        }
                        if (j.history.isNotEmpty()) Text("RepSprout workouts", style = MaterialTheme.typography.titleMedium)
                        j.history.forEach { past ->
                            val day = Instant.ofEpochSecond(past.finished ?: return@forEach).atZone(ZoneId.systemDefault()).toLocalDate()
                            Card { Column(Modifier.fillMaxWidth().padding(16.dp)) {
                                Text("${past.title} · $day · ${duration(past.elapsed)} · ${past.effort}", style = MaterialTheme.typography.titleMedium)
                                past.entries.forEach { Text("${it.move} · ${it.label(p.pounds)} ${it.note}") }
                            } }
                        }
                    }
                    "Coach" -> {
                        Panel {
                            Text("Fitness Coach", style = MaterialTheme.typography.titleLarge)
                            Text("On-device suggestions", color = MaterialTheme.colorScheme.primary)
                            Text(when {
                            week >= p.weekly -> "You met your weekly goal. Take time to recover."
                            j.history.firstOrNull()?.effort == "Hard" || p.energy == "Low" -> "Keep it light today. Try gentle mobility or take a rest day."
                            week == 0 -> "Try a short session. There’s no need to catch up on missed days."
                            else -> "You logged $weekLabel in the last week. Keep your next ${p.goal.lowercase()} session comfortable."
                        })
                            Action("Preview 10 gentle minutes") { plan(p.copy(minutes = 10, energy = "Low")); tab = "Today" }
                        }
                        if (login == null) Panel {
                            Text("Sign in for Coach chat, generated workouts, the exercise library and badges.")
                            Action("Open Profile") { tab = "Profile" }
                        } else CoachPanel(login, p)
                    }
                    "Meals" -> Panel { Meals(j, today, save) }
                    else -> {
                        TextButton({ tour = true }) { Text("Try the guided practice") }
                        Panel { AccountControls(login, syncStatus, { lastSynced = null; retry++ }, switch) }
                        Panel {
                            Choices("Appearance", appearance, theme, setTheme)
                            TextButton(onClick = { open("Meals") }) { Text("Meals and nutrition") }
                        }
                        Panel { health.controls() }
                        val browser = androidx.compose.ui.platform.LocalUriHandler.current
                        var linkError by remember { mutableStateOf(false) }
                        for ((label, url) in listOf("Privacy policy" to BuildConfig.FITNESS_PRIVACY_URL, "Support" to BuildConfig.FITNESS_SUPPORT_URL)) {
                            if (url.isNotBlank()) TextButton(onClick = {
                                linkError = runCatching { browser.openUri(url) }.isFailure
                            }) { Text(label) }
                        }
                        if (linkError) Text("Couldn’t open the link. Check that a browser is installed.")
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
        if (s == null && !practice) TabBar(section) { tab = it }
    }
    if (confirm) AlertDialog(onDismissRequest = { confirm = false }, title = { Text(if (s == null) "Erase all history and preferences?" else "Discard this workout?") }, confirmButton = {
        TextButton(onClick = { save(if (s == null) Journal() else j.copy(active = null)); confirm = false; tab = "Today" }) { Text("Delete") }
    }, dismissButton = { TextButton(onClick = { confirm = false }) { Text("Cancel") } })
}

@Composable private fun Meals(j: Journal, day: String, save: (Journal) -> Unit) {
    Nutrition(j, day, save)
}

@Composable private fun Step(label: String, adjust: (Int) -> Unit) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
        OutlinedButton(onClick = { adjust(-1) }) { Text("−") }; Text(label); OutlinedButton(onClick = { adjust(1) }) { Text("+") }
    }
}

@Composable private fun Workout(j: Journal, s: Session, practice: Boolean, update: (Session) -> Unit, finish: () -> Unit, discard: () -> Unit) {
    var now by remember { mutableLongStateOf(clock()) }
    LaunchedEffect(s.since) { while (true) { now = clock(); delay(1000) } }
    val lb = s.plan.pounds
    val factor = if (lb) 2.20462262 else 1.0
    Panel(true) {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
            Text(duration(s.time(now)), style = MaterialTheme.typography.headlineLarge, fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace)
            OutlinedButton(onClick = { update(if (s.since == null) s.resume(clock()) else s.pause(clock())) }) {
                Text(if (s.since == null) "Resume" else "Pause", color = Color.White)
            }
        }
        LinearProgressIndicator(progress = { s.time(now).toFloat() / (s.time(now) + s.left(now)).coerceAtLeast(1L) },
            modifier = Modifier.fillMaxWidth(), color = if (s.since == null || s.rest(now) > 0) Color(0xffb7bfff) else coral,
            trackColor = Color.White.copy(alpha = .24f))
        Text("${duration(s.left(now))} left · ${s.entries.size} sets", style = MaterialTheme.typography.titleMedium)
        if (s.windingDown(now)) Text("Time to wind down. Save what you did and cool down at your pace.")
    }
    var confirmTime by remember { mutableStateOf(false) }
    val ready = s.entries.isNotEmpty() || s.time(now) >= 60
    Button(onClick = { if (practice && s.entries.isNotEmpty()) finish() else confirmTime = true }, enabled = ready) {
        Text(if (practice) "Finish practice" else "Finish workout")
    }
    if (!ready) Text("After one minute you can finish with just your time. Recording sets is optional.")
    if (confirmTime) AlertDialog(onDismissRequest = { confirmTime = false }, title = { Text(if (s.entries.isEmpty()) "Finish with time only?" else "Finish workout?") },
        text = { Text(when {
            practice -> "Practice only — not saved"
            s.entries.isEmpty() -> "Record ${duration(s.time(now))} without adding sets?"
            else -> "${duration(s.time(now))} · ${s.entries.size} sets recorded"
        }) },
        confirmButton = { TextButton(onClick = finish) { Text(if (practice) "Finish practice" else "Finish and save") } },
        dismissButton = { TextButton({ confirmTime = false }) { Text("Cancel") } })
    when {
        s.since == null -> Text(if (practice) "Paused. Practice only — not saved" else "Paused. Your sets are saved here.")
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
            if (s.moves.size > 1 && !s.windingDown(now)) {
                if (s.note.isBlank() && s.kg == 0.0) {
                    Action("Next exercise") { update(s.copy(index = (s.index + 1) % s.moves.size)) }
                } else Text("Log this set or clear its weight and note before moving on.")
            }
            androidx.compose.runtime.key(s.entries.size, s.current) {
                More("Record a set") {
                    j.history.firstNotNullOfOrNull { past -> past.entries.lastOrNull { it.move == s.current } }?.let { Text("Last time: ${it.label(lb)}") }
                    if (s.timed) Step("${s.seconds} seconds") { update(s.copy(seconds = (s.seconds + it * 5).coerceIn(5, 600))) }
                    else Step("${s.reps} reps") { update(s.copy(reps = (s.reps + it).coerceIn(1, 200))) }
                    if (!s.timed) Step("%.1f %s".format(s.kg * factor, if (lb) "lb" else "kg")) { update(s.copy(kg = (s.kg + it * 0.5 / factor).coerceAtLeast(0.0))) }
                    OutlinedTextField(s.note, { update(s.copy(note = it.take(240))) }, label = { Text("Set notes") })
                    Action("Log set") { update(s.log(clock())) }
                }
            }
            More("Replace exercise") { Choices("Choose a movement", s.alternatives(), "") { update(s.swap(it)) } }
        }
    }
    More("Adjust workout") {
        FinishBy(s.deadline) { update(s.copy(deadline = it)) }
        Choices("Workout Rescue · keep logged sets", listOf("10 min left", "15 min left", "20 min left", "No equipment", "Quiet", "Easier"), "") { update(s.rescue(it.substringBefore(" min"), clock())) }
        Text("Exercise order: ${s.moves.drop(s.index).plus(s.moves.take(s.index)).joinToString(" · ")}")
        Choices("How did it feel?", listOf("Easy", "Just right", "Hard"), s.effort) { update(s.copy(effort = it)) }
    }
    s.entries.forEach { Text("${it.move} · ${it.label(lb)}") }
    TextButton(onClick = discard) { Text("Discard workout") }
}
