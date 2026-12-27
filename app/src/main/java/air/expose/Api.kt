package air.expose

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

// Supabase publishable key. Never use service_role here.
const val BASE = "https://dzbsgsvddposiekfbuyb.supabase.co"
const val KEY = "sb_publishable__GdeqrjiiJE6j47BEk0kYw_vZU0U4EL"

class Api(context: Context) {
    private val prefs = context.getSharedPreferences("session", Context.MODE_PRIVATE)
    private var token = ""
    val loggedIn get() = prefs.contains("refresh")
    val myId get() = prefs.getString("uid", "")!!

    private fun call(path: String, body: JSONObject? = null, method: String = "GET"): String {
        val c = URL(BASE + path).openConnection() as HttpURLConnection
        c.connectTimeout = 15000
        c.readTimeout = 15000
        c.setRequestProperty("apikey", KEY)
        c.setRequestProperty("Content-Type", "application/json")
        if (token.isNotEmpty()) c.setRequestProperty("Authorization", "Bearer $token")
        c.requestMethod = method
        if (body != null) {
            c.doOutput = true
            c.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
        }
        val code = c.responseCode
        val ok = code in 200..299
        val text = (if (ok) c.inputStream else c.errorStream)?.bufferedReader()?.use { it.readText() } ?: ""
        c.disconnect()
        if (!ok) throw Exception(text.ifEmpty { "Error $code" })
        return text
    }

    private fun save(res: String) {
        val j = JSONObject(res)
        val access = j.optString("access_token")
        val refresh = j.optString("refresh_token")
        val user = j.optJSONObject("user")
        if (access.isBlank() || refresh.isBlank() || user == null || user.optString("id").isBlank()) {
            throw Exception("Login session পাওয়া যায়নি। ইমেইল কনফার্ম করে আবার Log in করুন।")
        }
        token = access
        prefs.edit().putString("refresh", refresh)
            .putString("uid", user.getString("id")).apply()
    }

    fun signUp(email: String, pass: String, name: String) {
        token = ""
        val response = call("/auth/v1/signup", JSONObject().put("email", email).put("password", pass)
            .put("data", JSONObject().put("name", name)), "POST")
        val j = JSONObject(response)
        if (j.optString("access_token").isBlank()) {
            throw Exception("Account তৈরি হয়েছে। আপনার ইমেইলে Supabase confirmation link পাঠানো হয়েছে। ইমেইল কনফার্ম করে তারপর Log in করুন।")
        }
        save(response)
    }

    fun login(email: String, pass: String) {
        token = ""
        save(call("/auth/v1/token?grant_type=password",
            JSONObject().put("email", email).put("password", pass), "POST"))
    }

    private fun refresh() {
        token = ""
        save(call("/auth/v1/token?grant_type=refresh_token",
            JSONObject().put("refresh_token", prefs.getString("refresh", "")), "POST"))
    }

    fun profiles(): List<Pair<String, String>> {
        refresh()
        val a = JSONArray(call("/rest/v1/profiles?select=id,display_name&order=display_name"))
        return List(a.length()) {
            a.getJSONObject(it).run { getString("id") to optString("display_name", "User") }
        }
    }

    fun myProfile(): JSONObject {
        refresh()
        val rows = JSONArray(call("/rest/v1/profiles?id=eq.$myId&select=display_name,about,notification_tone,call_ringtone"))
        return if (rows.length() > 0) rows.getJSONObject(0) else JSONObject()
    }

    fun saveProfile(name: String, about: String, notificationTone: String, callRingtone: String) {
        refresh()
        val body = JSONObject().put("display_name", name).put("about", about)
            .put("notification_tone", notificationTone).put("call_ringtone", callRingtone)
        call("/rest/v1/profiles?id=eq.$myId", body, "PATCH")
    }

    fun logout() {
        token = ""
        prefs.edit().clear().apply()
    }
}
