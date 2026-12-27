package com.expose.air

import android.os.Bundle
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.app.Activity
import java.util.concurrent.TimeUnit
import android.content.Intent
import android.net.Uri
import android.app.NotificationChannel
import android.app.NotificationManager
import android.provider.OpenableColumns
import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.ui.graphics.asImageBitmap
import com.google.firebase.firestore.FirebaseFirestore
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import com.google.firebase.auth.FirebaseAuth
import io.github.jan.supabase.storage.storage
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.launch
import com.google.firebase.auth.FirebaseAuthException
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.auth.PhoneAuthOptions
import com.google.firebase.auth.PhoneAuthProvider
import com.google.firebase.auth.PhoneAuthCredential
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

private val Navy = Color(0xFFF2F6FC)
private val Panel = Color(0xFFFFFFFF)
private val Gold = Color(0xFF0A66FF)
private val Muted = Color(0xFF71839B)
private val ExposeRed = Color(0xFFE53935)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createExposeAirMessageChannel(this)
        if (android.os.Build.VERSION.SDK_INT >= 33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 1001)
        }
        setContent { ExposeAirApp() }
    }
}

@Composable
fun ExposeAirApp() {
    var selected by remember { mutableStateOf("Chats") }
    var contactPhone by remember { mutableStateOf("+880") }
    var contactStatus by remember { mutableStateOf("") }
    var contactResults by remember { mutableStateOf<List<Map<String, String>>>(emptyList()) }
    var savedContacts by remember { mutableStateOf<List<Map<String, String>>>(emptyList()) }
    var profilePhotoUri by remember { mutableStateOf<String?>(null) }
    var message by remember { mutableStateOf("") }
    var phoneNumber by remember { mutableStateOf("") }
    var selectedFile by remember { mutableStateOf<Uri?>(null) }
    var selectedFileName by remember { mutableStateOf("") }
    var authEmail by remember { mutableStateOf("") }
    var authPassword by remember { mutableStateOf("") }
    var authMessage by remember { mutableStateOf("") }
    var authBusy by remember { mutableStateOf(false) }
    var authMode by remember { mutableStateOf("Sign in") }
    var signedIn by remember { mutableStateOf(false) }
    var activeChatId by remember { mutableStateOf<String?>(null) }
    var activeChatUid by remember { mutableStateOf<String?>(null) }
    var activeChatName by remember { mutableStateOf("") }
    var chatDraft by remember { mutableStateOf("") }
    var chatMessages by remember { mutableStateOf<List<Map<String, Any>>>(emptyList()) }
    var recentChats by remember { mutableStateOf<List<Map<String, String>>>(emptyList()) }
    var momentPosts by remember { mutableStateOf<List<Map<String, String>>>(emptyList()) }
    var momentCaption by remember { mutableStateOf("") }
    var selectedMoment by remember { mutableStateOf<Uri?>(null) }
    var selectedMomentName by remember { mutableStateOf("") }
    var momentStatus by remember { mutableStateOf("") }
    var incomingCallId by remember { mutableStateOf<String?>(null) }
    var incomingCallerName by remember { mutableStateOf("") }
    var activeCallId by remember { mutableStateOf<String?>(null) }
    var activeCallName by remember { mutableStateOf("") }
    var callStatus by remember { mutableStateOf("") }
    var activeVoiceCall by remember { mutableStateOf<AirVoiceCall?>(null) }
    var pendingCallAction by remember { mutableStateOf("") }
    var pendingCallId by remember { mutableStateOf<String?>(null) }
    var pendingCallName by remember { mutableStateOf("") }
    var chatError by remember { mutableStateOf("") }
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    val firestore = remember { FirebaseFirestore.getInstance() }
    val micPermission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        val action = pendingCallAction
        val callId = pendingCallId
        val callName = pendingCallName
        pendingCallAction = ""
        if (!granted) {
            callStatus = "মাইক্রোফোন permission ছাড়া কল করা যাবে না।"
        } else if (action == "outgoing" && callId != null) {
            scope.launch {
                try {
                    val id = java.util.UUID.randomUUID().toString()
                    val engine = AirVoiceCall(context.applicationContext, firestore, firebaseAuth.currentUser?.uid ?: error("Login required"), id) { callStatus = it }
                    activeVoiceCall = engine
                    activeCallId = id
                    activeCallName = callName
                    engine.startOutgoing(callId, firebaseAuth.currentUser?.displayName ?: "EXPOSE AIR User")
                } catch (e: Exception) {
                    callStatus = "কল শুরু হয়নি: ${e.localizedMessage ?: "আবার চেষ্টা করুন"}"
                    activeVoiceCall?.closePeer()
                    activeVoiceCall = null
                }
            }
        } else if (action == "accept" && callId != null) {
            scope.launch {
                try {
                    val engine = AirVoiceCall(context.applicationContext, firestore, firebaseAuth.currentUser?.uid ?: error("Login required"), callId) { callStatus = it }
                    activeVoiceCall = engine
                    activeCallId = callId
                    activeCallName = callName
                    incomingCallId = null
                    engine.acceptIncoming()
                } catch (e: Exception) {
                    callStatus = "কল গ্রহণ করা যায়নি: ${e.localizedMessage ?: "আবার চেষ্টা করুন"}"
                    activeVoiceCall?.closePeer()
                    activeVoiceCall = null
                }
            }
        }
    }
    fun requestVoiceCall(targetUid: String, targetName: String) {
        pendingCallAction = "outgoing"
        pendingCallId = targetUid
        pendingCallName = targetName
        micPermission.launch(android.Manifest.permission.RECORD_AUDIO)
    }
    fun acceptVoiceCall(callId: String, callerName: String) {
        pendingCallAction = "accept"
        pendingCallId = callId
        pendingCallName = callerName
        micPermission.launch(android.Manifest.permission.RECORD_AUDIO)
    }
    val profilePrefs = remember { context.getSharedPreferences("expose_air_profile", android.content.Context.MODE_PRIVATE) }
    if (profilePhotoUri == null) profilePhotoUri = profilePrefs.getString("photo_uri", null)
    val firebaseAuth = remember { FirebaseAuth.getInstance() }
    DisposableEffect(firebaseAuth) {
        val listener = FirebaseAuth.AuthStateListener { auth ->
            signedIn = auth.currentUser != null
            if (auth.currentUser != null) selected = "Chats"
        }
        firebaseAuth.addAuthStateListener(listener)
        onDispose { firebaseAuth.removeAuthStateListener(listener) }
    }
    LaunchedEffect(signedIn) {
        val user = firebaseAuth.currentUser
        val userId = user?.uid
        if (signedIn && userId != null) {
            loadExposeContacts(firestore, userId) { savedContacts = it }
            FirebaseMessaging.getInstance().token.addOnSuccessListener { token ->
                firestore.collection("users").document(userId).collection("deviceTokens").document(token)
                    .set(mapOf("token" to token, "platform" to "android", "updatedAt" to System.currentTimeMillis()))
            }
            try {
                val userDoc = firestore.collection("users").document(userId).get().await()
                val remotePhotoPath = userDoc.getString("profilePhotoPath")
                if (!remotePhotoPath.isNullOrBlank()) {
                    val bytes = ExposeSupabase.client.storage.from("air-files").downloadAuthenticated(remotePhotoPath)
                    val cached = java.io.File(context.cacheDir, "expose_profile_$userId.jpg")
                    cached.writeBytes(bytes)
                    profilePhotoUri = Uri.fromFile(cached).toString()
                    profilePrefs.edit().putString("photo_uri", profilePhotoUri).apply()
                } else {
                    profilePhotoUri = null
                    profilePrefs.edit().remove("photo_uri").apply()
                }
                val soundPrefs = context.getSharedPreferences("expose_air_sound", android.content.Context.MODE_PRIVATE)
                val editor = soundPrefs.edit()
                userDoc.getBoolean("toneNotifications")?.let { editor.putBoolean("notifications", it) }
                userDoc.getBoolean("toneMessage")?.let { editor.putBoolean("message_tone", it) }
                userDoc.getBoolean("toneCall")?.let { editor.putBoolean("call_tone", it) }
                userDoc.getString("toneStyle")?.let { editor.putString("tone_style", it) }
                editor.apply()
            } catch (e: Exception) {
                authMessage = "Cloud sync হয়নি: ${e.localizedMessage ?: "network/storage error"}"
            }
        } else if (!signedIn) {
            // Keep only this device's cached copy; the cloud copy remains private to the account.
        }
    }
    DisposableEffect(activeChatId, signedIn) {
        val chatId = activeChatId
        val registration = if (signedIn && chatId != null) {
            firestore.collection("chats").document(chatId).collection("messages")
                .orderBy("createdAt")
                .addSnapshotListener { snapshot, error ->
                    if (error != null) {
                        chatError = error.localizedMessage ?: "Message sync failed."
                    } else {
                        chatError = ""
                        chatMessages = snapshot?.documents?.map { doc ->
                            mapOf(
                                "id" to doc.id,
                                "senderId" to (doc.getString("senderId") ?: ""),
                                "text" to (doc.getString("text") ?: ""),
                                "createdAt" to (doc.getTimestamp("createdAt")?.toDate()?.time ?: 0L)
                            )
                        } ?: emptyList()
                    }
                }
        } else null
        onDispose {
            registration?.remove()
            chatMessages = emptyList()
        }
    }
    DisposableEffect(signedIn) {
        val uid = firebaseAuth.currentUser?.uid
        val registration = if (signedIn && uid != null) {
            firestore.collection("chats")
                .whereArrayContains("members", uid)
                .addSnapshotListener { snapshot, error ->
                    if (error != null) {
                        chatError = error.localizedMessage ?: "Chat list sync failed."
                    } else {
                        recentChats = emptyList()
                        snapshot?.documents.orEmpty().forEach { chatDoc ->
                            val members = chatDoc.get("members") as? List<*>
                            val otherUid = members?.filterIsInstance<String>()?.firstOrNull { it != uid }
                            if (otherUid != null) {
                                firestore.collection("users").document(otherUid).get()
                                    .addOnSuccessListener { profile ->
                                        val entry = mapOf(
                                            "chatId" to chatDoc.id,
                                            "uid" to otherUid,
                                            "name" to (profile.getString("displayName") ?: profile.getString("name") ?: "EXPOSE AIR User"),
                                            "lastMessage" to (chatDoc.getString("lastMessage") ?: "Start a conversation"),
                                            "updatedAt" to (chatDoc.getTimestamp("updatedAt")?.toDate()?.time?.toString() ?: "0")
                                        )
                                        recentChats = (recentChats.filterNot { it["chatId"] == chatDoc.id } + entry)
                                            .sortedByDescending { it["updatedAt"]?.toLongOrNull() ?: 0L }
                                    }
                            }
                        }
                    }
                }
        } else null
        onDispose {
            registration?.remove()
            recentChats = emptyList()
        }
    }
    DisposableEffect(signedIn) {
        val uid = firebaseAuth.currentUser?.uid
        val registration = if (signedIn && uid != null) {
            firestore.collection("calls")
                .whereEqualTo("calleeId", uid)
                .whereEqualTo("status", "ringing")
                .addSnapshotListener { snapshot, error ->
                    if (error != null) {
                        callStatus = error.localizedMessage ?: "Incoming call sync failed."
                    } else {
                        val call = snapshot?.documents?.firstOrNull()
                        incomingCallId = call?.id
                        incomingCallerName = call?.getString("callerName") ?: "EXPOSE AIR User"
                    }
                }
        } else null
        onDispose {
            registration?.remove()
            incomingCallId = null
        }
    }
    val momentPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) {
            selectedMoment = uri
            selectedMomentName = context.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (cursor.moveToFirst() && index >= 0) cursor.getString(index) else null
            } ?: "Selected moment"
            momentStatus = "Ready to share privately."
        }
    }
    val filePicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) {
            selectedFile = uri
            selectedFileName = context.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (cursor.moveToFirst() && nameIndex >= 0) cursor.getString(nameIndex) else null
            } ?: "Selected file"
        }
    }
    DisposableEffect(signedIn) {
        val uid = firebaseAuth.currentUser?.uid
        val registration = if (signedIn && uid != null) {
            firestore.collection("moments").orderBy("createdAt", com.google.firebase.firestore.Query.Direction.DESCENDING)
                .addSnapshotListener { snapshot, error ->
                    if (error != null) {
                        momentStatus = error.localizedMessage ?: "Moments could not be synced."
                    } else {
                        val now = System.currentTimeMillis()
                        momentPosts = snapshot?.documents.orEmpty().filter { (it.getLong("expiresAt") ?: 0L) > now }
                            .map { doc ->
                                mapOf(
                                    "id" to doc.id,
                                    "ownerId" to (doc.getString("ownerId") ?: ""),
                                    "ownerName" to (doc.getString("ownerName") ?: "EXPOSE AIR User"),
                                    "caption" to (doc.getString("caption") ?: ""),
                                    "fileName" to (doc.getString("fileName") ?: "Media"),
                                    "mediaType" to (doc.getString("mediaType") ?: "file"),
                                    "createdAt" to (doc.getLong("createdAt") ?: 0L).toString(),
                                "storagePath" to (doc.getString("storagePath") ?: "")
                                )
                            }
                    }
                }
        } else null
        onDispose {
            registration?.remove()
            momentPosts = emptyList()
        }
    }
    val preferences = remember { context.getSharedPreferences("expose_air_local", android.content.Context.MODE_PRIVATE) }
    var queuedMessages by remember {
        mutableStateOf(preferences.getStringSet("queued_messages", emptySet())?.toList() ?: emptyList())
    }

    MaterialTheme(colorScheme = lightColorScheme(
        primary = Gold, background = Navy, surface = Panel,
        onPrimary = Color.White, onBackground = Color(0xFF172B4D), onSurface = Color(0xFF172B4D)
    )) {
        Scaffold(
            containerColor = Navy,
            bottomBar = {
                if (signedIn) NavigationBar(containerColor = Panel, contentColor = Gold) {
                    listOf("Chats", "Moments", "Contacts", "Calls", "Me").forEach { item ->
                        val icon = when (item) {
                            "Home" -> Icons.Default.Home
                            "Chats" -> Icons.Default.Chat
                            "Moments" -> Icons.Default.Collections
                            "Contacts" -> Icons.Default.Contacts
                            "Calls" -> Icons.Default.Call
                            "Files" -> Icons.Default.Folder
                            else -> Icons.Default.Person
                        }
                        NavigationBarItem(
                            selected = selected == item,
                            onClick = { selected = item },
                            icon = { Icon(icon, contentDescription = item) },
                            label = { Text(item) },
                            colors = NavigationBarItemDefaults.colors(
                                selectedIconColor = Gold,
                                selectedTextColor = Gold,
                                indicatorColor = Navy,
                                unselectedIconColor = Muted,
                                unselectedTextColor = Muted
                            )
                        )
                    }
                }
            }
        ) { padding ->
            LazyColumn(
                modifier = Modifier.fillMaxSize().padding(padding)
                    .background(Brush.verticalGradient(listOf(Color(0xFFF7FAFF), Color(0xFFEAF3FF)))),
                contentPadding = PaddingValues(20.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                if (!signedIn) {
                    item {
                        LoginFirstScreen(
                            auth = firebaseAuth,
                            email = authEmail,
                            onEmailChange = { authEmail = it },
                            password = authPassword,
                            onPasswordChange = { authPassword = it },
                            mode = authMode,
                            onModeChange = { authMode = it },
                            busy = authBusy,
                            onBusyChange = { authBusy = it },
                            status = authMessage,
                            onStatusChange = { authMessage = it }
                        )
                    }
                } else {
                item {
                    Row(
                        modifier = Modifier.fillMaxWidth()
                            .background(Color(0xFF0A66FF), RoundedCornerShape(18.dp))
                            .padding(horizontal = 12.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Box(
                            modifier = Modifier.size(width = 58.dp, height = 46.dp).background(Color.White, RoundedCornerShape(14.dp)),
                            contentAlignment = Alignment.Center
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 3.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(0.dp)
                            ) {
                                Text("E", color = Color(0xFF0A66FF), fontWeight = FontWeight.Black, fontSize = 12.sp, maxLines = 1, softWrap = false)
                                Text("X", color = ExposeRed, fontWeight = FontWeight.Black, fontSize = 12.sp, maxLines = 1, softWrap = false)
                                Text("POSE", color = Color(0xFF0A66FF), fontWeight = FontWeight.Black, fontSize = 12.sp, maxLines = 1, softWrap = false)
                            }
                        }
                        Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) {
                            Text("EXPOSE AIR", fontSize = 21.sp, fontWeight = FontWeight.Black, color = Color.White)
                            Text("YOUR CONNECTION. YOUR CONTROL.", fontSize = 9.sp, color = Color.White.copy(alpha = 0.82f), letterSpacing = 1.2.sp)
                        }
                        IconButton(onClick = { selected = "Settings" }) {
                            Icon(Icons.Default.Settings, contentDescription = "Settings", tint = Color.White)
                        }
                    }
                }
                if (selected == "Chats") item {
                    Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(20.dp), elevation = CardDefaults.cardElevation(defaultElevation = 2.dp)) {
                        Column(Modifier.fillMaxWidth().padding(vertical = 14.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            Text("MOMENTS", modifier = Modifier.padding(horizontal = 16.dp), color = Color(0xFF172B4D), fontSize = 15.sp, fontWeight = FontWeight.Bold)
                            Row(modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = 14.dp), horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                                Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.width(66.dp)) {
                                    Box(Modifier.size(58.dp).background(Color(0xFFEAF2FF), CircleShape), contentAlignment = Alignment.Center) {
                                        Icon(Icons.Default.Add, contentDescription = "Add moment", tint = Gold, modifier = Modifier.size(30.dp))
                                    }
                                    Spacer(Modifier.height(5.dp))
                                    Text("My story", color = Muted, fontSize = 11.sp)
                                }
                                savedContacts.take(12).forEach { contact ->
                                    Column(horizontalAlignment = Alignment.CenterHorizontally, modifier = Modifier.width(66.dp)) {
                                        Box(Modifier.size(58.dp).background(Brush.linearGradient(listOf(Color(0xFF0A66FF), Color(0xFF69B5FF))), CircleShape).padding(3.dp).background(Color.White, CircleShape), contentAlignment = Alignment.Center) {
                                            Text((contact["name"] ?: "E").take(1).uppercase(), color = Gold, fontSize = 21.sp, fontWeight = FontWeight.Bold)
                                        }
                                        Spacer(Modifier.height(5.dp))
                                        Text((contact["name"] ?: "Contact").take(9), color = Muted, fontSize = 11.sp, maxLines = 1)
                                    }
                                }
                                if (savedContacts.isEmpty()) {
                                    Column(verticalArrangement = Arrangement.Center, modifier = Modifier.height(78.dp)) {
                                        Text("Add contacts to see their Moments here.", color = Muted, fontSize = 12.sp)
                                    }
                                }
                            }
                        }
                    }
                }
                item {
                    Text(selected.uppercase(), color = Gold, fontWeight = FontWeight.Bold, fontSize = 12.sp)
                    when (selected) {
                        "Chats" -> {
                            if (activeChatId == null) {
                                Text("RECENT CHATS", color = Color(0xFF172B4D), fontWeight = FontWeight.Bold, fontSize = 15.sp)
                                OutlinedTextField(
                                    value = contactPhone, onValueChange = { contactPhone = it },
                                    modifier = Modifier.fillMaxWidth(), singleLine = true,
                                    placeholder = { Text("Search by phone number") },
                                    leadingIcon = { Icon(Icons.Default.Search, contentDescription = null, tint = Muted) }
                                )
                                if (recentChats.isEmpty()) {
                                    Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(18.dp)) {
                                        Column(Modifier.fillMaxWidth().padding(18.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                                            Icon(Icons.Default.Chat, contentDescription = null, tint = Gold, modifier = Modifier.size(34.dp))
                                            Spacer(Modifier.height(8.dp))
                                            Text("No conversations yet", color = Color(0xFF172B4D), fontWeight = FontWeight.Bold)
                                            Text("Contacts থেকে কাউকে বেছে নিয়ে প্রথম মেসেজ পাঠান।", color = Muted, fontSize = 12.sp)
                                            TextButton(onClick = { selected = "Contacts" }) { Text("Find contacts", color = Gold) }
                                        }
                                    }
                                } else {
                                    recentChats.forEach { chat ->
                                        Card(
                                            modifier = Modifier.fillMaxWidth(),
                                            colors = CardDefaults.cardColors(containerColor = Panel),
                                            shape = RoundedCornerShape(16.dp),
                                            onClick = {
                                                activeChatId = chat["chatId"]
                                                activeChatUid = chat["uid"]
                                                activeChatName = chat["name"] ?: "EXPOSE AIR User"
                                            }
                                        ) {
                                            Row(
                                                Modifier.fillMaxWidth().padding(12.dp),
                                                verticalAlignment = Alignment.CenterVertically
                                            ) {
                                                Box(Modifier.size(48.dp).background(Color(0xFFEAF2FF), CircleShape), contentAlignment = Alignment.Center) {
                                                    Text((chat["name"] ?: "E").take(1).uppercase(), color = Gold, fontSize = 19.sp, fontWeight = FontWeight.Bold)
                                                }
                                                Spacer(Modifier.width(12.dp))
                                                Column(Modifier.weight(1f)) {
                                                    Text(chat["name"] ?: "EXPOSE AIR User", color = Color(0xFF172B4D), fontWeight = FontWeight.SemiBold)
                                                    Text(chat["lastMessage"] ?: "Start a conversation", color = Muted, fontSize = 12.sp, maxLines = 1)
                                                }
                                                Icon(Icons.Default.Chat, contentDescription = "Open chat", tint = Gold)
                                            }
                                        }
                                    }
                                }
                                if (chatError.isNotBlank()) Text(chatError, color = Muted, fontSize = 12.sp)
                            } else {
                                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                    IconButton(onClick = { activeChatId = null; activeChatUid = null; activeChatName = ""; chatError = "" }) {
                                        Icon(Icons.Default.ArrowBack, contentDescription = "Back", tint = Gold)
                                    }
                                    Column(Modifier.weight(1f)) {
                                        Text(activeChatName, color = Color(0xFF172B4D), fontWeight = FontWeight.Bold)
                                        Text("EXPOSE AIR chat", color = Muted, fontSize = 11.sp)
                                    }
                                    Icon(Icons.Default.Call, contentDescription = "Call", tint = Gold)
                                }
                                Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(18.dp)) {
                                    Column(
                                        Modifier.fillMaxWidth().heightIn(min = 280.dp, max = 440.dp).padding(12.dp),
                                        verticalArrangement = Arrangement.spacedBy(8.dp)
                                    ) {
                                        if (chatMessages.isEmpty()) {
                                            Box(Modifier.fillMaxWidth().weight(1f), contentAlignment = Alignment.Center) {
                                                Text("Say hello to start chatting.", color = Muted, fontSize = 13.sp)
                                            }
                                        } else {
                                            chatMessages.forEach { item ->
                                                val mine = item["senderId"] == firebaseAuth.currentUser?.uid
                                                Row(Modifier.fillMaxWidth(), horizontalArrangement = if (mine) Arrangement.End else Arrangement.Start) {
                                                    Surface(
                                                        color = if (mine) Color(0xFFD8EBFF) else Color(0xFFF0F3F8),
                                                        shape = RoundedCornerShape(18.dp)
                                                    ) {
                                                        Text(
                                                            item["text"] as? String ?: "",
                                                            modifier = Modifier.widthIn(max = 260.dp).padding(horizontal = 14.dp, vertical = 10.dp),
                                                            color = Color(0xFF172B4D), fontSize = 14.sp
                                                        )
                                                    }
                                                }
                                            }
                                        }
                                        if (chatError.isNotBlank()) Text(chatError, color = ExposeRed, fontSize = 11.sp)
                                    }
                                }
                                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                    OutlinedTextField(
                                        value = chatDraft, onValueChange = { chatDraft = it },
                                        modifier = Modifier.weight(1f), singleLine = true,
                                        placeholder = { Text("Type a message…") }
                                    )
                                    IconButton(
                                        onClick = {
                                            val me = firebaseAuth.currentUser?.uid
                                            val chatId = activeChatId
                                            val body = chatDraft.trim()
                                            if (me != null && chatId != null && body.isNotEmpty()) {
                                                val chatRef = firestore.collection("chats").document(chatId)
                                                val messageData = mapOf(
                                                    "senderId" to me,
                                                    "text" to body,
                                                    "createdAt" to com.google.firebase.firestore.FieldValue.serverTimestamp()
                                                )
                                                chatRef.collection("messages").add(messageData)
                                                    .addOnSuccessListener {
                                                        chatRef.set(
                                                            mapOf(
                                                                "lastMessage" to body,
                                                                "lastSenderId" to me,
                                                                "updatedAt" to com.google.firebase.firestore.FieldValue.serverTimestamp()
                                                            ),
                                                            com.google.firebase.firestore.SetOptions.merge()
                                                        )
                                                        chatDraft = ""
                                                    }
                                                    .addOnFailureListener { e -> chatError = e.localizedMessage ?: "Message send failed." }
                                            }
                                        },
                                        enabled = chatDraft.isNotBlank()
                                    ) { Icon(Icons.Default.Send, contentDescription = "Send message", tint = Gold) }
                                }
                                Text("Messages sync live between signed-in members.", color = Muted, fontSize = 11.sp)
                            }
                        }
                        "Moments" -> {
                            Text("MOMENTS", color = Gold, fontWeight = FontWeight.Bold, fontSize = 16.sp)
                            Text("Share a photo or video with EXPOSE AIR members. Moments expire after 24 hours.", color = Muted, fontSize = 12.sp)
                            Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(20.dp)) {
                                Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                    OutlinedTextField(
                                        value = momentCaption,
                                        onValueChange = { momentCaption = it.take(180) },
                                        modifier = Modifier.fillMaxWidth(),
                                        label = { Text("Add a caption (optional)") },
                                        maxLines = 3
                                    )
                                    OutlinedButton(
                                        onClick = { momentPicker.launch(arrayOf("image/*", "video/*")) },
                                        modifier = Modifier.fillMaxWidth()
                                    ) {
                                        Icon(Icons.Default.AddPhotoAlternate, contentDescription = null)
                                        Spacer(Modifier.width(8.dp))
                                        Text(if (selectedMoment == null) "Choose photo or video" else selectedMomentName)
                                    }
                                    Button(
                                        onClick = {
                                            val uid = firebaseAuth.currentUser?.uid
                                            val uri = selectedMoment
                                            if (uid == null || uri == null) {
                                                momentStatus = "Login করুন এবং একটি ছবি বা ভিডিও বেছে নিন।"
                                            } else {
                                                scope.launch {
                                                    try {
                                                        momentStatus = "Uploading your moment…"
                                                        val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                                                            ?: throw IllegalStateException("ফাইল পড়া যায়নি।")
                                                        require(bytes.size <= 50 * 1024 * 1024) { "ফাইল 50 MB-এর মধ্যে হতে হবে।" }
                                                        val mime = context.contentResolver.getType(uri) ?: "application/octet-stream"
                                                        require(mime.startsWith("image/") || mime.startsWith("video/")) { "শুধু ছবি বা ভিডিও দেওয়া যাবে।" }
                                                        val id = java.util.UUID.randomUUID().toString()
                                                        val ext = when {
                                                            mime == "image/jpeg" -> "jpg"
                                                            mime == "image/png" -> "png"
                                                            mime == "image/webp" -> "webp"
                                                            mime == "video/mp4" -> "mp4"
                                                            mime == "video/3gpp" -> "3gp"
                                                            else -> if (mime.startsWith("video/")) "mp4" else "img"
                                                        }
                                                        val remotePath = "moments/$uid/$id.$ext"
                                                        ExposeSupabase.client.storage.from("air-files").upload(remotePath, bytes)
                                                        val user = firebaseAuth.currentUser
                                                        firestore.collection("moments").document(id).set(
                                                            mapOf(
                                                                "ownerId" to uid,
                                                                "ownerName" to (user?.displayName ?: user?.email?.substringBefore("@") ?: "EXPOSE AIR User"),
                                                                "caption" to momentCaption.trim(),
                                                                "fileName" to selectedMomentName,
                                                                "mediaType" to if (mime.startsWith("video/")) "video" else "photo",
                                                                "mimeType" to mime,
                                                                "storagePath" to remotePath,
                                                                "createdAt" to System.currentTimeMillis(),
                                                                "expiresAt" to System.currentTimeMillis() + 24L * 60L * 60L * 1000L
                                                            )
                                                        ).await()
                                                        selectedMoment = null
                                                        selectedMomentName = ""
                                                        momentCaption = ""
                                                        momentStatus = "আপনার Moment 24 ঘণ্টার জন্য শেয়ার হয়েছে।"
                                                    } catch (e: Exception) {
                                                        momentStatus = "Upload failed: ${e.localizedMessage ?: "আবার চেষ্টা করুন।"}"
                                                    }
                                                }
                                            }
                                        },
                                        enabled = selectedMoment != null,
                                        modifier = Modifier.fillMaxWidth(),
                                        colors = ButtonDefaults.buttonColors(containerColor = Gold, contentColor = Navy)
                                    ) { Text("Share Moment") }
                                    if (momentStatus.isNotBlank()) Text(momentStatus, color = Muted, fontSize = 12.sp)
                                }
                            }
                            Text("RECENT MOMENTS", color = Gold, fontWeight = FontWeight.Bold)
                            if (momentPosts.isEmpty()) {
                                FeatureCard("No moments yet", "Be the first to share a photo or video.", Icons.Default.AutoAwesome)
                            } else {
                                momentPosts.forEach { post ->
                                    Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(18.dp)) {
                                        Column(Modifier.fillMaxWidth().padding(14.dp), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                            Row(verticalAlignment = Alignment.CenterVertically) {
                                                Icon(if (post["mediaType"] == "video") Icons.Default.PlayCircle else Icons.Default.Photo, null, tint = Gold)
                                                Spacer(Modifier.width(8.dp))
                                                Text(post["ownerName"] ?: "EXPOSE AIR User", color = Color(0xFF172B4D), fontWeight = FontWeight.Bold)
                                                Spacer(Modifier.weight(1f))
                                                Text(if (post["ownerId"] == firebaseAuth.currentUser?.uid) "You" else "Member", color = Muted, fontSize = 10.sp)
                                            }
                                            Text(post["caption"]?.takeIf { it.isNotBlank() } ?: (post["fileName"] ?: "Shared media"), color = Color(0xFF172B4D))
                                            Text((post["mediaType"] ?: "media").uppercase() + " • Expires in 24 hours", color = Muted, fontSize = 11.sp)
                                            if (post["ownerId"] == firebaseAuth.currentUser?.uid) {
                                                TextButton(onClick = {
                                                    scope.launch {
                                                        try {
                                                            val storagePath = post["storagePath"].orEmpty()
                                                            if (storagePath.isNotBlank()) {
                                                                ExposeSupabase.client.storage.from("air-files").delete(storagePath)
                                                            }
                                                            firestore.collection("moments").document(post["id"]!!).delete().await()
                                                            momentStatus = "Moment and media removed."
                                                        } catch (e: Exception) {
                                                            momentStatus = e.localizedMessage ?: "Could not remove moment."
                                                        }
                                                    }
                                                }) { Text("Delete my moment", color = ExposeRed) }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        "Contacts" -> {
                            Text("Find EXPOSE AIR users by phone number", color = Color(0xFF172B4D), fontWeight = FontWeight.Bold)
                            OutlinedTextField(value = contactPhone, onValueChange = { contactPhone = it.filter { ch -> ch.isDigit() || ch == '+' }.take(16) }, modifier = Modifier.fillMaxWidth(), label = { Text("Phone number (+880...)") }, singleLine = true)
                            Button(onClick = {
                                val number = contactPhone.trim()
                                if (number.length < 10 || !number.startsWith("+")) contactStatus = "Country code সহ সঠিক নম্বর দিন।"
                                else {
                                    contactStatus = "Searching…"
                                    firestore.collection("users").whereEqualTo("phoneNumber", number).limit(10).get()
                                        .addOnSuccessListener { snap ->
                                            contactResults = snap.documents.filter { it.id != firebaseAuth.currentUser?.uid }.map { d -> mapOf("uid" to d.id, "name" to (d.getString("displayName") ?: "EXPOSE AIR User"), "phone" to (d.getString("phoneNumber") ?: number)) }
                                            contactStatus = if (contactResults.isEmpty()) "এই নম্বরে কোনো registered EXPOSE AIR user পাওয়া যায়নি।" else "নিচের user-কে Add Contact করুন।"
                                        }.addOnFailureListener { e -> contactStatus = e.localizedMessage ?: "Search failed. Firestore rules/configuration দেখুন।" }
                                }
                            }, colors = ButtonDefaults.buttonColors(containerColor = Gold, contentColor = Color.White)) { Text("Search user") }
                            if (contactStatus.isNotBlank()) Text(contactStatus, color = Muted, fontSize = 12.sp)
                            contactResults.forEach { result ->
                                Card(colors = CardDefaults.cardColors(containerColor = Panel)) {
                                    Row(Modifier.fillMaxWidth().padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
                                        Column(Modifier.weight(1f)) { Text(result["name"] ?: "User", color = Color(0xFF172B4D), fontWeight = FontWeight.Bold); Text(result["phone"] ?: "", color = Muted, fontSize = 12.sp) }
                                        Button(onClick = {
                                            val uid = firebaseAuth.currentUser?.uid
                                            val target = result["uid"]
                                            if (uid == null) contactStatus = "আগে Phone বা Email দিয়ে sign in করুন।"
                                            else if (target != null) firestore.collection("users").document(uid).collection("contacts").document(target).set(result)
                                                .addOnSuccessListener { contactStatus = "Contact added."; loadExposeContacts(firestore, uid) { savedContacts = it } }
                                                .addOnFailureListener { e -> contactStatus = e.localizedMessage ?: "Could not add contact." }
                                        }, colors = ButtonDefaults.buttonColors(containerColor = Gold)) { Text("Add") }
                                    }
                                }
                            }
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text("MY CONTACTS", color = Gold, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                                TextButton(onClick = { firebaseAuth.currentUser?.uid?.let { loadExposeContacts(firestore, it) { savedContacts = it } } }) { Text("Refresh") }
                            }
                            savedContacts.forEach { contact ->
                                Card(colors = CardDefaults.cardColors(containerColor = Panel)) {
                                    Row(Modifier.fillMaxWidth().padding(14.dp), verticalAlignment = Alignment.CenterVertically) {
                                        Column(Modifier.weight(1f)) { Text(contact["name"] ?: "User", color = Color(0xFF172B4D), fontWeight = FontWeight.SemiBold); Text(contact["phone"] ?: "", color = Muted, fontSize = 12.sp) }
                                        TextButton(onClick = {
                                            val uid = firebaseAuth.currentUser?.uid; val target = contact["uid"]
                                            if (uid != null && target != null) firestore.collection("users").document(uid).collection("contacts").document(target).delete().addOnSuccessListener { loadExposeContacts(firestore, uid) { savedContacts = it } }
                                        }) { Text("Remove", color = ExposeRed) }
                                    }
                                }
                            }
                            Text("নোট: Search-এর জন্য user-কে অন্তত একবার sign in করে profile directory-তে যুক্ত হতে হবে। Contacts Firebase-এ সেভ হয়।", color = Muted, fontSize = 11.sp)
                        }
                        "Calls" -> {
                            FeatureCard("EXPOSE AIR Voice Call", "Internet voice call • WebRTC audio • Firebase live signaling", Icons.Default.Call)
                            if (incomingCallId != null) {
                                Card(colors = CardDefaults.cardColors(containerColor = Color(0xFFEAF2FF)), shape = RoundedCornerShape(18.dp)) {
                                    Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                        Text("INCOMING VOICE CALL", color = Gold, fontWeight = FontWeight.Bold)
                                        Text(incomingCallerName, color = Color(0xFF172B4D), fontWeight = FontWeight.SemiBold)
                                        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                            Button(onClick = { acceptVoiceCall(incomingCallId!!, incomingCallerName) }, colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF168A50))) { Icon(Icons.Default.Call, null); Text("Answer") }
                                            OutlinedButton(onClick = {
                                                val id = incomingCallId!!
                                                scope.launch {
                                                    try { firestore.collection("calls").document(id).update("status", "rejected").await(); incomingCallId = null }
                                                    catch (e: Exception) { callStatus = e.localizedMessage ?: "Reject failed" }
                                                }
                                            }) { Icon(Icons.Default.CallEnd, null); Text("Reject") }
                                        }
                                    }
                                }
                            }
                            if (activeCallId != null) {
                                Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(18.dp)) {
                                    Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                        Text("VOICE CALL", color = Gold, fontWeight = FontWeight.Bold)
                                        Text(activeCallName, color = Color(0xFF172B4D), fontWeight = FontWeight.SemiBold)
                                        Text(callStatus, color = Muted)
                                        Button(onClick = {
                                            scope.launch {
                                                try { activeVoiceCall?.hangup() }
                                                catch (e: Exception) { callStatus = e.localizedMessage ?: "Call end failed" }
                                                activeVoiceCall = null
                                                activeCallId = null
                                            }
                                        }, colors = ButtonDefaults.buttonColors(containerColor = ExposeRed), modifier = Modifier.fillMaxWidth()) {
                                            Icon(Icons.Default.CallEnd, null); Spacer(Modifier.width(8.dp)); Text("End call")
                                        }
                                    }
                                }
                            } else {
                                Text("আপনার সেভ করা Contacts-এ Voice Call করুন:", color = Color(0xFF172B4D), fontWeight = FontWeight.SemiBold)
                                if (savedContacts.isEmpty()) Text("প্রথমে Contacts থেকে EXPOSE AIR ব্যবহারকারী Add করুন।", color = Muted, fontSize = 12.sp)
                                savedContacts.forEach { contact ->
                                    Row(Modifier.fillMaxWidth().background(Panel, RoundedCornerShape(14.dp)).padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
                                        Column(Modifier.weight(1f)) {
                                            Text(contact["name"] ?: "EXPOSE AIR User", color = Color(0xFF172B4D), fontWeight = FontWeight.SemiBold)
                                            Text(contact["phone"] ?: "", color = Muted, fontSize = 11.sp)
                                        }
                                        IconButton(onClick = { requestVoiceCall(contact["uid"] ?: "", contact["name"] ?: "EXPOSE AIR User") }) {
                                            Icon(Icons.Default.Call, contentDescription = "Voice call", tint = Gold)
                                        }
                                    }
                                }
                            }
                            if (callStatus.isNotBlank()) Text(callStatus, color = Muted, fontSize = 12.sp)
                            Text("এটি প্রথম Voice Call ধাপ। ভিডিও, ব্যাকগ্রাউন্ড incoming-call notification এবং TURN relay এখনো যুক্ত হয়নি।", color = Muted, fontSize = 11.sp)
                        }
                        "Files" -> {
                            FeatureCard("Choose and share files", "Select a photo, video or document, then share it using Android's share sheet.", Icons.Default.AttachFile)
                            Button(onClick = { filePicker.launch(arrayOf("image/*", "video/*", "application/*", "text/*")) },
                                colors = ButtonDefaults.buttonColors(containerColor = Gold, contentColor = Navy)) {
                                Icon(Icons.Default.FolderOpen, null); Spacer(Modifier.width(8.dp)); Text("Choose photo / video / file")
                            }
                            if (selectedFile != null) {
                                Text("SELECTED: $selectedFileName", color = Color(0xFF172B4D), fontWeight = FontWeight.SemiBold)
                                Button(onClick = {
                                    val shareIntent = Intent(Intent.ACTION_SEND).apply {
                                        type = context.contentResolver.getType(selectedFile!!) ?: "*/*"
                                        putExtra(Intent.EXTRA_STREAM, selectedFile)
                                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    }
                                    context.startActivity(Intent.createChooser(shareIntent, "Share with"))
                                }, colors = ButtonDefaults.buttonColors(containerColor = Panel, contentColor = Gold)) {
                                    Icon(Icons.Default.Share, null); Spacer(Modifier.width(8.dp)); Text("Share selected file")
                                }
                            }
                            Text("This shares through apps installed on your phone. Direct EXPOSE AIR user-to-user transfer and offline nearby sharing are not connected yet.", color = Muted, fontSize = 12.sp)
                        }
                        "Me", "Profile" -> {
                            ProfilePhotoCard(profilePhotoUri, onPhotoSelected = { uri ->
                                val uid = firebaseAuth.currentUser?.uid
                                if (uid == null) authMessage = "ছবি অ্যাকাউন্টে Sync করতে আগে Login করুন।"
                                else {
                                    authMessage = "Profile photo uploading…"
                                    scope.launch {
                                        try {
                                            val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                                                ?: throw IllegalStateException("ছবি পড়া যায়নি")
                                            require(bytes.size <= 10 * 1024 * 1024) { "ছবির সাইজ 10 MB-এর বেশি হতে পারবে না" }
                                            val remotePath = "profiles/$uid/profile.jpg"
                                            ExposeSupabase.client.storage.from("air-files").upload(remotePath, bytes) { upsert = true }
                                            val cached = java.io.File(context.cacheDir, "expose_profile_$uid.jpg")
                                            cached.writeBytes(bytes)
                                            profilePhotoUri = Uri.fromFile(cached).toString()
                                            profilePrefs.edit().putString("photo_uri", profilePhotoUri).apply()
                                            firestore.collection("users").document(uid).set(mapOf("profilePhotoPath" to remotePath, "updatedAt" to System.currentTimeMillis()), com.google.firebase.firestore.SetOptions.merge()).await()
                                            authMessage = "Profile photo account-এ Sync হয়েছে।"
                                        } catch (e: Exception) { authMessage = "Photo sync failed: ${e.localizedMessage ?: "try again"}" }
                                    }
                                }
                            }, onPhotoRemoved = {
                                val uid = firebaseAuth.currentUser?.uid
                                profilePhotoUri = null
                                profilePrefs.edit().remove("photo_uri").apply()
                                if (uid != null) scope.launch {
                                    try {
                                        ExposeSupabase.client.storage.from("air-files").delete("profiles/$uid/profile.jpg")
                                        firestore.collection("users").document(uid).update(mapOf("profilePhotoPath" to com.google.firebase.firestore.FieldValue.delete())).await()
                                        authMessage = "Profile photo removed."
                                    } catch (e: Exception) { authMessage = "Cloud photo remove failed: ${e.localizedMessage ?: "try again"}" }
                                }
                            })
                            FeatureCard("My Profile", firebaseAuth.currentUser?.email ?: "Your EXPOSE AIR account", Icons.Default.Person)
                            if (signedIn) {
                                Text("You are signed in.", color = Gold, fontWeight = FontWeight.Bold)
                                Button(onClick = {
                                    firebaseAuth.signOut()
                                    signedIn = false
                                    selected = "Chats"
                                    authMessage = "Signed out successfully."
                                }, enabled = !authBusy, colors = ButtonDefaults.buttonColors(containerColor = Gold, contentColor = Navy)) { Text("Sign out") }
                            }
                            if (authMessage.isNotBlank()) Text(authMessage, color = Muted, fontSize = 12.sp)
                        }
                        "Settings" -> {
                            Text("SETTINGS", color = Gold, fontWeight = FontWeight.Bold, fontSize = 16.sp)
                            key(signedIn) {
                                SoundSettingsCard(onSettingsChanged = { values ->
                                    val uid = firebaseAuth.currentUser?.uid
                                    if (uid != null) scope.launch {
                                        try {
                                            firestore.collection("users").document(uid).set(values + mapOf("updatedAt" to System.currentTimeMillis()), com.google.firebase.firestore.SetOptions.merge()).await()
                                        } catch (e: Exception) {
                                            authMessage = "Sound settings sync failed: ${e.localizedMessage ?: "try again"}"
                                        }
                                    }
                                })
                            }
                            Text("PRIVACY & SECURITY", color = Gold, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                            FeatureCard("Private account", "Your account settings are stored under your signed-in account.", Icons.Default.Security)
                            if (authMessage.isNotBlank()) Text(authMessage, color = Muted, fontSize = 12.sp)
                        }
                        else -> {
                            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                FeatureTile("Messages", Icons.Default.Chat, Modifier.weight(1f)) { selected = "Chats" }
                                FeatureTile("Voice call", Icons.Default.Call, Modifier.weight(1f)) { selected = "Calls" }
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                FeatureTile("Share files", Icons.Default.Folder, Modifier.weight(1f)) { selected = "Files" }
                                FeatureTile("Profile", Icons.Default.Person, Modifier.weight(1f)) { selected = "Profile" }
                            }
                        }
                    }
                }
                }
            }
        }
    }
}

