-- EXPOSE AIR initial schema. Apply once in Supabase Dashboard > SQL Editor.
create extension if not exists pgcrypto;
create table if not exists public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 display_name text, username text unique, avatar_path text,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.conversations (
 id uuid primary key default gen_random_uuid(),
 created_by uuid not null references auth.users(id) on delete cascade,
 title text, is_group boolean not null default false, created_at timestamptz not null default now()
);
create table if not exists public.conversation_members (
 conversation_id uuid not null references public.conversations(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 role text not null default 'member' check (role in ('owner','member')),
 joined_at timestamptz not null default now(), primary key (conversation_id,user_id)
);
create table if not exists public.messages (
 id bigint generated always as identity primary key,
 conversation_id uuid not null references public.conversations(id) on delete cascade,
 sender_id uuid not null references auth.users(id) on delete cascade,
 body text, attachment_path text, created_at timestamptz not null default now(), edited_at timestamptz,
 constraint messages_body_or_attachment check (nullif(trim(coalesce(body,'')),'') is not null or attachment_path is not null)
);
create index if not exists messages_conversation_created_idx on public.messages(conversation_id,created_at desc);
create index if not exists conversation_members_user_idx on public.conversation_members(user_id,conversation_id);

create or replace function public.is_air_member(target_conversation uuid)
returns boolean language sql stable security definer set search_path=''
as $$ select exists(select 1 from public.conversation_members cm where cm.conversation_id=target_conversation and cm.user_id=(select auth.uid())); $$;
create or replace function public.is_air_creator(target_conversation uuid)
returns boolean language sql stable security definer set search_path=''
as $$ select exists(select 1 from public.conversations c where c.id=target_conversation and c.created_by=(select auth.uid())); $$;

alter table public.profiles enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;

drop policy if exists "Profiles visible to signed-in users" on public.profiles;
create policy "Profiles visible to signed-in users" on public.profiles for select to authenticated using(true);
drop policy if exists "Users create own profile" on public.profiles;
create policy "Users create own profile" on public.profiles for insert to authenticated with check(id=(select auth.uid()));
drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile" on public.profiles for update to authenticated using(id=(select auth.uid())) with check(id=(select auth.uid()));

drop policy if exists "Members view conversations" on public.conversations;
create policy "Members view conversations" on public.conversations for select to authenticated using(public.is_air_member(id) or created_by=(select auth.uid()));
drop policy if exists "Users create conversations" on public.conversations;
create policy "Users create conversations" on public.conversations for insert to authenticated with check(created_by=(select auth.uid()));
drop policy if exists "Creators update conversations" on public.conversations;
create policy "Creators update conversations" on public.conversations for update to authenticated using(created_by=(select auth.uid())) with check(created_by=(select auth.uid()));
drop policy if exists "Creators delete conversations" on public.conversations;
create policy "Creators delete conversations" on public.conversations for delete to authenticated using(created_by=(select auth.uid()));

drop policy if exists "Members view membership" on public.conversation_members;
create policy "Members view membership" on public.conversation_members for select to authenticated using(public.is_air_member(conversation_id) or public.is_air_creator(conversation_id));
drop policy if exists "Creators add members" on public.conversation_members;
create policy "Creators add members" on public.conversation_members for insert to authenticated with check(public.is_air_creator(conversation_id));
drop policy if exists "Creators or self remove members" on public.conversation_members;
create policy "Creators or self remove members" on public.conversation_members for delete to authenticated using(public.is_air_creator(conversation_id) or user_id=(select auth.uid()));

drop policy if exists "Members read messages" on public.messages;
create policy "Members read messages" on public.messages for select to authenticated using(public.is_air_member(conversation_id));
drop policy if exists "Members send messages" on public.messages;
create policy "Members send messages" on public.messages for insert to authenticated with check(sender_id=(select auth.uid()) and public.is_air_member(conversation_id));
drop policy if exists "Authors update messages" on public.messages;
create policy "Authors update messages" on public.messages for update to authenticated using(sender_id=(select auth.uid()) and public.is_air_member(conversation_id)) with check(sender_id=(select auth.uid()) and public.is_air_member(conversation_id));
drop policy if exists "Authors delete messages" on public.messages;
create policy "Authors delete messages" on public.messages for delete to authenticated using(sender_id=(select auth.uid()) and public.is_air_member(conversation_id));

insert into storage.buckets(id,name,public) values('air-files','air-files',false) on conflict(id) do update set public=false;
drop policy if exists "Members read attachments" on storage.objects;
create policy "Members read attachments" on storage.objects for select to authenticated using(bucket_id='air-files' and public.is_air_member(((storage.foldername(name))[1])::uuid));
drop policy if exists "Members upload attachments" on storage.objects;
create policy "Members upload attachments" on storage.objects for insert to authenticated with check(bucket_id='air-files' and public.is_air_member(((storage.foldername(name))[1])::uuid));
drop policy if exists "Members delete attachments" on storage.objects;
create policy "Members delete attachments" on storage.objects for delete to authenticated using(bucket_id='air-files' and public.is_air_member(((storage.foldername(name))[1])::uuid));

do $$ begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='messages') then
  alter publication supabase_realtime add table public.messages;
 end if;
end $$;

create or replace function public.handle_new_air_user()
returns trigger language plpgsql security definer set search_path=''
as $$ begin
 insert into public.profiles(id,display_name) values(new.id,coalesce(new.raw_user_meta_data->>'display_name',new.raw_user_meta_data->>'name')) on conflict(id) do nothing;
 return new;
end; $$;
drop trigger if exists on_air_user_created on auth.users;
create trigger on_air_user_created after insert on auth.users for each row execute procedure public.handle_new_air_user();

grant usage on schema public to authenticated;
grant select,insert,update,delete on public.profiles to authenticated;
grant select,insert,update,delete on public.conversations to authenticated;
grant select,insert,delete on public.conversation_members to authenticated;
grant select,insert,update,delete on public.messages to authenticated;
grant usage,select on sequence public.messages_id_seq to authenticated;
