# EXPOSE AIR

A cross-platform communication product, beginning with an Android app.

## Product direction
- Account sign-up and sign-in
- One-to-one and group chat with realtime delivery
- Voice and video calling
- Photo, video and file sharing
- Online communication with an offline-first message queue
- Research track for nearby-device connectivity / mesh relaying
- Planned clients: Android, iOS, Windows, macOS, Linux and Web

## Android app
The current Android starter uses Kotlin and Jetpack Compose with a Royal Blue + Gold interface. It includes Home, Chats, Calls, Files and Profile sections, persistent local message drafts, Android file selection/sharing and the phone dialer handoff.

The Supabase Kotlin client is configured in `app/src/main/java/com/expose/air/ExposeSupabase.kt`. It uses the project URL and a publishable client key. Never put a Supabase secret/service-role key or database password in a client app.

## Supabase setup
The initial secure schema is in `supabase/migrations/202612260001_expose_air_initial_schema.sql`.

The project owner confirmed that the migration was applied and verified that the `profiles`, `conversations`, `conversation_members` and `messages` tables exist with Row Level Security enabled, and that the private `air-files` bucket exists.

The migration also configures membership-based message access and Realtime for messages. Review policies and database changes before applying any future migration.

## Build
Open this repository in Android Studio, install Android SDK 35 and JDK 17, then sync Gradle and run the `app` configuration on an Android device or emulator. GitHub Actions builds a debug APK on pushes to the main branch.

## Offline range note
A 5 km offline range cannot be guaranteed by a normal phone-to-phone Bluetooth or Wi-Fi connection. A future mesh implementation would depend on supported radios, device models, relay density, obstacles and Android background-execution limits. Online calls and offline message queuing are separate development tasks.

## Package
`com.expose.air`

## EXPOSE AIR Messenger UI

The Android app now uses an imo-inspired blue-and-white messenger layout with Moments, a recent-contacts chat list, and four bottom tabs: Chats, Contacts, Calls, and Me. EXPOSE AIR branding is retained, including the red X.
