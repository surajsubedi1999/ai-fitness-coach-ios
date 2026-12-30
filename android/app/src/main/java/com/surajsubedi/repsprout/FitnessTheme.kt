package com.surajsubedi.repsprout

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.LocalDate
import java.time.temporal.WeekFields
import java.util.Locale

internal val navy = Color(0xff181b32)
internal val coral = Color(0xffff8066)
private val reward = Color(0xffffca92)
internal val tabs = listOf("Today", "Workout", "Coach", "Progress", "Profile")

@Composable internal fun fitnessColors(dark: Boolean) = if (dark) darkColorScheme(
    primary = Color(0xffb7bfff), onPrimary = navy, secondary = Color(0xffd1b3f6),
    background = Color(0xff10111b), surface = Color(0xff1c1d29), surfaceContainerHighest = Color(0xff292a3c),
    secondaryContainer = Color(0xff414777), onSecondaryContainer = Color.White
) else lightColorScheme(
    primary = Color(0xff3c4696), secondary = Color(0xff674497), background = Color(0xfff6f6fa),
    surface = Color.White, surfaceContainerHighest = Color.White, secondaryContainer = Color(0xffdfe2ff),
    onSecondaryContainer = navy, onSurface = navy, onBackground = navy
)

@Composable internal fun Panel(dark: Boolean = false, body: @Composable ColumnScope.() -> Unit) {
    val colors = MaterialTheme.colorScheme
    Surface(Modifier.fillMaxWidth(), shape = RoundedCornerShape(if (dark) 22.dp else 20.dp),
        color = if (dark) navy else colors.surface, contentColor = if (dark) Color.White else colors.onSurface,
        border = BorderStroke(1.dp, colors.onSurface.copy(alpha = .07f))) {
        Column(Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp), content = body)
    }
}

@Composable internal fun Action(label: String, enabled: Boolean = true, click: () -> Unit) {
    Button(click, Modifier.fillMaxWidth().heightIn(min = 50.dp), enabled = enabled,
        shape = RoundedCornerShape(14.dp), colors = ButtonDefaults.buttonColors(containerColor = coral, contentColor = navy)) {
        Text(label, fontWeight = FontWeight.SemiBold, fontSize = 17.sp)
    }
}

@Composable internal fun TabBar(current: String, select: (String) -> Unit) {
    Surface(color = MaterialTheme.colorScheme.surface) {
        Row(Modifier.fillMaxWidth().selectableGroup()) {
            tabs.forEach { name ->
                val selected = current == name
                val tint = if (selected) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant
                Column(Modifier.weight(1f).selectable(selected, role = Role.Tab) { select(name) }.padding(vertical = 8.dp),
                    horizontalAlignment = Alignment.CenterHorizontally) {
                    Canvas(Modifier.size(24.dp)) {
                        val u = size.width / 24
                        fun line(x:Int,y:Int,a:Int,b:Int) = drawLine(tint, Offset(x*u,y*u), Offset(a*u,b*u),2*u,StrokeCap.Round)
                        when (name) {
                            "Today" -> { line(2,11,12,3); line(12,3,22,11); line(5,10,5,21); line(5,21,19,21); line(19,21,19,10); line(12,21,12,15) }
                            "Workout" -> { line(2,12,22,12); line(4,8,4,16); line(7,5,7,19); line(17,5,17,19); line(20,8,20,16) }
                            "Coach" -> { line(10,5,12,12); line(12,12,19,14); line(19,14,12,16); line(12,16,10,23); line(10,23,8,16); line(8,16,1,14); line(1,14,8,12); line(8,12,10,5); line(18,2,18,8); line(15,5,21,5) }
                            "Progress" -> { line(3,4,3,21); line(3,21,22,21); line(6,15,11,10); line(11,10,15,13); line(15,13,21,6) }
                            else -> { drawCircle(tint, 10*u, style=Stroke(2*u)); drawCircle(tint, 3*u, Offset(12*u,9*u)); line(6,19,10,15); line(10,15,14,15); line(14,15,18,19) }
                        }
                    }
                    Text(name, color = tint, fontSize = 11.sp, fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal)
                }
            }
        }
    }
}

@Composable internal fun RecentActivity(j: Journal, imported: List<Reading>) {
    val stats = j.recent(imported, java.time.Instant.now().epochSecond)
    Panel {
        Text("Last 7 days", style = MaterialTheme.typography.titleLarge)
        if (stats.workouts == 0) Text("Start a workout from Today or connect Health Connect in Profile. No manual entry needed.")
        else {
            Text("Days active: ${stats.days} of 7")
            Text("Workouts: ${stats.workouts}")
            Text(if (stats.seconds < 60) "Workout time: Under 1 min" else "Workout time: ${stats.seconds / 60} min")
            Text("Two workouts on the same day count as one active day. Time excludes pauses in RepSprout.", style = MaterialTheme.typography.bodySmall)
            if (stats.imported > 0) Text("Included from Health Connect: ${stats.imported}")
        }
    }
}

