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
        fun validRoot(url: String) = runCatching {
            val uri = java.net.URI(url)
            uri.scheme == "https" && !uri.host.isNullOrBlank() && uri.rawUserInfo == null &&
                uri.rawQuery == null && uri.rawFragment == null && uri.rawPath == "/api/" &&
                (uri.port == -1 || uri.port in 1..65535)
        }.getOrDefault(false)
    }
    init { require(validRoot(root) || (BuildConfig.DEBUG && root.matches(Regex("http://127[.]0[.]0[.]1:[0-9]+/api/")))) }
    private fun request(path: String, login: Login? = null, payload: JSONObject? = null,
                        method: String = if (payload == null) "GET" else "POST"): JSONObject {
        require(login == null || login.host == root)
        val connection = URL(root + path).openConnection() as HttpURLConnection
        return try {
            connection.instanceFollowRedirects = false
            connection.useCaches = false
            connection.connectTimeout = 8000
            connection.readTimeout = if (path.startsWith("coach")) 60000 else 15000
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
    fun signIn(name: String, password: String, register: Boolean): Login {
        val action = if (register) "register" else "login"
        val result = request("auth/$action/", payload = JSONObject().put("username", name.trim()).put("password", password))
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
                .put("duration_minutes", (s.elapsed + 30) / 60).put("date", stamp(requireNotNull(s.finished)))
        }).map { row ->
            val id = row.getString("id")
            val title = row.getString("name")
            val finished = row.time("date")
            existing[id]?.copy(synced = true, title = title, finished = finished) ?: Session(
                Plan(goal = row.getString("type")), null, id = id, title = title, finished = finished,
                elapsed = row.getLong("duration_minutes") * 60, synced = true, effort = "Summary")
        }.sortedByDescending { it.finished }
        val meals = collection(login, "meals", local.meals.filterNot { it.synced }.map { m ->
            JSONObject().put("id", m.id).put("name", m.name).put("calories", m.calories)
                .put("date", LocalDate.parse(m.day).atTime(12, 0).atZone(zone).toInstant().toString())
        }).map { row -> Meal(row.getString("name"), row.getInt("calories"),
            Instant.ofEpochSecond(row.time("date")).atZone(zone).toLocalDate().toString(), row.getString("id"), true)
        }.sortedByDescending { it.day }
        val goals = collection(login, "goals", local.goals.filterNot { it.synced }.map { g ->
            JSONObject().put("id", g.id).put("title", g.title).put("unit", g.unit).put("target_value", g.value)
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
                row.time("end_date"), row.getBoolean("is_completed"))
        }
        return local.copy(history = history, meals = meals, goals = goals)
    }
}
