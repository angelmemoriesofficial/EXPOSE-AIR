# EXPOSE AIR — Flutter Stage 1

This branch starts a clean Flutter Android client without replacing the existing Kotlin/Supabase starter on `main`.

## Stage 1 scope
- Chats screen with story strip and sample conversations
- Contacts screen with Contacts / Groups / Discover tabs and A–Z index
- Calls screen with All / Missed / Outgoing filters
- Me / Profile screen with settings entries
- Chat room preview with local-only sample messages
- Audio/video call layout preview

**Important:** Stage 1 is a UI prototype. Login, remote messages, file upload, stories, notifications and real WebRTC calls are not connected yet. No real contacts or messages are accessed.

## Build APK online from a phone
1. Open this repository on GitHub and select branch `flutter-stage1`.
2. Open the **Actions** tab.
3. Select **EXPOSE AIR Flutter APK**.
4. Tap **Run workflow** if it has not started automatically.
5. Open the completed run, scroll to **Artifacts**, and download `expose-air-stage1-apk`.
6. Extract the ZIP on your Android phone and install `app-release.apk`. If Android asks, allow installation from that browser/file manager.

The APK is a release build. This workflow is free within GitHub Actions usage limits for a public repository; usage limits and artifact retention can change.

## Local build
From this directory: `flutter pub get` then `flutter build apk --release`.

## Next stages
Do not start Stage 2 until the owner has tested Stage 1 and approved the screens.

Android platform scaffolding is generated automatically by the GitHub Actions APK workflow before release builds.

Build trigger refresh: workflow is registered on the repository default branch; this update requests a fresh Stage 1 build.
