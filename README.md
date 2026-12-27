# EXPOSE AIR

Native Android application built with Kotlin and Jetpack Compose.

## Build APK
Push to `main` or manually run the GitHub Actions workflow named **Build APK**.
Download the `expose-air-apk` artifact from the completed run.

## Supabase configuration
Set the Supabase project URL and anon/public key in
`app/src/main/java/air/expose/Api.kt`. Never put a service_role key in the app.
Apply the SQL files in `supabase/migrations` in timestamp order.
The app reads and updates `public.profiles.display_name`.
