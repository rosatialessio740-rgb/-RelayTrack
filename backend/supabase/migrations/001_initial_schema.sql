-- RelayTrack — schema iniziale (PostgreSQL / Supabase)
-- Eseguire nel SQL Editor del progetto Supabase oppure con `supabase db push`.

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------------------
-- profiles
-- ---------------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text,
  avatar_url text,
  location_label text,
  language text not null default 'it' check (language in ('it', 'en')),
  push_enabled boolean not null default true,
  expo_push_token text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- shipments
-- ---------------------------------------------------------------------------
create table if not exists public.shipments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  tracking_number text not null check (char_length(tracking_number) between 4 and 64),
  title text,
  ship24_tracker_id text,
  courier_code text,
  courier_name text,
  status_milestone text,
  status_category text not null default 'pending'
    check (status_category in ('pending', 'on_delivery', 'delivered', 'exception')),
  origin_location text,
  destination_location text,
  latest_location text,
  last_event_at timestamptz,
  last_synced_at timestamptz,
  is_archived boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, tracking_number)
);

-- ---------------------------------------------------------------------------
-- shipment_events
-- ---------------------------------------------------------------------------
create table if not exists public.shipment_events (
  id uuid primary key default gen_random_uuid(),
  shipment_id uuid not null references public.shipments (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  ship24_event_id text,
  status_milestone text,
  status_description text,
  location text,
  occurred_at timestamptz,
  courier_code text,
  latitude double precision,
  longitude double precision,
  raw_payload jsonb,
  created_at timestamptz not null default now()
);

-- Un evento Ship24 non viene salvato due volte per la stessa spedizione.
create unique index if not exists shipment_events_shipment_event_uidx
  on public.shipment_events (shipment_id, ship24_event_id)
  where ship24_event_id is not null;

-- ---------------------------------------------------------------------------
-- notifications
-- ---------------------------------------------------------------------------
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  shipment_id uuid references public.shipments (id) on delete cascade,
  title text not null,
  body text,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- geocode_cache (solo backend: cache delle località reali geocodificate)
-- ---------------------------------------------------------------------------
create table if not exists public.geocode_cache (
  query text primary key,
  latitude double precision,
  longitude double precision,
  resolved boolean not null default false,
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Indici
-- ---------------------------------------------------------------------------
create index if not exists shipments_user_created_idx on public.shipments (user_id, created_at desc);
create index if not exists shipments_user_status_idx on public.shipments (user_id, status_category);
create index if not exists shipments_tracker_idx on public.shipments (ship24_tracker_id);
create index if not exists shipment_events_shipment_time_idx on public.shipment_events (shipment_id, occurred_at desc);
create index if not exists shipment_events_user_idx on public.shipment_events (user_id);
create index if not exists notifications_user_created_idx on public.notifications (user_id, created_at desc);
create index if not exists notifications_user_unread_idx on public.notifications (user_id) where is_read = false;

-- ---------------------------------------------------------------------------
-- Trigger updated_at
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists shipments_set_updated_at on public.shipments;
create trigger shipments_set_updated_at
  before update on public.shipments
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Creazione automatica del profilo alla registrazione
-- ---------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, language)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'full_name', split_part(new.email, '@', 1)),
    case when coalesce(new.raw_user_meta_data ->> 'language', 'it') in ('it', 'en')
      then coalesce(new.raw_user_meta_data ->> 'language', 'it') else 'it' end
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Profili mancanti per utenti già registrati prima della migrazione
insert into public.profiles (id, full_name)
select u.id, coalesce(u.raw_user_meta_data ->> 'full_name', split_part(u.email, '@', 1))
from auth.users u
on conflict (id) do nothing;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.shipments enable row level security;
alter table public.shipment_events enable row level security;
alter table public.notifications enable row level security;
alter table public.geocode_cache enable row level security;

-- profiles: ogni utente vede e modifica solo il proprio profilo
drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own" on public.profiles
  for select to authenticated using ((select auth.uid()) = id);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles
  for insert to authenticated with check ((select auth.uid()) = id);

drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- shipments: lettura, modifica (titolo/archiviazione) ed eliminazione solo delle proprie.
-- L'inserimento avviene solo tramite le Edge Functions (service role), che chiamano Ship24.
drop policy if exists "shipments_select_own" on public.shipments;
create policy "shipments_select_own" on public.shipments
  for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "shipments_update_own" on public.shipments;
create policy "shipments_update_own" on public.shipments
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "shipments_delete_own" on public.shipments;
create policy "shipments_delete_own" on public.shipments
  for delete to authenticated using ((select auth.uid()) = user_id);

-- shipment_events: sola lettura dei propri eventi (scrittura solo backend)
drop policy if exists "events_select_own" on public.shipment_events;
create policy "events_select_own" on public.shipment_events
  for select to authenticated using ((select auth.uid()) = user_id);

-- notifications: lettura, segna come letta, eliminazione solo proprie
drop policy if exists "notifications_select_own" on public.notifications;
create policy "notifications_select_own" on public.notifications
  for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "notifications_update_own" on public.notifications;
create policy "notifications_update_own" on public.notifications
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "notifications_delete_own" on public.notifications;
create policy "notifications_delete_own" on public.notifications
  for delete to authenticated using ((select auth.uid()) = user_id);

-- geocode_cache: nessuna policy => nessun accesso per anon/authenticated.

-- ---------------------------------------------------------------------------
-- Privilegi di colonna: l'utente può cambiare solo titolo e archiviazione
-- ---------------------------------------------------------------------------
revoke update on public.shipments from authenticated;
grant update (title, is_archived) on public.shipments to authenticated;

revoke update on public.notifications from authenticated;
grant update (is_read) on public.notifications to authenticated;

revoke all on public.geocode_cache from anon, authenticated;

-- Realtime (facoltativo): aggiornamenti live della lista spedizioni e notifiche.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    begin
      alter publication supabase_realtime add table public.shipments;
    exception when duplicate_object then null;
    end;
    begin
      alter publication supabase_realtime add table public.notifications;
    exception when duplicate_object then null;
    end;
  end if;
end $$;