@Composable
private fun LoginFirstScreen(
    auth: FirebaseAuth,
    email: String,
    onEmailChange: (String) -> Unit,
    password: String,
    onPasswordChange: (String) -> Unit,
    mode: String,
    onModeChange: (String) -> Unit,
    busy: Boolean,
    onBusyChange: (Boolean) -> Unit,
    status: String,
    onStatusChange: (String) -> Unit
) {
    var fullName by remember { mutableStateOf("") }
    var confirmPassword by remember { mutableStateOf("") }
    var showPassword by remember { mutableStateOf(false) }
    var showConfirmPassword by remember { mutableStateOf(false) }
    val db = remember { FirebaseFirestore.getInstance() }

    fun friendlyAuthError(error: Exception?): String {
        val code = (error as? FirebaseAuthException)?.errorCode ?: ""
        return when (code) {
            "ERROR_INVALID_EMAIL" -> "ইমেইল ঠিকানাটি সঠিক নয়।"
            "ERROR_WRONG_PASSWORD", "ERROR_INVALID_CREDENTIAL" -> "ইমেইল অথবা পাসওয়ার্ড ভুল হয়েছে।"
            "ERROR_USER_NOT_FOUND" -> "এই ইমেইলে কোনো অ্যাকাউন্ট পাওয়া যায়নি।"
            "ERROR_EMAIL_ALREADY_IN_USE" -> "এই ইমেইল দিয়ে আগে থেকেই অ্যাকাউন্ট খোলা আছে।"
            "ERROR_WEAK_PASSWORD" -> "পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে।"
            "ERROR_TOO_MANY_REQUESTS" -> "অনেকবার চেষ্টা হয়েছে। কিছুক্ষণ পর আবার চেষ্টা করুন।"
            "ERROR_NETWORK_REQUEST_FAILED" -> "ইন্টারনেট সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।"
            else -> "কাজটি সম্পন্ন হয়নি। ইমেইল, পাসওয়ার্ড ও ইন্টারনেট সংযোগ পরীক্ষা করুন।"
        }
    }

    Card(
        modifier = Modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = Panel),
        shape = RoundedCornerShape(26.dp),
        elevation = CardDefaults.cardElevation(defaultElevation = 3.dp)
    ) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(20.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Box(
                modifier = Modifier.fillMaxWidth().background(Color(0xFF0A66FF), RoundedCornerShape(22.dp)).padding(20.dp),
                contentAlignment = Alignment.Center
            ) {
                Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Box(Modifier.size(76.dp).background(Color.White, RoundedCornerShape(20.dp)), contentAlignment = Alignment.Center) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text("EX", color = Color(0xFF0A66FF), fontWeight = FontWeight.Black, fontSize = 17.sp)
                            Text("POSE", color = Color(0xFF0A66FF), fontWeight = FontWeight.Black, fontSize = 17.sp)
                        }
                    }
                    Text("EXPOSE AIR", color = Color.White, fontSize = 25.sp, fontWeight = FontWeight.Bold)
                    Text("YOUR CONNECTION. YOUR CONTROL.", color = Color.White.copy(alpha = 0.9f), fontSize = 10.sp, letterSpacing = 1.sp)
                }
            }
            Text(if (mode == "Sign in") "স্বাগতম" else "নতুন অ্যাকাউন্ট খুলুন", color = Color(0xFF172B4D), fontSize = 23.sp, fontWeight = FontWeight.Bold)
            Text(if (mode == "Sign in") "আপনার অ্যাকাউন্টে প্রবেশ করুন।" else "আপনার EXPOSE AIR অ্যাকাউন্ট তৈরি করুন।", color = Muted, fontSize = 13.sp)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                FilterChip(selected = mode == "Sign in", onClick = { onModeChange("Sign in"); onStatusChange("") }, label = { Text("লগইন") })
                FilterChip(selected = mode == "Create account", onClick = { onModeChange("Create account"); onStatusChange("") }, label = { Text("সাইন আপ") })
            }
            if (mode == "Create account") {
                OutlinedTextField(
                    value = fullName, onValueChange = { fullName = it },
                    modifier = Modifier.fillMaxWidth(), label = { Text("আপনার নাম") }, singleLine = true
                )
            }
            OutlinedTextField(
                value = email, onValueChange = onEmailChange,
                modifier = Modifier.fillMaxWidth(), label = { Text("ইমেইল") }, singleLine = true
            )
            OutlinedTextField(
                value = password, onValueChange = onPasswordChange,
                modifier = Modifier.fillMaxWidth(), label = { Text("পাসওয়ার্ড") }, singleLine = true,
                visualTransformation = if (showPassword) androidx.compose.ui.text.input.VisualTransformation.None else PasswordVisualTransformation(),
                trailingIcon = {
                    IconButton(onClick = { showPassword = !showPassword }) {
                        Icon(if (showPassword) Icons.Default.VisibilityOff else Icons.Default.Visibility, contentDescription = "পাসওয়ার্ড দেখুন")
                    }
                }
            )
            if (mode == "Create account") {
                OutlinedTextField(
                    value = confirmPassword, onValueChange = { confirmPassword = it },
                    modifier = Modifier.fillMaxWidth(), label = { Text("পাসওয়ার্ড নিশ্চিত করুন") }, singleLine = true,
                    visualTransformation = if (showConfirmPassword) androidx.compose.ui.text.input.VisualTransformation.None else PasswordVisualTransformation(),
                    trailingIcon = {
                        IconButton(onClick = { showConfirmPassword = !showConfirmPassword }) {
                            Icon(if (showConfirmPassword) Icons.Default.VisibilityOff else Icons.Default.Visibility, contentDescription = "পাসওয়ার্ড দেখুন")
                        }
                    }
                )
            }
            Button(
                onClick = {
                    val cleanEmail = email.trim()
                    when {
                        !android.util.Patterns.EMAIL_ADDRESS.matcher(cleanEmail).matches() ->
                            onStatusChange("সঠিক ইমেইল ঠিকানা লিখুন।")
                        password.length < 6 ->
                            onStatusChange("পাসওয়ার্ড কমপক্ষে ৬ অক্ষরের হতে হবে।")
                        mode == "Create account" && fullName.trim().isBlank() ->
                            onStatusChange("আপনার নাম লিখুন।")
                        mode == "Create account" && password != confirmPassword ->
                            onStatusChange("দুইটি পাসওয়ার্ড মিলছে না।")
                        else -> {
                            onBusyChange(true)
                            onStatusChange("একটু অপেক্ষা করুন…")
                            if (mode == "Sign in") {
                                auth.signInWithEmailAndPassword(cleanEmail, password).addOnCompleteListener { result ->
                                    onBusyChange(false)
                                    onStatusChange(if (result.isSuccessful) "লগইন সফল হয়েছে।" else friendlyAuthError(result.exception))
                                }
                            } else {
                                auth.createUserWithEmailAndPassword(cleanEmail, password).addOnCompleteListener { result ->
                                    val user = if (result.isSuccessful) result.result?.user else null
                                    if (!result.isSuccessful || user == null) {
                                        onBusyChange(false)
                                        onStatusChange(friendlyAuthError(result.exception))
                                    } else {
                                        val profile = mapOf(
                                            "uid" to user.uid,
                                            "name" to fullName.trim(),
                                            "displayName" to fullName.trim(),
                                            "email" to cleanEmail,
                                            "createdAt" to com.google.firebase.firestore.FieldValue.serverTimestamp()
                                        )
                                        db.collection("users").document(user.uid).set(profile, com.google.firebase.firestore.SetOptions.merge())
                                            .addOnCompleteListener { saveResult ->
                                                onBusyChange(false)
                                                onStatusChange(if (saveResult.isSuccessful) "অ্যাকাউন্ট তৈরি হয়েছে।" else "অ্যাকাউন্ট হয়েছে, তবে প্রোফাইল সংরক্ষণ হয়নি। আবার চেষ্টা করুন।")
                                            }
                                    }
                                }
                            }
                        }
                    }
                },
                enabled = !busy,
                modifier = Modifier.fillMaxWidth(),
                colors = ButtonDefaults.buttonColors(containerColor = Gold, contentColor = Color.White)
            ) {
                if (busy) CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp)
                else Text(if (mode == "Sign in") "লগইন" else "অ্যাকাউন্ট তৈরি করুন")
            }
            if (mode == "Sign in") {
                TextButton(
                    enabled = !busy && email.trim().isNotBlank(),
                    onClick = {
                        val cleanEmail = email.trim()
                        if (!android.util.Patterns.EMAIL_ADDRESS.matcher(cleanEmail).matches()) {
                            onStatusChange("আগে সঠিক ইমেইল ঠিকানা লিখুন।")
                        } else {
                            onBusyChange(true)
                            auth.sendPasswordResetEmail(cleanEmail).addOnCompleteListener { result ->
                                onBusyChange(false)
                                onStatusChange(if (result.isSuccessful) "পাসওয়ার্ড রিসেটের লিংক ইমেইলে পাঠানো হয়েছে।" else friendlyAuthError(result.exception))
                            }
                        }
                    }
                ) { Text("পাসওয়ার্ড ভুলে গেছেন?", color = Gold) }
            }
            if (status.isNotBlank()) {
                Text(status, color = if (status.contains("সফল") || status.contains("তৈরি হয়েছে") || status.contains("পাঠানো হয়েছে")) Gold else Muted, fontSize = 12.sp)
            }
            Text("আপনার অ্যাকাউন্ট ও কথোপকথন ব্যক্তিগত থাকবে।", color = Muted, fontSize = 11.sp)
        }
    }
}

