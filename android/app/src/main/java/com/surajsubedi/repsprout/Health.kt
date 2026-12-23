package com.surajsubedi.repsprout

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.*
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import kotlinx.coroutines.*
import java.time.*
import kotlin.math.roundToInt

private const val disclosure = "Choose what to share. Steps, distance, active energy and exercise time appear in Today. Completed workouts from the last 30 days count toward training days. Average heart rate and sleep are optional. These readings stay in memory on this device. RepSprout never writes to Health Connect or sends readings to your account or Coach. Disconnect to clear the view. Manage permissions in Health Connect to revoke access."

class HealthPrivacyActivity : ComponentActivity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        setContent { MaterialTheme { Surface(Modifier.fillMaxSize()) {
            Column(Modifier.safeDrawingPadding().padding(24.dp).verticalScroll(rememberScrollState())) {
                Text("RepSprout and Health Connect", style = MaterialTheme.typography.headlineMedium)
                Text(disclosure, Modifier.padding(vertical = 16.dp))
                Text("Account sync is separate. If you sign in, workouts logged in RepSprout, meals and goals sync with your server. Chat sends your message and uses saved account history only when you choose to send.")
                Button(onClick = { finish() }) { Text("Done") }
            }
        } } }
    }
}

private val metrics = mapOf(
    HealthPermission.getReadPermission(StepsRecord::class) to StepsRecord.COUNT_TOTAL,
    HealthPermission.getReadPermission(DistanceRecord::class) to DistanceRecord.DISTANCE_TOTAL,
    HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class) to ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL,
    HealthPermission.getReadPermission(ExerciseSessionRecord::class) to ExerciseSessionRecord.EXERCISE_DURATION_TOTAL,
    HealthPermission.getReadPermission(HeartRateRecord::class) to HeartRateRecord.BPM_AVG,
    HealthPermission.getReadPermission(SleepSessionRecord::class) to SleepSessionRecord.SLEEP_DURATION_TOTAL
)

internal fun ExerciseSessionRecord.reading(): Reading {
    val (kind, label) = when (exerciseType) {
        ExerciseSessionRecord.EXERCISE_TYPE_RUNNING, ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL -> "Cardio" to "Run"
        ExerciseSessionRecord.EXERCISE_TYPE_WALKING -> "Cardio" to "Walk"
        ExerciseSessionRecord.EXERCISE_TYPE_BIKING, ExerciseSessionRecord.EXERCISE_TYPE_BIKING_STATIONARY -> "Cardio" to "Cycling"
        ExerciseSessionRecord.EXERCISE_TYPE_HIKING -> "Cardio" to "Hike"
        ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_POOL, ExerciseSessionRecord.EXERCISE_TYPE_SWIMMING_OPEN_WATER -> "Cardio" to "Swim"
        ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING, ExerciseSessionRecord.EXERCISE_TYPE_WEIGHTLIFTING -> "Strength" to "Strength training"
        ExerciseSessionRecord.EXERCISE_TYPE_STRETCHING -> "Mobility" to "Stretching"
        ExerciseSessionRecord.EXERCISE_TYPE_HIGH_INTENSITY_INTERVAL_TRAINING -> "HIIT" to "Intervals"
        ExerciseSessionRecord.EXERCISE_TYPE_YOGA -> "Yoga" to "Yoga"
        else -> exerciseType.toString() to (title ?: "Workout")
    }
    return Reading(metadata.id, endTime.epochSecond, Duration.between(startTime, endTime).seconds,
        kind, metadata.dataOrigin.packageName, label)
}

