package com.surajsubedi.repsprout

import kotlinx.serialization.Serializable
import java.time.*
import java.util.UUID

val cues = linkedMapOf(
    "Comfortable squats" to "Sit back to a comfortable depth. Stand up slowly.",
    "Shoulder blade squeezes" to "Relax your shoulders and gently bring your shoulder blades together.",
    "Calf raises" to "Hold stable support. Lift your heels, then lower slowly.",
    "Wall push-ups" to "Place hands on a stable wall. Bend your elbows, then press away.",
    "Light band pull-aparts" to "Hold a light band at chest height. Open your arms slowly and ease back.",
    "Light dumbbell curls" to "Keep elbows close and lower the weights slowly.",
    "Shoulder circles" to "Relax your neck and roll your shoulders gently.",
    "Standing arm reaches" to "Reach forward one arm at a time within a comfortable range.",
    "Ankle circles" to "Sit or hold a stable support. Circle one ankle, then switch.",
    "Side steps" to "Step sideways, bring your feet together and reverse.",
    "March in place" to "Stand tall and alternate lifting each foot slightly.",
    "Easy walk" to "Walk on level ground at a conversational pace."
)
private val gentle = listOf("Shoulder circles", "Standing arm reaches", "Ankle circles")
private val body = listOf("Comfortable squats", "Shoulder blade squeezes", "Calf raises")

@Serializable data class Plan(
    val goal: String = "Strength", val place: String = "Home", val gear: String = "None",
    val energy: String = "Steady", val minutes: Int = 15, val weekly: Int = 3,
    val beginner: Boolean = true, val excluded: Set<String> = emptySet(), val pounds: Boolean = false
) {
    val recovery get() = energy == "Low" || goal == "Mobility"
    fun moves(): List<String> {
        val choices = when {
            recovery -> gentle
            goal == "Endurance" -> if (place == "Outdoors") listOf("Easy walk") else listOf("March in place", "Side steps")
            else -> body + listOfNotNull(if (place == "Outdoors") null else "Wall push-ups", when (gear) {
                "Bands" -> "Light band pull-aparts"
                "Dumbbells" -> "Light dumbbell curls"
                else -> null
            })
        }
        return choices - excluded
    }
}

@Serializable data class Entry(val move: String, val amount: Int, val timed: Boolean, val kg: Double, val note: String) {
    fun label(lb: Boolean): String {
        val load = if (kg == 0.0) "" else " · %.1f %s".format(if (lb) kg * 2.20462262 else kg, if (lb) "lb" else "kg")
        return if (timed) "$amount sec" else "$amount reps$load"
    }
}

@Serializable data class Session(
    val plan: Plan, val since: Long?, val deadline: Long? = null,
    val id: String = UUID.randomUUID().toString(), val elapsed: Long = 0, val restUntil: Long = 0,
    val budget: Long = plan.minutes * 60L, val moves: List<String> = plan.moves(), val index: Int = 0,
    val entries: List<Entry> = emptyList(), val reps: Int = 8, val seconds: Int = if (plan.beginner) 20 else 30,
    val kg: Double = 0.0, val note: String = "", val effort: String = "Not rated", val finished: Long? = null,
    val synced: Boolean = false, val title: String = plan.goal,
    val calories: Int = 0, val favorite: Boolean = false
) {
    val current get() = moves[index]
    val timed get() = plan.goal != "Strength" || current in gentle
    val amount get() = if (timed) seconds else reps
    fun time(now: Long) = elapsed + (since?.let { (now - it).coerceAtLeast(0) } ?: 0)
    fun rest(now: Long) = (restUntil - time(now)).coerceAtLeast(0)
    fun left(now: Long) = minOf(budget - time(now), deadline?.minus(now) ?: Long.MAX_VALUE).coerceAtLeast(0)
    fun windingDown(now: Long) = left(now) <= 60 + rest(now) + (if (timed) seconds else 0)
    fun pause(now: Long) = copy(elapsed = time(now), since = null)
    fun resume(now: Long) = if (since == null && finished == null) copy(since = now) else this
    fun log(now: Long): Session {
        if (since == null || rest(now) > 0 || finished != null) return this
        val entry = Entry(current, amount, timed, if (timed) 0.0 else kg, note)
        return copy(entries = entries + entry, restUntil = time(now) + 30, index = (index + 1) % moves.size, kg = 0.0, note = "")
    }
    fun rescue(mode: String, now: Long): Session {
        mode.toIntOrNull()?.let { if (it in listOf(10,15,20)) return copy(budget = time(now) + it * 60) }
        val easier = mode == "Quiet" || mode == "Easier"
        val choices = (if (easier) gentle else body) - plan.excluded
        if (choices.isEmpty()) return this
        return copy(moves = choices, index = 0, kg = 0.0, note = "", seconds = if (easier) 20 else seconds)
    }
    fun alternatives() = (body + gentle).filter { it !in plan.excluded && it != current }
    fun swap(move: String) = if (move !in alternatives()) this else copy(
        moves = moves.mapIndexed { i, old -> if (i == index) move else old }, kg = 0.0, note = "")
}

@Serializable data class Meal(val name: String, val calories: Int, val day: String,
    val id: String = UUID.randomUUID().toString(), val synced: Boolean = false,
    val type: String = "Other", val protein: Double = 0.0, val carbs: Double = 0.0, val fat: Double = 0.0)
@Serializable data class Target(val title: String, val value: Double, val id: String = UUID.randomUUID().toString(),
    val start: Long = Instant.now().epochSecond, val synced: Boolean = false, val unit: String = "workouts",
    val current: Double = 0.0, val end: Long = start + 604800L, val complete: Boolean = false,
    val edited: Boolean = false, val type: String = "Fitness", val description: String = "")
@Serializable data class Journal(
    val plan: Plan = Plan(), val active: Session? = null, val history: List<Session> = emptyList(),
    val meals: List<Meal> = emptyList(), val checkIn: String = "", val goals: List<Target> = emptyList()
) {
    fun finish(now: Long, confirmTime: Boolean = false): Journal {
        val saved = active?.takeIf { it.entries.isNotEmpty() || (confirmTime && it.time(now) >= 60) }
            ?.pause(now)?.copy(finished = now) ?: return this
        return copy(active = null, history = listOf(saved) + history.filterNot { it.id == saved.id })
    }
    fun days(zone: ZoneId = ZoneId.systemDefault()) = history.mapNotNull { it.finished }.map { Instant.ofEpochSecond(it).atZone(zone).toLocalDate() }.toSet()
    fun weekly(today: LocalDate = LocalDate.now(), dates: Set<LocalDate> = days()) = dates.count { !it.isAfter(today) && it.isAfter(today.minusDays(7)) }
    fun stage(count: Int = days().size) = milestones.lastOrNull { it.first <= count }?.second ?: "Plant your first seed"
    companion object {
        val milestones = listOf(1 to "First sprout", 3 to "Taking root", 7 to "New leaves", 14 to "Growing strong", 30 to "In bloom")
    }
}