private fun loadExposeContacts(db: FirebaseFirestore, uid: String, onLoaded: (List<Map<String, String>>) -> Unit) {
    db.collection("users").document(uid).collection("contacts").get().addOnSuccessListener { snap ->
        onLoaded(snap.documents.map { d -> mapOf("uid" to d.id, "name" to (d.getString("name") ?: "EXPOSE AIR User"), "phone" to (d.getString("phone") ?: "")) })
    }
}

@Composable
private fun ProfilePhotoCard(photoUri: String?, onPhotoSelected: (Uri) -> Unit, onPhotoRemoved: () -> Unit) {
    val context = LocalContext.current
    val picker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null) { try { context.contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION) } catch (_: Exception) { }; onPhotoSelected(uri) }
    }
    val bitmap = remember(photoUri) {
        if (photoUri == null) null else try { context.contentResolver.openInputStream(Uri.parse(photoUri))?.use { BitmapFactory.decodeStream(it)?.asImageBitmap() } } catch (_: Exception) { null }
    }
    Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(20.dp)) {
        Column(Modifier.fillMaxWidth().padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
            if (bitmap != null) Image(bitmap = bitmap, contentDescription = "Profile photo", modifier = Modifier.size(104.dp).background(Navy, CircleShape))
            else Box(Modifier.size(104.dp).background(Navy, CircleShape), contentAlignment = Alignment.Center) { Icon(Icons.Default.Person, null, tint = Gold, modifier = Modifier.size(56.dp)) }
            Text("PROFILE PHOTO", color = Color(0xFF172B4D), fontWeight = FontWeight.Bold)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(onClick = { picker.launch(arrayOf("image/*")) }, colors = ButtonDefaults.buttonColors(containerColor = Gold)) { Text(if (photoUri == null) "Choose photo" else "Change photo") }
                if (photoUri != null) TextButton(onClick = onPhotoRemoved) { Text("Remove", color = ExposeRed) }
            }
            Text("Login থাকলে ছবিটি আপনার Private Account Storage-এ Sync হবে।", color = Muted, fontSize = 11.sp)
        }
    }
}

