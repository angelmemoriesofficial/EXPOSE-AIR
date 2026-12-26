# EXPOSE AIR

An Android communication app starter from EXPOSE.

## Product direction
- Chat and messaging
- Voice and video calling
- Photo, video and file sharing
- Online communication with an offline-first message queue
- Research track for nearby-device connectivity / mesh relaying

## Current repository state
This is the first Android app shell: a Royal Blue + Gold Compose interface with Home, Chats, Calls, Files and Profile sections. The Chats screen currently demonstrates a temporary in-memory queue only. No real account system, network messaging, call service, file transfer or offline mesh is connected yet.

The previous IPTV playlist is preserved at `combined.m3u` as a legacy file; it is not used by the app.

## Build
Open this repository in Android Studio (Hedgehog or newer), install Android SDK 35 and JDK 17, then sync Gradle and run the `app` configuration on an Android device or emulator.

## Offline range note
A 5 km offline range cannot be guaranteed by a normal phone-to-phone Bluetooth or Wi-Fi connection. A future mesh implementation would depend on supported radios, device models, relay density, obstacles and Android background-execution limits. Online calls and offline message queuing are separate development tasks.

## Package
`com.expose.air`
