package com.expose.air

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

class ExposeAirMessagingService : FirebaseMessagingService() {
    override fun onNewToken(token: String) {
        super.onNewToken(token)
        val uid = FirebaseAuth.getInstance().currentUser?.uid ?: return
        FirebaseFirestore.getInstance().collection("users").document(uid)
            .collection("deviceTokens").document(token)
            .set(mapOf("token" to token, "platform" to "android", "updatedAt" to System.currentTimeMillis()))
    }

    override fun onMessageReceived(message: RemoteMessage) {
        super.onMessageReceived(message)
        val prefs = getSharedPreferences("expose_air_sound", Context.MODE_PRIVATE)
        if (!prefs.getBoolean("notifications", true) || !prefs.getBoolean("message_tone", true)) return
        createMessageChannel()
        val title = message.data["title"] ?: message.notification?.title ?: "EXPOSE AIR"
        val body = message.data["body"] ?: message.notification?.body ?: "You have a new message"
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, MESSAGE_CHANNEL_ID) else Notification.Builder(this)
        val notification = builder.setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(title).setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body)).setAutoCancel(true).build()
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.notify((System.currentTimeMillis() % Int.MAX_VALUE).toInt(), notification)
    }

    private fun createMessageChannel() {
        if (Build.VERSION.SDK_INT < 26) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (manager.getNotificationChannel(MESSAGE_CHANNEL_ID) != null) return
        val sound = Uri.parse("android.resource://" + packageName + "/" + R.raw.expose_notification)
        val audio = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
        val channel = NotificationChannel(MESSAGE_CHANNEL_ID, "EXPOSE AIR Messages", NotificationManager.IMPORTANCE_HIGH)
        channel.description = "New EXPOSE AIR message alerts"
        channel.setSound(sound, audio)
        channel.enableVibration(true)
        manager.createNotificationChannel(channel)
    }

    companion object { const val MESSAGE_CHANNEL_ID = "expose_air_messages_v1" }
}