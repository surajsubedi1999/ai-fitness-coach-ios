package com.surajsubedi.repsprout

import java.net.HttpURLConnection
import java.net.URL
import java.time.*
import org.json.JSONObject
import kotlinx.serialization.Serializable

// Reauthentication can return the same account and token. Only the initiating login owns its callbacks.
internal fun sameSession(started: Login?, current: Login?) = started === current

@Serializable class Login(val user: Long, val name: String, val token: String, val host: String) {
    val owner get() = "$host:$user:$name"
}
class ApiError(val code: Int) : Exception()

// Call on IO only. Construct all paths locally: never forward a token to a pagination or redirect URL.
class AccountApi(private val root: String) {
    companion object {
        private const val emulator = "http://10.0.2.2:8000/api/"
        val defaultRoot: String get() = BuildConfig.API.ifEmpty {
            if (BuildConfig.DEBUG && android.os.Build.HARDWARE in setOf("ranchu", "goldfish")) emulator else ""
        }
        fun allowed(url: String) = validRoot(url) || (url == emulator && defaultRoot == emulator)
        fun validRoot(url: String) = runCatching {
            val uri = java.net.URI(url)
            uri.scheme == "https" && !uri.host.isNullOrBlank() && uri.rawUserInfo == null &&
                uri.rawQuery == null && uri.rawFragment == null && uri.rawPath == "/api/" &&
                (uri.port == -1 || uri.port in 1..65535)
        }.getOrDefault(false)
    }
    init { require(allowed(root) || (BuildConfig.DEBUG && root.matches(Regex("http://127[.]0[.]0[.]1:[0-9]+/api/")))) }
    private fun request(path: String, login: Login? = null, payload: JSONObject? = null,
                        method: String = if (payload == null) "GET" else "POST"): JSONObject {
        require(login == null || login.host == root)
        val connection = URL(root + path).openConnection() as HttpURLConnection
        return try {
            connection.instanceFollowRedirects = false
            connection.useCaches = false
            connection.connectTimeout = 8000
            connection.readTimeout = if (path.startsWith("coach") || path == "workout-plans/generate/") 60000 else 15000
            connection.requestMethod = method
            connection.setRequestProperty("Accept", "application/json")
            login?.let { connection.setRequestProperty("Authorization", "Token ${it.token}") }
            if (payload != null) {
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json")
                connection.outputStream.use { it.write(payload.toString().toByteArray()) }
            }
            if (connection.responseCode !in 200..299) throw ApiError(connection.responseCode)
            JSONObject(connection.inputStream.bufferedReader().use { it.readText() })
        } finally { connection.disconnect() }
    }
    fun signIn(name: String, password: String, register: Boolean, email: String = "", first: String = "", last: String = ""): Login {
        val action = if (register) "register" else "login"
        val payload = JSONObject().put("username", name.trim()).put("password", password)
        if (register) payload.put("email", email.trim()).put("first_name", first.trim()).put("last_name", last.trim())
        val result = request("auth/$action/", payload = payload)
        val u = result.getJSONObject("user")
        return Login(u.getLong("id"), u.getString("username"), result.getString("token"), root)
    }
    fun logout(login: Login) { request("auth/logout/", login, JSONObject()) }
    fun delete(login: Login, password: String) {
        request("auth/me/", login, JSONObject().put("password", password), "DELETE")
    }
    fun chat(login: Login, text: String? = null): List<String> {
        val messages = request("coach/chat/", login, text?.let { JSONObject().put("message", it) }).getJSONArray("messages")
        return List(messages.length()) { i ->
            val row = messages.getJSONObject(i)
            val who = if (row.getString("role") == "user") "You" else "Coach"
            "$who: ${row.getString("content")}"
        }
    }
    fun coachPage(login: Login, section: CoachSection): List<String> {
        val rows = request(section.path, login).getJSONArray("results")
        return List(minOf(section.limit, rows.length())) { i ->
            val row = rows.getJSONObject(i)
            when (section) {
                CoachSection.Plans -> planText(row, login)
                CoachSection.Library -> "${row.getString("name")} · ${row.getString("equipment")}\n${row.getString("instructions")}"
                CoachSection.Badges -> "${row.getString("name")} · ${row.getInt("points_value")} pts\n${row.getString("description")}"
            }
        }
    }
    private fun planText(row: JSONObject, login: Login): String {
        check(row.getLong("user") == login.user)
        val moves = row.getJSONArray("exercises_json")
        val names = List(moves.length()) { moves.getJSONObject(it).getString("exercise") }
        return "${row.getString("name")} · ${row.getInt("duration_minutes")} min\n${row.getString("difficulty")} · ${row.getString("equipment_required")}\n${names.joinToString(" • ")}"
    }
    fun generate(login: Login, plan: Plan, goal: String, gear: String, minutes: Int): String {
        val avoid = plan.excluded.map { when {
            it.contains("squat", true) -> "squat"
            it.contains("push-up", true) -> "push-up"
            else -> it
        } }
        val data = JSONObject().put("goal", goal.lowercase()).put("duration", minutes)
            .put("fitness_level", if (plan.beginner) "beginner" else "intermediate")
            .put("equipment", gear.trim().ifBlank { "bodyweight" }).put("location", plan.place.lowercase())
            .put("energy", if (plan.energy == "Steady") "medium" else plan.energy.lowercase())
            .put("focus", org.json.JSONArray(listOf(goal.lowercase()))).put("avoid", org.json.JSONArray(avoid))
        return planText(request("workout-plans/generate/", login, data).getJSONObject("plan"), login)
    }
    private fun collection(login: Login, path: String, pending: List<JSONObject>): Collection<JSONObject> {
        val rows = linkedMapOf<String, JSONObject>()
        var page = 1
        do {
            val response = request("$path/?page=$page", login)
            val results = response.getJSONArray("results")
            for (i in 0 until results.length()) {
                val row = results.getJSONObject(i)
                check(row.getLong("user") == login.user)
                rows[row.getString("id")] = row
            }
            page++
        } while (!response.isNull("next"))
        for (payload in pending) {
            val id = payload.getString("id")
            if (id !in rows) rows[id] = request("$path/", login, payload)
        }
        return rows.values
    }
    fun sync(login: Login, local: Journal): Journal {
        fun stamp(t: Long) = Instant.ofEpochSecond(t).toString()
        fun JSONObject.time(field: String) = OffsetDateTime.parse(getString(field)).toEpochSecond()
        val zone = ZoneId.systemDefault()
        val existing = local.history.associateBy { it.id }
        val history = collection(login, "workouts", local.history.filterNot { it.synced }.map { s ->
            JSONObject().put("id", s.id).put("name", s.title).put("type", s.category())
                .put("duration_minutes", (s.elapsed + 30) / 60).put("duration_seconds", s.elapsed)
                .put("date", stamp(requireNotNull(s.finished)))
                .put("calories_burned", s.calories).put("is_favorite", s.favorite)
        }).map { row ->
            val id = row.getString("id")
            val title = row.getString("name")
            val finished = row.time("date")
            val session = existing[id] ?: Session(Plan(goal = row.getString("type")), null, id = id,
                elapsed = row.getLong("duration_minutes") * 60, effort = "Summary")
            session.copy(synced = true, title = title, finished = finished,
                elapsed = row.optLong("duration_seconds", session.elapsed),
                calories = row.getInt("calories_burned"), favorite = row.getBoolean("is_favorite"))
        }.sortedByDescending { it.finished }
        val meals = collection(login, "meals", local.meals.filterNot { it.synced }.map { m ->
            JSONObject().put("id", m.id).put("name", m.name).put("calories", m.calories)
                .put("type", m.type).put("protein", m.protein).put("carbs", m.carbs).put("fat", m.fat)
                .put("date", LocalDate.parse(m.day).atTime(12, 0).atZone(zone).toInstant().toString())
        }).map { row -> Meal(row.getString("name"), row.getInt("calories"),
            Instant.ofEpochSecond(row.time("date")).atZone(zone).toLocalDate().toString(), row.getString("id"), true,
            row.getString("type"), row.getDouble("protein"), row.getDouble("carbs"), row.getDouble("fat"))
        }.sortedByDescending { it.day }
        val goals = collection(login, "goals", local.goals.filterNot { it.synced }.map { g ->
            JSONObject().put("id", g.id).put("title", g.title).put("unit", g.unit).put("target_value", g.value)
                .put("type", g.type).put("goal_description", g.description).put("current_value", g.current)
                .put("start_date", stamp(g.start)).put("end_date", stamp(g.end)).put("is_completed", g.complete)
        }).map { row ->
            val id = java.util.UUID.fromString(row.getString("id")).toString()
            val edited = local.goals.firstOrNull { it.id == id && it.edited }
            if (edited != null && edited.complete != row.getBoolean("is_completed")) {
                row.put("is_completed", edited.complete)
                request("goals/$id/", login, row, "PUT")
            }
            Target(row.getString("title"), row.getDouble("target_value"), id,
                row.time("start_date"), true, row.getString("unit"), row.getDouble("current_value"),
                row.time("end_date"), row.getBoolean("is_completed"), type = row.getString("type"),
                description = row.getString("goal_description"))
        }
        return local.copy(history = history, meals = meals, goals = goals)
    }
}
