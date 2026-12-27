# EXPOSE AIR push sender setup

The function is committed but is **not deployed or active** until the project secrets below are added and the function is deployed.

## Supabase secrets

In Supabase Dashboard > Project Settings > Edge Functions > Secrets, add:

- `FIREBASE_PROJECT_ID` = `expose-air`
- `FIREBASE_SERVICE_ACCOUNT_JSON` = the complete Firebase service-account JSON contents
- `SUPABASE_SERVICE_ROLE_KEY` = this project's service-role key

`SUPABASE_URL` is normally supplied automatically to Edge Functions. If it is absent, add it with the project URL.

Never put the service-account JSON or service-role key in GitHub, the Android app, or a chat message.

## Firebase service account

In Firebase Console for project `expose-air`, open Project settings > Service accounts and generate a private key for a service account. Ensure the project has Firebase Cloud Messaging API enabled and that the service account can send FCM messages and read the Firestore device-token collection. Copy the entire JSON file into the Supabase secret value; do not commit the file.

## Deploy

Create/deploy the Edge Function named `send-air-push` from this folder in Supabase Dashboard > Edge Functions, or deploy with the Supabase CLI.

**Turn OFF the Edge Function gateway's “Verify JWT” setting for this function.** This endpoint verifies the Firebase ID token itself against Google's Firebase public signing keys, issuer, and audience. Leaving Supabase JWT verification enabled would reject Firebase ID tokens before the function runs.

## Request contract

Send a POST to:

`https://<SUPABASE_PROJECT_REF>.supabase.co/functions/v1/send-air-push`

Headers:

- `Authorization: Bearer <Firebase ID token>`
- `Content-Type: application/json`

JSON body:

```json
{
  "conversationId": "<UUID>",
  "recipientUid": "<recipient Firebase UID>",
  "title": "EXPOSE AIR",
  "body": "Hello"
}
```

The function checks that both the authenticated sender and recipient are members of the conversation, reads the recipient's registered device tokens from Firestore at `users/{uid}/deviceTokens`, and sends an FCM data-only message. Data-only messages are required for the app's custom notification handling.

## Important current limitation

This deployable backend endpoint does not yet mean chat delivery is active in the Android app. The app still needs to save messages to Supabase and call this function after a successful message insert. Do not announce end-to-end messaging until that client integration is implemented and tested on two devices.
