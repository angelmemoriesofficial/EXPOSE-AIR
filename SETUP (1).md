# মোবাইল থেকে APK বানানো

## Firebase (console.firebase.google.com)
1. নতুন project বানান।
2. Authentication > Sign-in method থেকে Email/Password চালু করুন।
3. Firestore Database তৈরি করুন, তারপর Rules-এ এটা বসিয়ে Publish করুন:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{uid} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == uid;
    }
    match /chats/{chat}/messages/{msg} {
      allow read: if request.auth != null
        && request.auth.uid in chat.split('_');
      allow create: if request.auth != null
        && request.auth.uid in chat.split('_')
        && request.resource.data.from == request.auth.uid;
    }
  }
}
```

4. Project settings থেকে একটি Android app যোগ করুন (package: com.example.app)।
5. google-services.json নামান এবং এই মানগুলো main.dart-এ বসান:
   - current_key → apiKey
   - mobilesdk_app_id → appId
   - project_number → messagingSenderId
   - project_id → projectId

## GitHub (github.com)
1. নতুন repository বানান।
2. Add file > Create new file দিয়ে `lib/main.dart` বানিয়ে কোড পেস্ট করুন।
3. একইভাবে `.github/workflows/build.yml` বানান।
4. Actions ট্যাবে build শেষ হলে expose-air-apk নামান, zip খুলে APK install করুন।

লাল চিহ্ন (error) এলে error লেখাটা কপি করে পাঠান।
