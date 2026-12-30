package com.surajsubedi.repsprout

import java.time.*
import kotlin.math.abs

// Deliberately not serializable. Imported records never enter Journal or network payloads.
data class Reading(val id: String, val end: Long, val seconds: Long, val kind: String, val source: String, val label: String)
data class Snapshot(val workouts: List<Reading> = emptyList(), val totals: List<String> = emptyList(), val status: String = "")

fun visibleReadings(local: List<Session>, incoming: List<Reading>, now: Long): List<Reading> {
    val known = local.mapNotNull { s -> s.finished?.let { Reading(s.id, it, s.elapsed, s.category(), "local", "") } }.toMutableList()
    val ids = known.map { it.id }.toMutableSet()
    return incoming.sortedWith(compareByDescending<Reading> { it.end }.thenBy { it.id }).filter { item ->
        if (item.seconds <= 0 || item.end > now || !ids.add(item.id)) return@filter false
        val tolerance = minOf(120.0, item.seconds * .15)
        val duplicate = known.any { other ->
            other.kind == item.kind && other.source != item.source &&
                abs(other.end - item.end) <= tolerance && abs(other.seconds - item.seconds) <= maxOf(30.0, tolerance)
        }
        if (!duplicate) known.add(item)
        !duplicate
    }
}

data class ActivitySummary(val days: Int, val workouts: Int, val seconds: Long, val imported: Int)

fun Journal.recent(imports: List<Reading>, now: Long, zone: ZoneId = ZoneId.systemDefault()): ActivitySummary {
    val start = Instant.ofEpochSecond(now).atZone(zone).toLocalDate().minusDays(6).atStartOfDay(zone).toEpochSecond()
    val local = history.filter { it.finished != null && it.finished in start..now }
    val shared = imports.filter { it.end in start..now }
    val dates = (local.mapNotNull { it.finished } + shared.map { it.end }).map { Instant.ofEpochSecond(it).atZone(zone).toLocalDate() }
    return ActivitySummary(dates.distinct().size, dates.size, local.sumOf { it.elapsed } + shared.sumOf { it.seconds }, shared.size)
}

fun Session.category() = when {
    plan.recovery -> "Mobility"
    plan.goal == "Endurance" -> "Cardio"
    else -> plan.goal
}

fun Journal.trainingDays(imports: List<Reading>, zone: ZoneId = ZoneId.systemDefault()) =
    days(zone) + imports.map { Instant.ofEpochSecond(it.end).atZone(zone).toLocalDate() }
