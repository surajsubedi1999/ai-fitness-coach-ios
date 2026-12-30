package com.surajsubedi.repsprout

import android.app.DatePickerDialog
import android.app.TimePickerDialog
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import java.time.*

@Composable private fun NumberField(label: String, value: String, change: (String) -> Unit) {
    OutlinedTextField(value, { if (it.length <= 5 && it.all { c -> c in '0'..'9' }) change(it) },
        Modifier.fillMaxWidth(), label = { Text(label) }, singleLine = true,
        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number))
}

private data class Template(val title: String, val type: String, val minutes: Int, val calories: Int = 0)
private val starts = listOf(Template("Full-body strength", "Strength", 50), Template("Zone 2 run", "Cardio", 35),
    Template("HIIT intervals", "HIIT", 24), Template("Mobility reset", "Mobility", 20))

@Composable internal fun WorkoutEditor(favorites: List<Session>, save: (Session) -> Unit) {
    var name by rememberSaveable { mutableStateOf("") }
    var type by rememberSaveable { mutableStateOf("Strength") }
    var minutes by rememberSaveable { mutableStateOf("45") }
    var kcal by rememberSaveable { mutableStateOf("0") }
    var favorite by rememberSaveable { mutableStateOf(false) }
    var end by rememberSaveable { mutableLongStateOf(Instant.now().epochSecond) }
    val context = LocalContext.current
    val date = Instant.ofEpochSecond(end).atZone(ZoneId.systemDefault())
    Panel {
        Text("Quick starts", style = MaterialTheme.typography.titleLarge)
        val templates = favorites.map { Template(it.title, it.category(), (it.elapsed / 60).toInt(), it.calories) }.distinctBy { it.title to it.type }
        (starts + templates).chunked(2).forEach { pair ->
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                pair.forEach { item ->
                    OutlinedButton({ name = item.title; type = item.type; minutes = item.minutes.toString(); kcal = item.calories.toString() }, Modifier.weight(1f)) {
                        Column { Text(item.title); Text("${item.minutes} min") }
                    }
                }
            }
        }
        TextButton({
            DatePickerDialog(context, { _, year, month, day ->
                TimePickerDialog(context, { _, h, m ->
                    end = LocalDate.of(year, month + 1, day).atTime(h, m).atZone(date.zone).toEpochSecond()
                }, date.hour, date.minute, true).show()
            }, date.year, date.monthValue - 1, date.dayOfMonth).apply { datePicker.maxDate = System.currentTimeMillis() }.show()
        }) { Text("Finished · ${date.toLocalDate()} ${date.toLocalTime().withSecond(0)}") }
        OutlinedTextField(name, { name = it.take(120) }, label = { Text("Name (optional)") })
        Choices("Type", listOf("Strength", "Cardio", "Yoga", "HIIT", "Mobility"), type) { type = it }
        Row(verticalAlignment = androidx.compose.ui.Alignment.CenterVertically) {
            Checkbox(favorite, { favorite = it }); Text("Save as repeatable template")
        }
        NumberField("Duration (5–240 min)", minutes) { minutes = it }
        NumberField("Calories (0–2000)", kcal) { kcal = it }
        val future = end > Instant.now().epochSecond
        if (future) Text("Choose a finish time in the past.")
        Action("Save", !future && minutes.toIntOrNull() in 5..240 && kcal.toIntOrNull() in 0..2000) {
            save(Session(Plan(goal = type), null, elapsed = minutes.toLong() * 60, finished = end,
                title = name.trim().ifBlank { type }, calories = kcal.toInt(), favorite = favorite, effort = "Summary"))
        }
    }
}

