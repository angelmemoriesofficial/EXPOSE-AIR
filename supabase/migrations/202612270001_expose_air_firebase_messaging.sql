-- EXPOSE AIR Firebase-authenticated messaging and private attachment storage.
-- Apply after registering Firebase project "expose-air" under Supabase
-- Authentication > Third-party Auth > Firebase.
-- Firebase UID is a STRING (not a Supabase UUID); never use auth.uid() here.

create extension if not exists pgcrypto;

create table if not exists public.air_conversations (
  id uuid primary key default gen_random_uuid(),
  created_by text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.air_conversation_members (
  conversation_id uuid not null references public.air_conversations(id) on delete cascade,
  user_id text not null,
  joined_at timestamptz not null default now(),
  primary key (conversation_id, user_id)
);

create table if not exists public.air_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.air_conversations(id) on delete cascade,
  sender_id text not null,
  body text,
  attachment_path text,
  attachment_name text,
  attachment_mime text,
  attachment_size bigint,
  created_at timestamptz not null default now(),
  constraint air_message_body_or_attachment check (
    nullif(trim(coalesce(body,'')), '') is not null or attachment_path is not null
  )
);

create index if not exists air_messages_conversation_created_idx
  on public.air_messages(conversation_id, created_at desc);
create index if not exists air_members_user_idx
  on public.air_conversation_members(user_id, conversation_id);

create or replace function public.air_firebase_uid()
returns text language sql stable
as $$ select auth.jwt()->>'sub' $$;

create or replace function public.air_is_member(target_conversation uuid)
returns boolean language sql stable security definer set search_path=''
as $$
  select exists (
    select 1 from public.air_conversation_members cm
    where cm.conversation_id = target_conversation
      and cm.user_id = (select auth.jwt()->>'sub')
  );
$$;

alter table public.air_conversations enable row level security;
alter table public.air_conversation_members enable row level security;
alter table public.air_messages enable row level security;

drop policy if exists "AIR Firebase members read conversations" on public.air_conversations;
create policy "AIR Firebase members read conversations"
on public.air_conversations for select to anon, authenticated
using (
  auth.jwt()->>'sub' is not null
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
  and (created_by = (select auth.jwt()->>'sub') or public.air_is_member(id))
);

drop policy if exists "AIR Firebase users create conversations" on public.air_conversations;
create policy "AIR Firebase users create conversations"
on public.air_conversations for insert to anon, authenticated
with check (
  auth.jwt()->>'sub' is not null
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
  and created_by = (select auth.jwt()->>'sub')
);

drop policy if exists "AIR Firebase members read membership" on public.air_conversation_members;
create policy "AIR Firebase members read membership"
on public.air_conversation_members for select to anon, authenticated
using (
  auth.jwt()->>'sub' is not null
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
  and public.air_is_member(conversation_id)
);

drop policy if exists "AIR creators add members" on public.air_conversation_members;
create policy "AIR creators add members"
on public.air_conversation_members for insert to anon, authenticated
with check (
  auth.jwt()->>'sub' is not null
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
  and exists (
    select 1 from public.air_conversations c
    where c.id = conversation_id
      and c.created_by = (select auth.jwt()->>'sub')
  )
);

drop policy if exists "AIR users leave conversations" on public.air_conversation_members;
create policy "AIR users leave conversations"
on public.air_conversation_members for delete to anon, authenticated
using (
  auth.jwt()->>'sub' is not null
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
  and user_id = (select auth.jwt()->>'sub')
);

drop policy if exists "AIR members read messages" on public.air_messages;
create policy "AIR members read messages"
on public.air_messages for select to anon, authenticated
using (
  auth.jwt()->>'sub' is not null
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
  and public.air_is_member(conversation_id)
);

drop policy if exists "AIR members send messages" on public.air_messages;
create policy "AIR members send messages"
on public.air_messages for insert to anon, authenticated
with check (
  auth.jwt()->>'sub' is not null
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
  and sender_id = (select auth.jwt()->>'sub')
  and public.air_is_member(conversation_id)
);

insert into storage.buckets(id, name, public)
values ('air-files', 'air-files', false)
on conflict (id) do update set public = false;

drop policy if exists "AIR Firebase members download files" on storage.objects;
create policy "AIR Firebase members download files"
on storage.objects for select to anon, authenticated
using (
  bucket_id = 'air-files'
  and auth.jwt()->>'sub' is not null
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
  and public.air_is_member(((storage.foldername(name))[1])::uuid)
);

drop policy if exists "AIR Firebase members upload own files" on storage.objects;
create policy "AIR Firebase members upload own files"
on storage.objects for insert to anon, authenticated
with check (
  bucket_id = 'air-files'
  and auth.jwt()->>'sub' is not null
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
  and (storage.foldername(name))[2] = (select auth.jwt()->>'sub')
  and public.air_is_member(((storage.foldername(name))[1])::uuid)
);

drop policy if exists "AIR Firebase members delete own files" on storage.objects;
create policy "AIR Firebase members delete own files"
on storage.objects for delete to anon, authenticated
using (
  bucket_id = 'air-files'
  and auth.jwt()->>'sub' is not null
  and auth.jwt()->>'iss' = 'https://securetoken.google.com/expose-air'
  and auth.jwt()->>'aud' = 'expose-air'
  and (storage.foldername(name))[2] = (select auth.jwt()->>'sub')
  and public.air_is_member(((storage.foldername(name))[1])::uuid)
);

grant select, insert, delete on public.air_conversations to anon, authenticated;
grant select, insert, delete on public.air_conversation_members to anon, authenticated;
grant select, insert on public.air_messages to anon, authenticated;

-- Enable realtime delivery for chat messages.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'air_messages'
  ) then
    alter publication supabase_realtime add table public.air_messages;
  end if;
end $$;