@Composable
private fun FeatureCard(title: String, detail: String, icon: androidx.compose.ui.graphics.vector.ImageVector) {
    Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(20.dp)) {
        Row(Modifier.padding(18.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(icon, null, tint = Gold, modifier = Modifier.size(34.dp))
            Spacer(Modifier.width(14.dp))
            Column {
                Text(title, color = Color(0xFF172B4D), fontWeight = FontWeight.Bold)
                Text(detail, color = Muted, fontSize = 12.sp)
            }
        }
    }
}

@Composable
private fun FeatureTile(title: String, icon: androidx.compose.ui.graphics.vector.ImageVector, modifier: Modifier, onClick: () -> Unit) {
    Card(
        onClick = onClick, modifier = modifier,
        colors = CardDefaults.cardColors(containerColor = Panel),
        shape = RoundedCornerShape(20.dp)
    ) {
        Column(Modifier.fillMaxWidth().padding(18.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Icon(icon, null, tint = Gold, modifier = Modifier.size(28.dp))
            Spacer(Modifier.height(9.dp))
            Text(title, color = Color(0xFF172B4D), fontWeight = FontWeight.SemiBold, fontSize = 13.sp)
        }
    }
}


@Composable
private fun PhoneOtpLoginPanel(auth: FirebaseAuth) {
    val context = LocalContext.current
    val directory = remember { FirebaseFirestore.getInstance() }
    var phone by remember { mutableStateOf("+880") }
    var otp by remember { mutableStateOf("") }
    var verificationId by remember { mutableStateOf<String?>(null) }
    var message by remember { mutableStateOf("") }
    var busy by remember { mutableStateOf(false) }

    val callbacks = remember(auth) {
        object : PhoneAuthProvider.OnVerificationStateChangedCallbacks() {
            override fun onVerificationCompleted(credential: PhoneAuthCredential) {
                auth.signInWithCredential(credential).addOnCompleteListener { task ->
                    busy = false
                    message = if (task.isSuccessful) {
                        auth.currentUser?.let { user -> directory.collection("users").document(user.uid).set(mapOf("uid" to user.uid, "phoneNumber" to (user.phoneNumber ?: phone), "displayName" to (user.displayName ?: "EXPOSE AIR User"))) }
                        "Phone number verified. Signed in successfully."
                    } else task.exception?.localizedMessage ?: "Phone sign-in failed."
                }
            }
            override fun onVerificationFailed(e: com.google.firebase.FirebaseException) {
                busy = false
                message = e.localizedMessage ?: "OTP could not be sent. Check Firebase Phone settings."
            }
            override fun onCodeSent(id: String, token: PhoneAuthProvider.ForceResendingToken) {
                verificationId = id
                busy = false
                message = "OTP sent. Enter the 6-digit code."
            }
        }
    }

    Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(20.dp)) {
        Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("PHONE NUMBER LOGIN / SIGNUP", color = Color(0xFF172B4D), fontWeight = FontWeight.Bold)
            Text("Country code সহ নম্বর লিখুন, যেমন +8801XXXXXXXXX", color = Muted, fontSize = 12.sp)
            OutlinedTextField(
                value = phone, onValueChange = { phone = it.filter { ch -> ch.isDigit() || ch == '+' }.take(16) },
                modifier = Modifier.fillMaxWidth(), label = { Text("Phone number") }, singleLine = true
            )
            if (verificationId == null) {
                Button(
                    onClick = {
                        val activity = context as? Activity
                        if (activity == null) {
                            message = "Please open this screen inside EXPOSE AIR."
                        } else if (!phone.startsWith("+") || phone.length < 10) {
                            message = "Enter a valid phone number with country code."
                        } else {
                            busy = true
                            message = "Sending OTP…"
                            val options = PhoneAuthOptions.newBuilder(auth)
                                .setPhoneNumber(phone)
                                .setTimeout(60L, TimeUnit.SECONDS)
                                .setActivity(activity)
                                .setCallbacks(callbacks)
                                .build()
                            PhoneAuthProvider.verifyPhoneNumber(options)
                        }
                    },
                    enabled = !busy,
                    colors = ButtonDefaults.buttonColors(containerColor = Gold, contentColor = Color.White)
                ) { Text(if (busy) "Please wait…" else "Send OTP") }
            } else {
                OutlinedTextField(
                    value = otp, onValueChange = { otp = it.filter(Char::isDigit).take(6) },
                    modifier = Modifier.fillMaxWidth(), label = { Text("6-digit OTP") }, singleLine = true
                )
                Button(
                    onClick = {
                        val id = verificationId
                        if (id != null && otp.length == 6) {
                            busy = true
                            val credential = PhoneAuthProvider.getCredential(id, otp)
                            auth.signInWithCredential(credential).addOnCompleteListener { task ->
                                busy = false
                                message = if (task.isSuccessful) {
                                    auth.currentUser?.let { user -> directory.collection("users").document(user.uid).set(mapOf("uid" to user.uid, "phoneNumber" to (user.phoneNumber ?: phone), "displayName" to (user.displayName ?: "EXPOSE AIR User"))) }
                                    "Phone verified. Signed in successfully."
                                } else task.exception?.localizedMessage ?: "OTP verification failed."
                            }
                        } else message = "Enter the 6-digit OTP."
                    },
                    enabled = !busy,
                    colors = ButtonDefaults.buttonColors(containerColor = Gold, contentColor = Color.White)
                ) { Text(if (busy) "Verifying…" else "Verify OTP / Sign in") }
                TextButton(onClick = { verificationId = null; otp = ""; message = "" }) { Text("Change phone number") }
            }
            if (message.isNotBlank()) Text(message, color = Muted, fontSize = 12.sp)
        }
    }
}