@Composable internal fun GoalEditor(save: (Target) -> Unit) {
    var title by rememberSaveable { mutableStateOf("") }
    var description by rememberSaveable { mutableStateOf("") }
    var type by rememberSaveable { mutableStateOf("Fitness") }
    var target by rememberSaveable { mutableStateOf("5") }
    var current by rememberSaveable { mutableStateOf("0") }
    var unit by rememberSaveable { mutableStateOf("workouts") }
    Panel {
        OutlinedTextField(title, { title = it.take(160) }, label = { Text("Title") })
        OutlinedTextField(description, { description = it }, label = { Text("Description") })
        Choices("Type", listOf("Fitness", "Weight Loss", "Endurance", "Nutrition"), type) { type = it }
        NumberField("Target", target) { target = it }; NumberField("Current", current) { current = it }
        OutlinedTextField(unit, { unit = it.take(40) }, label = { Text("Unit") })
        Text("Track for the next 7 days.")
        Action("Save", title.isNotBlank() && target.toIntOrNull() in 1..10000 && current.toIntOrNull() in 0..10000) {
            save(Target(title.trim(), target.toDouble(), unit = unit.trim().ifBlank { "units" }, current = current.toDouble(), type = type, description = description.trim()))
        }
    }
}

@Composable internal fun Nutrition(j: Journal, day: String, save: (Journal) -> Unit) {
    val meals = j.meals.filter { it.day == day }
    if (meals.isEmpty()) Text("Choose a meal or just enter its name.")
    else if (meals.none { it.calories > 0 }) Text("Meals today: ${meals.size} · Calories not recorded")
    else Text("Today · ${meals.sumOf { it.calories }} kcal logged")
    if (meals.any { it.protein + it.carbs + it.fat > 0 }) Text("Protein ${meals.sumOf { it.protein }} g · Carbs ${meals.sumOf { it.carbs }} g · Fat ${meals.sumOf { it.fat }} g")
    var name by rememberSaveable { mutableStateOf("") }
    var type by rememberSaveable { mutableStateOf("Lunch") }
    var kcal by rememberSaveable { mutableStateOf("") }
    var protein by rememberSaveable { mutableStateOf("0") }
    var carbs by rememberSaveable { mutableStateOf("0") }
    var fat by rememberSaveable { mutableStateOf("0") }
    val presets = listOf(Triple("Egg bowl", "Breakfast", listOf(420,32,28,18)), Triple("Chicken rice plate", "Lunch", listOf(640,48,72,16)),
        Triple("Salmon dinner", "Dinner", listOf(580,42,38,24)), Triple("Greek yogurt", "Snack", listOf(220,24,18,4)))
    Choices("Quick starts", presets.map { it.first }, name) { selected ->
        val (_, kind, values) = presets.first { it.first == selected }
        name = selected; type = kind; kcal = values[0].toString(); protein = values[1].toString(); carbs = values[2].toString(); fat = values[3].toString()
    }
    OutlinedTextField(name, { name = it.take(120) }, label = { Text("Meal") })
    Choices("Type", listOf("Breakfast", "Lunch", "Dinner", "Snack", "Other"), type) { type = it }
    More("Nutrition details (optional)") {
        NumberField("Calories", kcal) { kcal = it }; NumberField("Protein (g)", protein) { protein = it }
        NumberField("Carbs (g)", carbs) { carbs = it }; NumberField("Fat (g)", fat) { fat = it }
    }
    Action("Add meal", name.isNotBlank()) {
        val meal = Meal(name.trim(), kcal.toIntOrNull() ?: 0, day, type = type, protein = protein.toDoubleOrNull() ?: 0.0, carbs = carbs.toDoubleOrNull() ?: 0.0, fat = fat.toDoubleOrNull() ?: 0.0)
        save(j.copy(meals = listOf(meal) + j.meals)); name = ""; kcal = ""; protein = "0"; carbs = "0"; fat = "0"
    }
    j.meals.forEach { meal ->
        val energy = if (meal.calories > 0) " · ${meal.calories} kcal" else ""
        Text("${meal.day} · ${meal.type} · ${meal.name}$energy")
    }
}
