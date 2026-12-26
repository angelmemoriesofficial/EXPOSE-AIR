# EXPOSE AIR Firebase setup

The Flutter app now uses Firebase Authentication and Cloud Firestore for user discovery and private one-to-one text messages.

## One-time Firebase Console setup

1. Open the **EXPOSE AIR** Firebase project using the Google account that owns it.
2. Open **Build → Firestore Database → Create database**.
3. Choose **Start in production mode**. Select a nearby region (for example, asia-south1) carefully; the database region cannot be changed later.
4. After creation, open **Firestore Database → Rules**.
5. Copy the complete contents of the repository file `firestore.rules` into the Rules editor and press **Publish**.
6. Keep **Authentication → Sign-in method → Email/Password** enabled.

## Current implemented features

- Email/password account registration, sign-in and password reset.
- User profile records in the `users` collection.
- Find registered users by name or email.
- Private one-to-one text conversations in `chats/{chatId}/messages`.
- Real-time message and conversation updates.
- Firestore rules restrict each chat to its two members.

## Not yet connected

- Google sign-in still needs an Android OAuth client and SHA fingerprints in Firebase.
- Photo/video sharing needs Firebase Storage and Android media permissions.
- Push notifications need Firebase Cloud Messaging setup.
- Real audio/video calls need a calling provider and its credentials.

Do not publish test/open database rules. Do not put private service credentials in the Flutter app or Git repository.
