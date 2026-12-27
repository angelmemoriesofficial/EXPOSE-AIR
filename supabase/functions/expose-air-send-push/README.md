# EXPOSE AIR push sender (Supabase Edge Function)

This function sends Firebase Cloud Messaging data-only notifications. It verifies the caller's Firebase ID token itself (Google Secure Token signing keys), then checks that sender and recipient are both members of the supplied `air_conversation_members` row set before reading recipient tokens from Firestore and sending through FCM HTTP v1.

## Deploy

1. In Supabase Dashboard, open project `dzbsgsvddposiekfbuyb` > Edge Functions.
2. Create a function named `expose-air-send-push` and paste `index.ts` from this folder, or deploy this folder with the Supabase CLI.
3. In Edge Function Secrets, add:
   - `FIREBASE_SERVICE_ACCOUNT_JSON` = the complete JSON key downloaded for a service account in Firebase project `expose-air`.
   - `SUPABASE_SERVICE_ROLE_KEY` should already be provided by Supabase; if it is not, add the project's service-role/secret key.
   - `SUPABASE_URL` should already be provided by Supabase; if it is not, set it to `https://dzbsgsvddposiekfbuyb.supabase.co`.
4. The Google service account must be allowed to read Firestore documents and send Firebase Cloud Messaging messages. Enable the Cloud Firestore API and Firebase Cloud Messaging API for project `expose-air`.
5. Never put the service-account JSON/private key in the Android app, GitHub repository, or chat.

## Request

Send a POST request to the deployed function with the caller's Firebase ID token in the Authorization header:

```json
{
  "conversationId": "existing-air-conversations-uuid",
  "recipientUid": "recipient-firebase-uid",
  "title": "EXPOSE AIR",
  "body": "You have a new message"
}
```

The function accepts only users who share the given conversation. It sends data-only FCM payloads so `ExposeAirMessagingService.onMessageReceived` can display the app's custom notification sound.

## Current integration boundary

The Android app currently registers device tokens in Firestore. This function is the secure sender endpoint, but the app's message composer does not yet create/send `air_messages` records or invoke this endpoint. End-to-end user-to-user chat notifications therefore remain pending until that message flow is connected.
