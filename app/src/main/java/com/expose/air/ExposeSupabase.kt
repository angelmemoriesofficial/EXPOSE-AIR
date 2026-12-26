package com.expose.air

import io.github.jan.supabase.createSupabaseClient
import io.github.jan.supabase.plugins.SupabasePlugin
import io.github.jan.supabase.auth.Auth
import io.github.jan.supabase.postgrest.Postgrest
import io.github.jan.supabase.realtime.Realtime
import io.github.jan.supabase.storage.Storage

/**
 * EXPOSE AIR Supabase client.
 * The publishable key is designed for client apps; protect every table and bucket with RLS.
 * Never place a service-role/secret key in this Android application.
 */
object ExposeSupabase {
    const val PROJECT_URL = "https://dzbsgsvddposiekfbuyb.supabase.co"
    private const val PUBLISHABLE_KEY = "sb_publishable__GdeqrjiiJE6j47BEk0kYw_vZU0U4EL"

    val client = createSupabaseClient(
        supabaseUrl = PROJECT_URL,
        supabaseKey = PUBLISHABLE_KEY
    ) {
        install(Auth)
        install(Postgrest)
        install(Realtime)
        install(Storage)
    }
}
