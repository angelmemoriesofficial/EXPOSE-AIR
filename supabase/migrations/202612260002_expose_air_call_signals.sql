-- EXPOSE AIR: secure one-to-one WebRTC call signaling.
-- Apply after 202612260001_expose_air_initial_schema.sql.
create table if not exists public.call_signals (
  id bigint generated always as identity primary key,
  call_id uuid not null,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  from_user uuid not null references auth.users(id) on delete cascade,
  to_user uuid not null references auth.users(id) on delete cascade,
  signal_type text not null check (signal_type in ('offer','answer','ice','hangup','reject')),
  payload jsonb,
  created_at timestamptz not null default now(),
  constraint call_signal_not_self check (from_user <> to_user)
);
create index if not exists call_signals_call_created_idx
  on public.call_signals(call_id, created_at);
alter table public.call_signals enable row level security;
drop policy if exists "Call participants read their signals" on public.call_signals;
create policy "Call participants read their signals"
  on public.call_signals for select to authenticated
  using (
    (from_user = (select auth.uid()) or to_user = (select auth.uid()))
    and public.is_air_member(conversation_id)
  );
drop policy if exists "Call participants send signals" on public.call_signals;
create policy "Call participants send signals"
  on public.call_signals for insert to authenticated
  with check (
    from_user = (select auth.uid())
    and to_user <> (select auth.uid())
    and public.is_air_member(conversation_id)
    and exists (
      select 1 from public.conversation_members cm
      where cm.conversation_id = call_signals.conversation_id
        and cm.user_id = call_signals.to_user
    )
  );
grant select, insert on public.call_signals to authenticated;
grant usage, select on sequence public.call_signals_id_seq to authenticated;
do $$ begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime'
      and schemaname='public' and tablename='call_signals'
  ) then
    alter publication supabase_realtime add table public.call_signals;
  end if;
end $$;