@Composable internal fun GrowthPanel(j: Journal, dates: Set<LocalDate>, today: LocalDate) {
    var expanded by rememberSaveable { mutableStateOf(false) }
    val count = j.weekly(today, dates)
    val target = j.plan.weekly.coerceIn(1, 7)
    val total = dates.count { it <= today }
    val next = Journal.milestones.firstOrNull { it.first > total }
    Panel(true) {
        Row(Modifier.fillMaxWidth().clickable { expanded = !expanded }.heightIn(min = 48.dp), verticalAlignment = Alignment.CenterVertically) {
            Image(painterResource(R.drawable.sprout), null, Modifier.size(40.dp))
            Column(Modifier.weight(1f)) {
                Text(j.stage(total), fontWeight = FontWeight.Bold)
                Text("Last 7 days · $count of $target days", fontSize = 14.sp)
            }
            Text(if (expanded) "−" else "+", fontSize = 22.sp)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            repeat(target) { Box(Modifier.weight(1f).height(8.dp).background(if (it < count) reward else Color.White.copy(.24f), RoundedCornerShape(4.dp))) }
        }
        Text(when {
            count >= target -> "Weekly goal met. Take time to recharge."
            next == null -> "All milestones earned. Keep your own pace."
            else -> "${next.second} in ${next.first-total} more training ${if (next.first-total == 1) "day" else "days"}"
        }, color = reward)
        if (expanded) {
            Text("One leaf per training day, even for a short session. Rest days never reset your milestones.")
            Journal.milestones.forEach { (n, name) -> Text("${if (total >= n) "✓" else "○"}  $name · $n ${if (n == 1) "day" else "days"}") }
        }
    }
}

internal val Plan.displayTitle: String get() = when {
    recovery -> "Gentle mobility"
    goal == "Endurance" -> if (place == "Outdoors") "Walking intervals" else "Low-impact cardio"
    "Light band pull-aparts" in moves() -> "Strength with bands"
    "Light dumbbell curls" in moves() -> "Strength with dumbbells"
    else -> "Bodyweight strength"
}

@Composable internal fun Welcome(state: androidx.compose.runtime.MutableState<Journal?>, local: () -> Unit, switch: (Login?, Boolean) -> Unit) {
    var practice by state
    var leaving by remember { mutableStateOf(false) }
    val session = practice
    if (session != null) {
        androidx.activity.compose.BackHandler { leaving = true }
        Column(Modifier.fillMaxSize().safeDrawingPadding()) {
            Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("Practice · Cleared when you leave or quit", Modifier.weight(1f), fontSize = 13.sp)
                TextButton({ leaving = true }) { Text("Exit") }
            }
            Sprout(session, null, "System", {}, { _, _ -> }, practice = true) { practice = it }
        }
        if (leaving) AlertDialog(onDismissRequest = { leaving = false }, title = { Text("Leave practice and clear this session?") },
            confirmButton = { TextButton({ practice = null; leaving = false }) { Text("Leave practice") } },
            dismissButton = { TextButton({ leaving = false }) { Text("Cancel") } })
        return
    }
    Column(Modifier.fillMaxSize().safeDrawingPadding().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(22.dp)) {
        Text("RepSprout account", Modifier.align(Alignment.CenterHorizontally), fontWeight = FontWeight.SemiBold)
        Panel(true) {
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                Image(painterResource(R.drawable.sprout), null, Modifier.size(64.dp))
                Text("PERSONAL COACH", fontSize = 12.sp, letterSpacing = 1.6.sp, color = Color(0xffb7bfff), fontWeight = FontWeight.Bold)
            }
            Text("RepSprout", fontSize = 34.sp, fontWeight = FontWeight.Black)
            Text("Try a guided workout. We’ll show you each exercise and when to rest.")
        }
        Action("Try a workout without signing in") { practice = Journal() }
        Panel { AccountControls(null, "", {}, switch) }
        Panel {
            Text("Practice or save your progress", fontWeight = FontWeight.Bold)
            Text("Practice stays in memory until you leave or quit. Use a local journal to keep workouts on this device, or sign in to sync summaries, meals and goals.")
            OutlinedButton(local, Modifier.fillMaxWidth()) { Text("Use local journal") }
        }
    }
}

@Composable internal fun More(label: String, content: @Composable () -> Unit) {
    var expanded by androidx.compose.runtime.saveable.rememberSaveable(label) { mutableStateOf(false) }
    TextButton({ expanded = !expanded }, Modifier.fillMaxWidth()) {
        Text(label, Modifier.weight(1f)); Text(if (expanded) "Hide" else "Show")
    }
    if (expanded) content()
}

@Composable internal fun Energy(plan: Plan, update: (Plan) -> Unit) {
    Text("How’s your energy today?", fontWeight = FontWeight.SemiBold)
    Row(Modifier.fillMaxWidth().selectableGroup().background(MaterialTheme.colorScheme.surfaceVariant, RoundedCornerShape(12.dp)).padding(3.dp)) {
        listOf("Low", "Steady", "High").forEach { value ->
            val selected = value == plan.energy
            Box(Modifier.weight(1f).background(if (selected) MaterialTheme.colorScheme.surface else Color.Transparent, RoundedCornerShape(10.dp))
                .selectable(selected, role = Role.RadioButton) { update(plan.copy(energy = value)) }.heightIn(min = 44.dp), contentAlignment = Alignment.Center) {
                Text(value, fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal)
            }
        }
    }
}
