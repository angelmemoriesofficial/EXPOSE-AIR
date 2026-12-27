-- EXPOSE AIR profile fields: run once in Supabase SQL Editor.
alter table public.profiles
  add column if not exists about text not null default '',
  add column if not exists notification_tone text not null default 'EXPOSE AIR',
  add column if not exists call_ringtone text not null default 'EXPOSE AIR';