@Composable
private fun SoundSettingsCard(onSettingsChanged: (Map<String, Any>) -> Unit) {
    val context = LocalContext.current
    val prefs = remember { context.getSharedPreferences("expose_air_sound", android.content.Context.MODE_PRIVATE) }
    var notifications by remember { mutableStateOf(prefs.getBoolean("notifications", true)) }
    var messageTone by remember { mutableStateOf(prefs.getBoolean("message_tone", true)) }
    var callTone by remember { mutableStateOf(prefs.getBoolean("call_tone", true)) }
    var toneStyle by remember { mutableStateOf(prefs.getString("tone_style", "EXPOSE Signature") ?: "EXPOSE Signature") }
    fun persist() {
        onSettingsChanged(
            mapOf(
                "toneNotifications" to notifications,
                "toneMessage" to messageTone,
                "toneCall" to callTone,
                "toneStyle" to toneStyle
            )
        )
    }
    Card(colors = CardDefaults.cardColors(containerColor = Panel), shape = RoundedCornerShape(20.dp)) {
        Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("SOUND & NOTIFICATIONS", color = Color(0xFF172B4D), fontWeight = FontWeight.Bold)
            Text("EXPOSE AIR Signature Tone", color = Gold, fontWeight = FontWeight.SemiBold)
            Text("আপনার সাউন্ড পছন্দ Login করা অ্যাকাউন্টে Sync হবে।", color = Muted, fontSize = 12.sp)
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) { Text("Notifications", color = Color(0xFF172B4D)); Text("নোটিফিকেশন সাউন্ড পছন্দ", color = Muted, fontSize = 11.sp) }
                Switch(checked = notifications, onCheckedChange = { notifications = it; prefs.edit().putBoolean("notifications", it).apply(); persist() })
            }
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) { Text("Message tone", color = Color(0xFF172B4D)); Text("মেসেজের টোন", color = Muted, fontSize = 11.sp) }
                Switch(checked = messageTone, onCheckedChange = { messageTone = it; prefs.edit().putBoolean("message_tone", it).apply(); persist() })
            }
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) { Text("Call ringtone", color = Color(0xFF172B4D)); Text("কলের রিংটোন", color = Muted, fontSize = 11.sp) }
                Switch(checked = callTone, onCheckedChange = { callTone = it; prefs.edit().putBoolean("call_tone", it).apply(); persist() })
            }
            Text("Tone style", color = Color(0xFF172B4D), fontWeight = FontWeight.SemiBold)
            listOf("EXPOSE Signature", "EXPOSE Soft", "EXPOSE Pulse").forEach { style ->
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    RadioButton(selected = toneStyle == style, onClick = {
                        toneStyle = style
                        prefs.edit().putString("tone_style", style).apply()
                        persist()
                    })
                    Text(style, color = Color(0xFF172B4D), modifier = Modifier.weight(1f))
                    if (toneStyle == style) Text("Selected", color = Gold, fontSize = 11.sp)
                }
            }
            OutlinedButton(onClick = { playExposeSignatureTone(toneStyle) }, modifier = Modifier.fillMaxWidth()) {
                Icon(Icons.Default.VolumeUp, contentDescription = null)
                Spacer(Modifier.width(8.dp))
                Text("Preview EXPOSE tone")
            }
            Text("Cloud Sync ব্যবহার করতে Login থাকতে হবে। Push notification ও incoming call delivery-তে এই tone প্রয়োগ আলাদা ধাপ।", color = Muted, fontSize = 11.sp)
        }
    }
}

