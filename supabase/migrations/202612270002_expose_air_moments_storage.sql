-- EXPOSE AIR Moments: private per-user media in the existing air-files bucket.
-- Firebase Auth is the app identity provider; validate the Firebase JWT claims.
-- Apply in Supabase SQL Editor after 202612270001_expose_air_firebase_messaging.sql.

drop policy if exists "AIR users read own moment media" on storage.objects;
create policy "AIR users read own moment media"
on storage.objects for select to anon, authenticated
using (
  bucket_id = 'air-files'
  and (storage.foldername(name))[1] = 'moments'
  and (storage.foldername(name))[2] = (select auth.jwt()->>'sub')
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
);

drop policy if exists "AIR users upload own moment media" on storage.objects;
create policy "AIR users upload own moment media"
on storage.objects for insert to anon, authenticated
with check (
  bucket_id = 'air-files'
  and (storage.foldername(name))[1] = 'moments'
  and (storage.foldername(name))[2] = (select auth.jwt()->>'sub')
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
);

drop policy if exists "AIR users delete own moment media" on storage.objects;
create policy "AIR users delete own moment media"
on storage.objects for delete to anon, authenticated
using (
  bucket_id = 'air-files'
  and (storage.foldername(name))[1] = 'moments'
  and (storage.foldername(name))[2] = (select auth.jwt()->>'sub')
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
);
