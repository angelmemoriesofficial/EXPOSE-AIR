# EXPOSE AIR Firebase setup

The Flutter app uses Firebase Authentication and Cloud Firestore for accounts, profiles, chats, groups, stories, and call records.

## One-time Firebase Console setup

1. Open the **EXPOSE AIR** Firebase project.
2. Open **Build → Firestore Database → Create database** if it does not already exist.
3. Choose **Production mode** and a nearby region. The database region cannot be changed later.
4. Open **Firestore Database → Rules**.
5. Copy the complete contents of the repository file `firestore.rules` into the Rules editor and press **Publish**.
6. Keep **Authentication → Sign-in method → Email/Password** enabled.

## Current app features

- Email/password registration, sign-in and password reset.
- Editable display name and profile.
- Search registered users by name or email.
- Real-time one-to-one messages and group conversations.
- Photo, file and voice-message upload controls in chat.
- Audio message playback and opening shared files.
- 24-hour image stories.
- Account privacy and notification preference controls.
- Android microphone and media permissions are added by the APK workflow.

## Important: Storage billing requirement

Photo, file, voice-message and story uploads use Firebase Cloud Storage. **As of 3 February 2026, Firebase Cloud Storage requires the Blaze pay-as-you-go plan; it is not available on Spark-only projects.** Blaze still has no-cost usage quotas, but requires a linked Cloud Billing account and can charge for usage beyond applicable free quotas. Do not upgrade unless you accept that billing requirement. See the official Firebase notice:
https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024

If the project must remain strictly on Spark, media uploads cannot work through Firebase Storage. Text chat and other Firestore/Auth features can remain on the no-cost plan. The app will show an upload error if Storage is unavailable.

## Storage rules

If the project is on Blaze and Storage is enabled, open **Storage → Rules** and publish the complete contents of the repository file `storage.rules`. These rules restrict chat media to chat members and story uploads to their owner.

## Still requiring external setup or further implementation

- Reliable live audio/video calling needs WebRTC media transport, incoming-call delivery, and TURN relay credentials. A Firestore call record alone is not a working call.
- Push notifications need Firebase Cloud Messaging setup and delivery configuration.
- Google sign-in needs the correct Android OAuth SHA fingerprints and provider configuration.

Never publish open database/storage rules or put service-role/private credentials in the mobile app.
