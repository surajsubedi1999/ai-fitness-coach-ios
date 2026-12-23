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

fun Session.category() = when {
    plan.recovery -> "Mobility"
    plan.goal == "Endurance" -> "Cardio"
    else -> plan.goal
}

fun Journal.trainingDays(imports: List<Reading>, zone: ZoneId = ZoneId.systemDefault()) =
    days(zone) + imports.map { Instant.ofEpochSecond(it.end).atZone(zone).toLocalDate() }
