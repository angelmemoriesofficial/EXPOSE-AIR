package air.expose

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.*

val Blue = Color(0xFF0A7CFF)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val api = Api(applicationContext)
        setContent {
            MaterialTheme(colorScheme = lightColorScheme(primary = Blue)) {
                Surface(Modifier.fillMaxSize(), color = Color.White) {
                    var inside by remember { mutableStateOf(api.loggedIn) }
                    Box(Modifier.safeDrawingPadding()) {
                        if (inside) Home(api) { api.logout(); inside = false }
                        else Login(api) { inside = true }
                    }
                }
            }
        }
    }
}

@Composable
fun Login(api: Api, done: () -> Unit) {
    var name by remember { mutableStateOf("") }
    var email by remember { mutableStateOf("") }
    var pass by remember { mutableStateOf("") }
    var msg by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()

    fun go(action: () -> Unit) = scope.launch {
        busy = true
        try { withContext(Dispatchers.IO) { action() }; done() }
        catch (e: Exception) { msg = e.message ?: "Failed" }
        busy = false
    }

    Column(Modifier.fillMaxSize().padding(24.dp), Arrangement.Center) {
        Text("EXPOSE AIR", color = Blue, style = MaterialTheme.typography.headlineLarge)
        Spacer(Modifier.height(16.dp))
        OutlinedTextField(name, { name = it }, Modifier.fillMaxWidth(),
            label = { Text("Name (new account only)") })
        OutlinedTextField(email, { email = it }, Modifier.fillMaxWidth(), label = { Text("Email") })
        OutlinedTextField(pass, { pass = it }, Modifier.fillMaxWidth(),
            label = { Text("Password") }, visualTransformation = PasswordVisualTransformation())
        Spacer(Modifier.height(16.dp))
        Button({ go { api.login(email.trim(), pass) } }, Modifier.fillMaxWidth(), !busy) {
            Text("Log in")
        }
        TextButton({ go { api.signUp(email.trim(), pass, name.ifBlank { "User" }) } },
            Modifier.fillMaxWidth(), !busy) { Text("Create account") }
        Text(msg, color = Color.Red)
    }
}

@Composable
fun Home(api: Api, logout: () -> Unit) {
    val tabs = listOf("Chats" to "💬", "Contacts" to "👥", "Calls" to "📞", "Me" to "👤")
    var tab by remember { mutableIntStateOf(1) }
    var people by remember { mutableStateOf(listOf<Pair<String, String>>()) }
    var msg by remember { mutableStateOf("") }
    var name by remember { mutableStateOf("") }
    val scope = rememberCoroutineScope()

    fun load(before: () -> Unit = {}) = scope.launch {
        msg = "Loading..."
        try {
            people = withContext(Dispatchers.IO) { before(); api.profiles() }
            name = people.firstOrNull { it.first == api.myId }?.second ?: ""
            msg = ""
        } catch (e: Exception) { msg = e.message ?: "Failed" }
    }
    LaunchedEffect(Unit) { load() }

    Column(Modifier.fillMaxSize()) {
        Text(tabs[tab].first, Modifier.fillMaxWidth().background(Blue).padding(16.dp),
            Color.White, style = MaterialTheme.typography.titleLarge)
        Column(Modifier.weight(1f).padding(16.dp)) {
            if (msg.isNotEmpty()) Text(msg)
            when (tab) {
                1 -> {
                    TextButton({ load() }) { Text("Refresh") }
                    LazyColumn {
                        items(people.filter { it.first != api.myId }) { (_, n) ->
                            Row(Modifier.fillMaxWidth().padding(vertical = 8.dp),
                                verticalAlignment = Alignment.CenterVertically) {
                                Box(Modifier.size(44.dp).background(Blue, CircleShape),
                                    Alignment.Center) { Text(n.take(1), color = Color.White) }
                                Spacer(Modifier.width(12.dp))
                                Text(n)
                            }
                        }
                    }
                }
                3 -> {
                    OutlinedTextField(name, { name = it }, label = { Text("Your name") })
                    Button({ load { api.rename(name.trim()) } }) { Text("Save name") }
                    TextButton(logout) { Text("Log out") }
                }
                else -> Text("${tabs[tab].first} পরের ধাপে আসবে")
            }
        }
        NavigationBar {
            tabs.forEachIndexed { i, (label, icon) ->
                NavigationBarItem(tab == i, { tab = i }, { Text(icon) }, label = { Text(label) })
            }
        }
    }
}