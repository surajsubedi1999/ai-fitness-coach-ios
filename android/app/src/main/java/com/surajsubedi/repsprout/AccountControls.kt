package com.surajsubedi.repsprout

import android.content.Context
import androidx.compose.foundation.layout.Row
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey
import java.time.Instant
import kotlinx.coroutines.*

@Suppress("DEPRECATION")
fun credentials(ctx: Context) = EncryptedSharedPreferences.create(ctx, "sessionVault",
    MasterKey.Builder(ctx).setKeyScheme(MasterKey.KeyScheme.AES256_GCM).build(),
    EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
    EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM)

@Composable fun AccountControls(login: Login?, syncStatus: String, retry: () -> Unit, switch: (Login?, Boolean) -> Unit) {
    var endpoint by remember { mutableStateOf(login?.host ?: BuildConfig.API) }
    var settingUp by remember { mutableStateOf(false) }
    if (login == null && BuildConfig.API.isBlank()) {
        if (!settingUp) {
            OutlinedButton(onClick = { settingUp = true }) { Text("Connect a RepSprout server") }
            return
        }
        Text("Only use a server you trust. Its operator can access your account and synced data. Leave this blank to keep using the local journal.")
        OutlinedTextField(endpoint, { endpoint = it.trim() }, enabled = true, singleLine = true,
            label = { Text("HTTPS API address ending in /api/") })
        if (!AccountApi.validRoot(endpoint)) return
    }
    val scope = rememberCoroutineScope()
    var name by remember(endpoint) { mutableStateOf("") }
    var password by remember(endpoint) { mutableStateOf("") }
    var status by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf(false) }
    fun run(action: (AccountApi) -> Login?, deleted: Boolean = false) {
        if (busy) return
        busy = true
        val server = endpoint
        scope.launch {
            try {
                val next = withContext(Dispatchers.IO) { action(AccountApi(server)) }
                switch(next, deleted)
            } catch (e: CancellationException) { throw e }
            catch (_: Exception) { status = "Couldn’t finish. Check your connection and credentials." }
            finally { password = ""; busy = false }
        }
    }
    Text(login?.name ?: "Optional account", style = MaterialTheme.typography.titleLarge)
    if (login == null) {
        Text("Signing in opens a separate journal and syncs its RepSprout workout summaries, meals and goals with $endpoint. Guest records, set notes and Health Connect readings stay on this device.")
        OutlinedTextField(name, { name = it }, enabled = !busy, label = { Text("Username") }, singleLine = true)
    } else {
        Text(syncStatus)
        OutlinedButton(enabled = !busy, onClick = retry) { Text("Sync now") }
        TextButton(enabled = !busy, onClick = { run({ api ->
            try { api.logout(login) } catch (_: Exception) { /* Local sign-out still available offline. */ }
            null
        }) }) { Text("Sign out") }
        Text("Offline sign-out clears this session locally but cannot revoke the server token. Unsynced entries stay in this account’s journal.")
    }
    OutlinedTextField(password, { password = it }, enabled = !busy, singleLine = true,
        visualTransformation = PasswordVisualTransformation(), label = { Text(if (login == null) "Password" else "Password for deletion") })
    if (login == null) Row {
        Button(enabled = !busy && name.isNotBlank() && password.isNotBlank(), onClick = { run({ it.signIn(name, password, false) }) }) { Text("Sign in") }
        TextButton(enabled = !busy && name.isNotBlank() && password.length >= 8, onClick = { run({ it.signIn(name, password, true) }) }) { Text("Register") }
    } else {
        TextButton(enabled = !busy && password.isNotBlank(), onClick = { deleting = true }) { Text("Delete account") }
        if (deleting) AlertDialog(onDismissRequest = { deleting = false }, title = { Text("Permanently delete account?") },
            text = { Text("This removes your account, chats and synced data, and this account’s journal here. Health Connect records are not deleted.") },
            confirmButton = { TextButton(onClick = { deleting = false; run({ it.delete(login, password); null }, true) }) { Text("Delete permanently") } },
            dismissButton = { TextButton(onClick = { deleting = false }) { Text("Cancel") } })
    }
    if (busy || status.isNotBlank()) Text(if (busy) "Working…" else status)
}

@Composable fun ServerCoach(login: Login?) {
    if (login == null) {
        if (BuildConfig.API.isNotEmpty()) Text("Sign in from Profile for conversations.")
        return
    }
    val scope = rememberCoroutineScope()
    var messages by remember { mutableStateOf(emptyList<String>()) }
    var input by remember { mutableStateOf("") }
    var status by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    suspend fun fetch(question: String?) {
        busy = true; status = ""
        try {
            messages = withContext(Dispatchers.IO) { AccountApi(login.host).chat(login, question) }
            if (question != null) input = ""
        } catch (e: CancellationException) { throw e }
        catch (e: ApiError) {
            status = when (e.code) {
                503 -> "Coach is unavailable. Your question was saved."
                400 -> "Check your question. Stop if you feel pain or dizziness and seek qualified medical advice."
                else -> "Chat isn’t available. Try signing in again."
            }
        } catch (_: Exception) { status = "Can’t reach Coach. Your workout still works offline." }
        finally { busy = false }
    }
    LaunchedEffect(login) { fetch(null) }
    Text("Account chat", style = MaterialTheme.typography.titleLarge)
    Text("Send shares your question and account history with the server’s Ollama coach. Chats are saved. No Health Connect imports are sent. Not medical advice.")
    messages.forEach { Text(it) }
    if (status.isNotEmpty()) Text(status)
    OutlinedTextField(input, { input = it.take(500) }, enabled = !busy, label = { Text("Ask Coach") })
    Button(enabled = !busy && input.isNotBlank(), onClick = { scope.launch { fetch(input.trim()) } }) { Text(if (busy) "Connecting…" else "Send") }
}

@Composable fun Goals(j: Journal, save: (Journal) -> Unit) {
    val now = Instant.now().epochSecond
    j.goals.forEach { goal ->
        val completed = if (goal.unit == "workouts") j.history.count { (it.finished ?: 0) in goal.start..goal.end }.toDouble() else goal.current
        Text("${goal.title}: $completed / ${goal.value} ${goal.unit}" + if (now > goal.end) " · Ended" else "")
        TextButton(onClick = {
            save(j.copy(goals = j.goals.map { if (it.id == goal.id) it.copy(complete = !it.complete, edited = true) else it }))
        }) { Text(if (goal.complete) "Completed · Undo" else "Mark complete") }
    }
    if (j.goals.none { it.unit == "workouts" && it.end >= now }) {
        OutlinedButton(onClick = { save(j.copy(goals = j.goals + Target("RepSprout sessions", j.plan.weekly.toDouble()))) }) {
            Text("Set goal: ${j.plan.weekly} sessions in the next 7 days")
        }
    }
}