internal suspend fun readHealth(client: HealthConnectClient, now: Instant): Snapshot {
    val grants = client.permissionController.getGrantedPermissions().intersect(metrics.keys)
    if (grants.isEmpty()) return Snapshot(status = "Access is off. You can still log workouts manually.")
    val zone = ZoneId.systemDefault()
    val start = now.atZone(zone).toLocalDate().atStartOfDay(zone).toInstant()
    val totals = mutableListOf<String>()
    val workouts = mutableListOf<Reading>()
    var partial = false
    try {
        val result = client.aggregate(AggregateRequest(metrics.filterKeys { it in grants }.values.toSet(), TimeRangeFilter.between(start, now)))
        result[StepsRecord.COUNT_TOTAL]?.let { totals.add("$it steps") }
        result[DistanceRecord.DISTANCE_TOTAL]?.let { totals.add("${it.inMeters.roundToInt()} m") }
        result[ActiveCaloriesBurnedRecord.ACTIVE_CALORIES_TOTAL]?.let { totals.add("${it.inKilocalories.roundToInt()} active kcal") }
        result[ExerciseSessionRecord.EXERCISE_DURATION_TOTAL]?.let { totals.add("${it.toMinutes()} min exercise") }
        result[HeartRateRecord.BPM_AVG]?.let { totals.add("$it bpm average") }
        result[SleepSessionRecord.SLEEP_DURATION_TOTAL]?.let { totals.add("${it.toMinutes()} min asleep since midnight") }
    } catch (e: CancellationException) { throw e } catch (_: Exception) { partial = true }
    if (HealthPermission.getReadPermission(ExerciseSessionRecord::class) in grants) {
        var token: String? = null
        do {
            val page = client.readRecords(ReadRecordsRequest(ExerciseSessionRecord::class,
                timeRangeFilter = TimeRangeFilter.between(now.minus(Duration.ofDays(30)), now), pageToken = token))
            workouts.addAll(page.records.filter { it.endTime <= now }.map { it.reading() })
            token = page.pageToken
        } while (token != null)
    }
    return Snapshot(workouts, totals, when {
        partial -> "Some totals are unavailable. Check Health Connect access."
        grants.size < metrics.size -> "Only selected data types are shared."
        workouts.isEmpty() -> "No shared workouts in the last 30 days. Check your watch app’s sync settings."
        else -> "Updated ${now.atZone(zone).toLocalTime().withNano(0)}"
    })
}

class HealthPanel(val snapshot: Snapshot, val controls: @Composable () -> Unit)

@Composable fun rememberHealth(owner: String): HealthPanel {
    val context = LocalContext.current
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val prefs = remember { context.getSharedPreferences("training", 0) }
    var connected by remember(owner) { mutableStateOf(prefs.getString("healthOwner", null) == owner) }
    var data by remember(owner) { mutableStateOf(Snapshot()) }
    var refresh by remember { mutableIntStateOf(0) }
    var status by remember { mutableIntStateOf(HealthConnectClient.SDK_UNAVAILABLE) }
    fun change(value: Boolean) {
        data = Snapshot()
        connected = value
        prefs.edit().putString("healthOwner", if (value) owner else null).apply()
        refresh++
    }
    val launcher = rememberLauncherForActivityResult(PermissionController.createRequestPermissionResultContract()) { response ->
        change(response.any { it in metrics })
        if (!connected) data = Snapshot(status = "Access not granted. Manual tracking is still available.")
    }
    LaunchedEffect(owner, refresh, lifecycle) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            try {
                status = HealthConnectClient.getSdkStatus(context)
                if (!connected || status != HealthConnectClient.SDK_AVAILABLE) return@repeatOnLifecycle
                while (isActive) {
                    val update = try { readHealth(HealthConnectClient.getOrCreate(context), Instant.now()) }
                    catch (e: CancellationException) { throw e }
                    catch (_: Exception) { Snapshot(status = "Couldn’t refresh. Unlock your phone or check Health Connect access.") }
                    ensureActive()
                    if (prefs.getString("healthOwner", null) != owner) break
                    data = update
                    delay(300_000)
                }
            } finally { if (connected) data = Snapshot() }
        }
    }
    return HealthPanel(if (connected) data else Snapshot(status = data.status)) {
        Text("Health Connect", style = MaterialTheme.typography.titleLarge)
        Text(disclosure)
        if (data.status.isNotEmpty()) Text(data.status)
        when (status) {
            HealthConnectClient.SDK_AVAILABLE -> {
                Button(onClick = {
                    try { launcher.launch(metrics.keys.toSet()) }
                    catch (_: Exception) { data = Snapshot(status = "Open Health Connect to manage access.") }
                }) { Text(if (connected) "Review sharing" else "Connect Health Connect") }
                TextButton(onClick = {
                    try { context.startActivity(Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS)) }
                    catch (_: Exception) { data = Snapshot(status = "Open Health Connect in Android Settings.") }
                }) { Text("Manage permissions") }
            }
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> Text("Install or update Google Health Connect, then return here.")
            else -> Text("Health Connect isn’t available on this device. Manual workouts still work.")
        }
        if (connected) Row {
            OutlinedButton(onClick = { refresh++ }) { Text("Refresh") }
            TextButton(onClick = { change(false) }) { Text("Disconnect") }
        }
    }
}
