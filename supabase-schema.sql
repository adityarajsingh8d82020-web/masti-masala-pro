-- Masti Masala Pro: initial Supabase schema
-- Run in Supabase SQL Editor. This creates the core social, creator and wallet tables.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 display_name text not null default 'Member',
 bio text not null default '',
 avatar_url text,
 role text not null default 'member' check (role in ('member','host','agency','admin')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.agencies (
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references public.profiles(id) on delete cascade,
 name text not null,
 status text not null default 'pending' check (status in ('pending','approved','rejected','suspended')),
 commission_rate numeric(5,2) not null default 0 check (commission_rate between 0 and 100),
 created_at timestamptz not null default now()
);
create table if not exists public.host_agency_applications (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id) on delete cascade,
 full_name text not null,
 phone text not null,
 application_type text not null check (application_type in ('host','agency')),
 details text not null default '',
 status text not null default 'pending' check (status in ('pending','approved','rejected')),
 created_at timestamptz not null default now()
);
create table if not exists public.live_rooms (
 id uuid primary key default gen_random_uuid(),
 host_id uuid not null references public.profiles(id) on delete cascade,
 title text not null,
 category text not null default 'chat',
 host_name text not null default 'Creator',
 status text not null default 'scheduled' check (status in ('scheduled','live','ended')),
 viewer_count integer not null default 0 check (viewer_count >= 0),
 stream_provider text,
 stream_room_id text,
 created_at timestamptz not null default now(),
 ended_at timestamptz
);
create table if not exists public.wallets (
 user_id uuid primary key references public.profiles(id) on delete cascade,
 coins bigint not null default 0 check (coins >= 0),
 diamonds bigint not null default 0 check (diamonds >= 0),
 updated_at timestamptz not null default now()
);
create table if not exists public.wallet_transactions (
 id uuid primary key default gen_random_uuid(),
 user_id uuid not null references public.profiles(id) on delete cascade,
 transaction_type text not null check (transaction_type in ('recharge','gift_sent','gift_received','host_earning','agency_commission','withdrawal','refund','adjustment')),
 amount bigint not null,
 currency text not null default 'coins',
 status text not null default 'pending' check (status in ('pending','completed','failed','reversed')),
 reference_id text,
 created_at timestamptz not null default now()
);
create table if not exists public.gifts (
 id uuid primary key default gen_random_uuid(),
 name text not null,
 image_url text,
 coin_cost bigint not null check (coin_cost > 0),
 active boolean not null default true
);
create table if not exists public.room_gifts (
 id uuid primary key default gen_random_uuid(),
 room_id uuid not null references public.live_rooms(id) on delete cascade,
 sender_id uuid not null references public.profiles(id) on delete cascade,
 receiver_id uuid not null references public.profiles(id) on delete cascade,
 gift_id uuid not null references public.gifts(id),
 quantity integer not null default 1 check (quantity between 1 and 100),
 created_at timestamptz not null default now()
);
create table if not exists public.reports (
 id uuid primary key default gen_random_uuid(),
 reporter_id uuid not null references public.profiles(id) on delete cascade,
 reported_user_id uuid references public.profiles(id) on delete set null,
 room_id uuid references public.live_rooms(id) on delete set null,
 reason text not null,
 status text not null default 'open' check (status in ('open','reviewing','resolved','dismissed')),
 created_at timestamptz not null default now()
);

-- Create a profile and empty wallet automatically for each new auth account.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
 insert into public.profiles(id, display_name) values (new.id, coalesce(new.raw_user_meta_data->>'display_name', split_part(new.email,'@',1)));
 insert into public.wallets(user_id) values (new.id);
 return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

alter table public.profiles enable row level security;
alter table public.agencies enable row level security;
alter table public.host_agency_applications enable row level security;
alter table public.live_rooms enable row level security;
alter table public.wallets enable row level security;
alter table public.wallet_transactions enable row level security;
alter table public.gifts enable row level security;
alter table public.room_gifts enable row level security;
alter table public.reports enable row level security;

-- Profiles: authenticated users can read public profiles; only owners can edit themselves.
drop policy if exists "profiles readable by authenticated" on public.profiles;
create policy "profiles readable by authenticated" on public.profiles for select to authenticated using (true);
drop policy if exists "owners update own profile" on public.profiles;
create policy "owners update own profile" on public.profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);
drop policy if exists "owners insert own profile" on public.profiles;
create policy "owners insert own profile" on public.profiles for insert to authenticated with check (auth.uid() = id);

-- Applications: users submit and read only their own applications.
drop policy if exists "submit own application" on public.host_agency_applications;
create policy "submit own application" on public.host_agency_applications for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "read own applications" on public.host_agency_applications;
create policy "read own applications" on public.host_agency_applications for select to authenticated using (auth.uid() = user_id);

-- Rooms: authenticated members can view live/scheduled rooms; only the host can create/update own room.
drop policy if exists "members read rooms" on public.live_rooms;
create policy "members read rooms" on public.live_rooms for select to authenticated using (true);
drop policy if exists "hosts create own rooms" on public.live_rooms;
create policy "hosts create own rooms" on public.live_rooms for insert to authenticated with check (auth.uid() = host_id);
drop policy if exists "hosts update own rooms" on public.live_rooms;
create policy "hosts update own rooms" on public.live_rooms for update to authenticated using (auth.uid() = host_id) with check (auth.uid() = host_id);

-- Wallet balances and transactions are read-only from clients; never accept balance writes from browser code.
drop policy if exists "read own wallet" on public.wallets;
create policy "read own wallet" on public.wallets for select to authenticated using (auth.uid() = user_id);
drop policy if exists "read own transactions" on public.wallet_transactions;
create policy "read own transactions" on public.wallet_transactions for select to authenticated using (auth.uid() = user_id);

-- Active gift catalogue can be read by signed-in users. Gift sending is server-mediated in a later secure RPC.
drop policy if exists "read active gifts" on public.gifts;
create policy "read active gifts" on public.gifts for select to authenticated using (active = true);
drop policy if exists "read room gifts" on public.room_gifts;
create policy "read room gifts" on public.room_gifts for select to authenticated using (auth.uid() = sender_id or auth.uid() = receiver_id);
drop policy if exists "submit own reports" on public.reports;
create policy "submit own reports" on public.reports for insert to authenticated with check (auth.uid() = reporter_id);
drop policy if exists "read own reports" on public.reports;
create policy "read own reports" on public.reports for select to authenticated using (auth.uid() = reporter_id);


-- Prevent clients from assigning themselves privileged roles.
create or replace function public.protect_profile_role()
returns trigger language plpgsql
as $
begin
 if auth.uid() is not null then
  if tg_op = 'INSERT' then
   new.role := 'member';
  elsif new.role is distinct from old.role then
   raise exception 'Profile role changes require trusted administrator access';
  end if;
 end if;
 return new;
end;
$;
drop trigger if exists protect_profile_role_trigger on public.profiles;
create trigger protect_profile_role_trigger before insert or update on public.profiles
for each row execute procedure public.protect_profile_role();

-- NOTE: assign role=admin only through a trusted SQL/admin process. Never expose service_role keys in the app.
