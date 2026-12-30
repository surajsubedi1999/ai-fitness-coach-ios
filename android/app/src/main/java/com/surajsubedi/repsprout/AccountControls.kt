package com.surajsubedi.repsprout

import android.content.Context
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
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
    var endpoint by remember { mutableStateOf(login?.host ?: AccountApi.defaultRoot) }
    var register by remember { mutableStateOf(false) }
    var email by remember(endpoint) { mutableStateOf("") }
    var first by remember(endpoint) { mutableStateOf("") }
    var last by remember(endpoint) { mutableStateOf("") }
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
            catch (error: ApiError) {
                status = when {
                    error.code == 429 -> "Too many attempts. Please wait and try again."
                    error.code >= 500 -> "The server is unavailable. Try again later."
                    register -> "Check the email address or choose a different username."
                    else -> "Check your username and password."
                }
            } catch (_: java.io.IOException) {
                status = if (server.startsWith("http://")) "Can’t reach Django. Start the development server on port 8000."
                    else "Can’t reach the account server. Check your connection."
            } catch (_: Exception) { status = "Couldn’t open your account. Please try again." }
            finally { password = ""; busy = false }
        }
    }
    if (login == null) {
        SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
            listOf("Login", "Register").forEachIndexed { index, label ->
                SegmentedButton(selected = register == (index == 1), enabled = !busy,
                    shape = SegmentedButtonDefaults.itemShape(index, 2),
                    onClick = { register = index == 1; password = ""; status = "" }) { Text(label) }
            }
        }
        if (!BuildConfig.DEBUG && endpoint.isBlank()) {
            Text("Sign-in is unavailable in this build. You can still work out offline.")
            return
        }
        var custom by remember { mutableStateOf(BuildConfig.DEBUG && endpoint.isBlank()) }
        if (custom) {
            Text("Use only a trusted RepSprout server. Its operator can access synced data.")
            OutlinedTextField(endpoint, { endpoint = it.trim(); status = "" }, Modifier.fillMaxWidth(), enabled = !busy,
                label = { Text("HTTPS address ending in /api/") }, singleLine = true)
        }
        else if (AccountApi.defaultRoot.startsWith("http://")) {
            TextButton(enabled = !busy, onClick = { custom = true; endpoint = "" }) { Text("Use another server") }
        }
        OutlinedTextField(name, { name = it.take(150) }, Modifier.fillMaxWidth(), enabled = !busy, label = { Text("Username") }, singleLine = true)
        if (register) {
            OutlinedTextField(email, { email = it }, Modifier.fillMaxWidth(), enabled = !busy, label = { Text("Email") },
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Email), singleLine = true)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(first, { first = it.take(150) }, Modifier.weight(1f), enabled = !busy, label = { Text("First name") }, singleLine = true)
                OutlinedTextField(last, { last = it.take(150) }, Modifier.weight(1f), enabled = !busy, label = { Text("Last name") }, singleLine = true)
            }
        }
    } else {
        Text(login.name, style = MaterialTheme.typography.titleLarge)
        Text(syncStatus)
        OutlinedButton(enabled = !busy, onClick = retry) { Text("Sync now") }
        TextButton(enabled = !busy, onClick = { run({ api ->
            try { api.logout(login) } catch (_: Exception) { /* Local sign-out still available offline. */ }
            null
        }) }) { Text("Sign out") }
        Text("Offline sign-out clears this session locally but cannot revoke the server token. Unsynced entries stay in this account’s journal.")
    }
    if (login == null) {
        OutlinedTextField(password, { password = it }, Modifier.fillMaxWidth(), enabled = !busy, singleLine = true,
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password),
            visualTransformation = PasswordVisualTransformation(), label = { Text("Password") })
        if (register) Text("Use at least 8 characters for your password.")
        val ready = AccountApi.allowed(endpoint) && name.isNotBlank() && password.isNotBlank() && (!register || password.length >= 8)
        Button(enabled = !busy && ready, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp), onClick = {
            run({ it.signIn(name, password, register, email, first, last) })
        }) { Text(if (register) "Create Account" else "Sign in") }
        if (AccountApi.allowed(endpoint)) Text("Workout summaries, meals and goals sync with $endpoint. Guest records, set notes and Health Connect data stay on this device.", style = MaterialTheme.typography.bodySmall)
    } else {
        More("Account settings") {
            TextButton(enabled = !busy, onClick = { deleting = true }) { Text("Delete account") }
        }
        if (deleting) AlertDialog(onDismissRequest = { deleting = false; password = "" }, title = { Text("Permanently delete account?") },
            text = { Column {
                Text("This removes your account, chats and synced data, and this account’s journal here. Health Connect records are not deleted.")
                OutlinedTextField(password, { password = it }, singleLine = true, label = { Text("Current password") },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password), visualTransformation = PasswordVisualTransformation())
            } },
            confirmButton = { TextButton(enabled = password.isNotBlank(), onClick = { deleting = false; run({ it.delete(login, password); null }, true) }) { Text("Delete permanently") } },
            dismissButton = { TextButton(onClick = { deleting = false; password = "" }) { Text("Cancel") } })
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
        val completed = if (goal.unit == "workouts") maxOf(goal.current, j.history.count { (it.finished ?: 0) in goal.start..goal.end }.toDouble()) else goal.current
        if (goal.description.isNotEmpty()) Text(goal.description)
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
