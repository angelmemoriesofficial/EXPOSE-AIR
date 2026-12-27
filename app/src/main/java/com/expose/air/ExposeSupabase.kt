package com.expose.air

import com.google.firebase.auth.FirebaseAuth
import kotlinx.coroutines.tasks.await
import io.github.jan.supabase.createSupabaseClient
import io.github.jan.supabase.postgrest.Postgrest
import io.github.jan.supabase.realtime.Realtime
import io.github.jan.supabase.storage.Storage

/**
 * EXPOSE AIR Supabase client authenticated with the current Firebase user.
 * The publishable key is safe for client apps; all database/storage access
 * must remain protected by Firebase third-party auth integration and RLS.
 */
object ExposeSupabase {
    const val PROJECT_URL = "https://dzbsgsvddposiekfbuyb.supabase.co"
    private const val PUBLISHABLE_KEY = "sb_publishable__GdeqrjiiJE6j47BEk0kYw_vZU0U4EL"

    val client = createSupabaseClient(
        supabaseUrl = PROJECT_URL,
        supabaseKey = PUBLISHABLE_KEY
    ) {
        // Firebase remains the app's only sign-in provider.
        // Supabase Auth must not be installed when using a third-party accessToken.
        accessToken = {
            FirebaseAuth.getInstance().currentUser
                ?.getIdToken(false)
                ?.await()
                ?.token
        }
        install(Postgrest)
        install(Realtime)
        install(Storage)
    }
}