private fun playExposeSignatureTone(style: String) {
    Thread {
        try {
            val sampleRate = 22050
            val notes = when (style) {
                "EXPOSE Soft" -> listOf(523.25, 659.25, 783.99)
                "EXPOSE Pulse" -> listOf(659.25, 659.25, 987.77)
                else -> listOf(659.25, 783.99, 987.77, 783.99)
            }
            val segmentSamples = sampleRate / 5
            val gapSamples = sampleRate / 30
            val pcm = ShortArray(notes.size * (segmentSamples + gapSamples))
            var offset = 0
            notes.forEach { frequency ->
                repeat(segmentSamples) { i ->
                    val envelope = minOf(1.0, i / 500.0, (segmentSamples - i) / 700.0).coerceAtLeast(0.0)
                    val sample = (kotlin.math.sin(2.0 * Math.PI * frequency * i / sampleRate) * envelope * 8500).toInt()
                    pcm[offset++] = sample.toShort()
                }
                repeat(gapSamples) { pcm[offset++] = 0 }
            }
            val track = AudioTrack.Builder()
                .setAudioAttributes(AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
                .setAudioFormat(AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT).setSampleRate(sampleRate).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
                .setBufferSizeInBytes(pcm.size * 2)
                .setTransferMode(AudioTrack.MODE_STATIC)
                .build()
            track.write(pcm, 0, pcm.size)
            track.play()
            Thread.sleep((pcm.size * 1000L / sampleRate) + 150L)
            track.stop()
            track.release()
        } catch (_: Exception) { }
    }.start()
}

private fun createExposeAirMessageChannel(context: android.content.Context) {
    if (android.os.Build.VERSION.SDK_INT < 26) return
    val manager = context.getSystemService(android.content.Context.NOTIFICATION_SERVICE) as NotificationManager
    if (manager.getNotificationChannel("expose_air_messages_v1") != null) return
    val sound = Uri.parse("android.resource://" + context.packageName + "/" + R.raw.expose_notification)
    val audio = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
    val channel = NotificationChannel("expose_air_messages_v1", "EXPOSE AIR Messages", NotificationManager.IMPORTANCE_HIGH)
    channel.description = "New EXPOSE AIR message alerts"
    channel.setSound(sound, audio)
    channel.enableVibration(true)
    manager.createNotificationChannel(channel)
}