-- ============================================================
--  IT Support Desk — Supabase Schema
--  Paste this entire file into Supabase > SQL Editor > Run
-- ============================================================

-- ── PROFILES (extends auth.users) ────────────────────────
create table if not exists public.profiles (
  id          uuid references auth.users(id) on delete cascade primary key,
  email       text,
  full_name   text,
  role        text not null default 'user',   -- 'user' | 'admin'
  department  text,
  phone       text,
  avatar_url  text,
  availability_status text not null default 'offline',
  last_seen_at timestamptz,
  created_at  timestamptz default now()
);

alter table public.profiles add column if not exists email text;
alter table public.profiles add column if not exists availability_status text not null default 'offline';
alter table public.profiles add column if not exists last_seen_at timestamptz;

update public.profiles p
set email = u.email
from auth.users u
where p.id = u.id and p.email is null;

create or replace function public.is_admin(check_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles
    where id = check_user_id and role = 'admin'
  );
$$;

alter table public.profiles enable row level security;

drop policy if exists "Users can view own profile" on public.profiles;
create policy "Users can view own profile"
  on public.profiles for select
  using (auth.uid() = id);

drop policy if exists "Admins can view all profiles" on public.profiles;
create policy "Admins can view all profiles"
  on public.profiles for select
  using (public.is_admin(auth.uid()));

drop policy if exists "Users can update own profile" on public.profiles;
create policy "Users can update own profile"
  on public.profiles for update
  using (auth.uid() = id)
  with check (auth.uid() = id);

drop policy if exists "Admins can update profiles" on public.profiles;
create policy "Admins can update profiles"
  on public.profiles for update
  using (public.is_admin(auth.uid()))
  with check (public.is_admin(auth.uid()));

-- Auto-create profile on signup
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email, full_name, role, department)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)),
    'user', -- never trust signup metadata for the role
    new.raw_user_meta_data->>'department'
  );
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();


-- Only an admin (or the SQL editor / service role) may change a role.
create or replace function public.protect_profile_role()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.role is distinct from old.role
     and auth.uid() is not null
     and not public.is_admin(auth.uid()) then
    raise exception 'Only an administrator can change roles';
  end if;
  return new;
end;
$$;

drop trigger if exists protect_profile_role_trigger on public.profiles;
create trigger protect_profile_role_trigger
  before update on public.profiles
  for each row execute procedure public.protect_profile_role();


-- DYNAMIC SUPPORT CONTENT (mobile troubleshooter)
create table if not exists public.support_categories (
  id          text primary key,
  label       text not null,
  description text,
  icon        text default 'ti-folder',
  color       text default '#60a5fa',
  sort_order  int default 100,
  is_active   boolean default true,
  updated_at  timestamptz default now()
);

create table if not exists public.support_issues (
  id          text primary key,
  category_id text references public.support_categories(id) on delete restrict,
  title       text not null,
  description text,
  icon        text default 'ti-tools',
  steps       jsonb not null default '[]'::jsonb,
  sort_order  int default 100,
  is_active   boolean default true,
  updated_at  timestamptz default now()
);

alter table public.support_categories add column if not exists suite text not null default 'general';
alter table public.support_issues add column if not exists audience text not null default 'user';  -- 'user' | 'admin'

alter table public.support_categories enable row level security;
alter table public.support_issues enable row level security;

drop policy if exists "Authenticated users can view support categories" on public.support_categories;
create policy "Authenticated users can view support categories"
  on public.support_categories for select
  using (auth.role() = 'authenticated');

drop policy if exists "Authenticated users can view support issues" on public.support_issues;
create policy "Authenticated users can view support issues"
  on public.support_issues for select
  using (auth.role() = 'authenticated' and (audience = 'user' or public.is_admin(auth.uid())));

drop policy if exists "Admins manage support categories" on public.support_categories;
create policy "Admins manage support categories"
  on public.support_categories for all
  using (public.is_admin(auth.uid()))
  with check (public.is_admin(auth.uid()));

drop policy if exists "Admins manage support issues" on public.support_issues;
create policy "Admins manage support issues"
  on public.support_issues for all
  using (public.is_admin(auth.uid()))
  with check (public.is_admin(auth.uid()));

insert into public.support_categories (id,label,description,icon,color,sort_order) values
('hardware','Hardware','PC, laptop, power','ti-cpu','#60a5fa',10),
('software','Software','OS, apps, BSOD','ti-apps','#4ade80',20),
('network','Network','WiFi, VPN, internet','ti-wifi','#fbbf24',30),
('peripheral','Peripherals','Printer, mouse, keyboard','ti-printer','#f472b6',40),
('email','Email','Outlook, calendar','ti-mail','#a78bfa',50),
('comms','Comms','Teams, Zoom, audio','ti-message-circle','#2dd4bf',60),
('display','Display','Monitor, docking','ti-device-desktop','#fb923c',70),
('security','Security','Passwords, VPN','ti-shield','#f87171',80)
on conflict (id) do update set
  label=excluded.label,
  description=excluded.description,
  icon=excluded.icon,
  color=excluded.color,
  sort_order=excluded.sort_order;

insert into public.support_issues (id,category_id,title,description,icon,sort_order,steps) values
('pc-no-power','hardware','PC won''t turn on','No power, LEDs off, no fan','ti-plug',10,'[
  {"s":"Check the power cable is firmly plugged into both the PC and the wall socket.","tip":"Push it in firmly at both ends; it may look connected but not be seated."},
  {"s":"Test the wall socket with your phone charger. If dead, try a different outlet.","tip":null},
  {"s":"Check the PSU rocker switch on the back; set to I (ON), not O (OFF).","tip":"Often nudged when moving the PC."},
  {"s":"Unplug all USB devices and monitors. Try powering on with only the power cable.","tip":"A faulty USB device can prevent booting."},
  {"s":"Hold the power button for 15 seconds to discharge, then press once normally.","tip":null}
]'::jsonb),
('pc-slow','hardware','PC running very slowly','Apps sluggish, CPU or RAM maxed','ti-activity',20,'[
  {"s":"Open Task Manager with Ctrl+Shift+Esc and check CPU, Memory, and Disk usage.","tip":"100% Disk is common and may point to indexing or a failing drive."},
  {"s":"Sort processes by CPU and close anything unnecessary using unusually high resources.","tip":null},
  {"s":"Restart the PC to clear memory leaks and apply pending updates.","tip":null},
  {"s":"Check free space on C:. If below 15%, clean temporary files from Settings > Storage.","tip":null},
  {"s":"Run a full Windows Defender scan.","tip":null}
]'::jsonb),
('blue-screen','software','Blue screen (BSOD)','Windows crashes with a blue screen','ti-alert-triangle',30,'[
  {"s":"Photograph the STOP code shown on the blue screen.","tip":"The exact code helps IT identify the failing driver or component."},
  {"s":"Restart once; many BSODs are one-off events.","tip":null},
  {"s":"Install all pending Windows Updates.","tip":null},
  {"s":"Run sfc /scannow, then DISM /Online /Cleanup-Image /RestoreHealth from an admin terminal.","tip":null},
  {"s":"Check Event Viewer > Windows Logs > System for critical events near the crash time.","tip":null}
]'::jsonb),
('no-wifi','network','No WiFi connection','Can''t connect or very slow','ti-wifi-off',40,'[
  {"s":"Toggle WiFi off and back on. Confirm Airplane mode is off.","tip":null},
  {"s":"Forget and reconnect to the WiFi network.","tip":null},
  {"s":"Restart the router and modem if you control them.","tip":null},
  {"s":"Test another device on the same network.","tip":null},
  {"s":"Run ipconfig /flushdns and netsh winsock reset, then restart.","tip":null}
]'::jsonb),
('printer-offline','peripheral','Printer showing offline','Printer won''t print, shows offline','ti-printer',50,'[
  {"s":"Confirm the printer is powered on and has no red or amber warnings.","tip":null},
  {"s":"For USB, connect directly to the PC. For network printers, confirm the same WiFi or LAN.","tip":null},
  {"s":"Clear the print queue from Devices and Printers.","tip":"A stuck job can block all printing."},
  {"s":"Restart the Print Spooler service.","tip":null},
  {"s":"Set the printer as default and print a test page.","tip":null}
]'::jsonb),
('outlook-crash','email','Outlook won''t open','Email client crashes on launch','ti-mail-off',60,'[
  {"s":"End all OUTLOOK.EXE processes in Task Manager, then relaunch Outlook.","tip":null},
  {"s":"Open Outlook in safe mode with outlook /safe.","tip":"If it opens, an add-in is likely the problem."},
  {"s":"Disable add-ins from File > Options > Add-ins.","tip":null},
  {"s":"Run Microsoft 365 Quick Repair.","tip":null},
  {"s":"Create a new Outlook profile from Control Panel > Mail.","tip":null}
]'::jsonb),
('teams-audio','comms','Teams: no audio or mic','Can''t hear others or be heard','ti-microphone-off',70,'[
  {"s":"In a Teams call, open Device Settings and select the correct speaker and microphone.","tip":"Teams often defaults to the wrong device."},
  {"s":"Check Windows Sound Settings for output and input devices.","tip":null},
  {"s":"Run a Teams test call.","tip":null},
  {"s":"Allow microphone access for Teams in Windows privacy settings.","tip":null},
  {"s":"Unplug and reconnect the headset in a different USB port.","tip":null}
]'::jsonb),
('monitor-no-signal','display','Monitor shows no signal','Screen blank or No Signal','ti-device-desktop-off',80,'[
  {"s":"Press the monitor power button and confirm its power LED is on.","tip":null},
  {"s":"Reseat the video cable at both ends.","tip":"HDMI can look connected while half-inserted."},
  {"s":"Try a different cable.","tip":null},
  {"s":"Try another display output on the PC or dock.","tip":null},
  {"s":"Test the monitor with another PC if available.","tip":null}
]'::jsonb),
('password-expired','security','Password expired or locked','Login rejected or account locked','ti-key',90,'[
  {"s":"Identify which system is rejecting the password: Windows, VPN, email, or an app.","tip":null},
  {"s":"Try signing in through the web version of the service.","tip":null},
  {"s":"Use self-service password reset if available.","tip":null},
  {"s":"Contact IT with your full username and employee ID.","tip":null},
  {"s":"After reset, update saved passwords in browser, Teams, Outlook, and VPN.","tip":null}
]'::jsonb),
('vpn-issue','network','VPN not connecting','VPN fails, times out, or drops','ti-lock',100,'[
  {"s":"Confirm the internet works before starting VPN.","tip":null},
  {"s":"Check credentials and whether your corporate password expired.","tip":null},
  {"s":"Force-close the VPN client and reopen it.","tip":null},
  {"s":"Try a different VPN server if available.","tip":null},
  {"s":"Reinstall the VPN client from the IT-approved source if it still fails.","tip":null}
]'::jsonb),
('app-crash','software','Application keeps crashing','Software closes unexpectedly','ti-mood-sad',110,'[
  {"s":"Close all instances from Task Manager, then reopen the app.","tip":null},
  {"s":"Try Run as administrator if the app requires elevated permissions.","tip":null},
  {"s":"Check for updates in the app, Microsoft Store, or vendor updater.","tip":null},
  {"s":"Reinstall the app from the official source.","tip":"Back up app settings first if needed."},
  {"s":"Check Event Viewer > Application for errors at the crash time.","tip":null}
]'::jsonb),
('mouse-keyboard','peripheral','Mouse / keyboard not working','Input device not detected','ti-keyboard',120,'[
  {"s":"Connect the device to a different USB port directly on the PC.","tip":"Avoid hubs while testing."},
  {"s":"Test the device on another PC.","tip":null},
  {"s":"For wireless devices, replace batteries and re-pair.","tip":null},
  {"s":"Check Device Manager for warning icons under Mice or Keyboards.","tip":null},
  {"s":"Uninstall the device in Device Manager, then reconnect it so Windows reinstalls it.","tip":null}
]'::jsonb)
on conflict (id) do update set
  category_id=excluded.category_id,
  title=excluded.title,
  description=excluded.description,
  icon=excluded.icon,
  sort_order=excluded.sort_order,
  steps=excluded.steps;


-- ── TICKETS ───────────────────────────────────────────────
create table if not exists public.tickets (
  id           uuid default gen_random_uuid() primary key,
  ticket_no    text unique,                   -- auto TKT-0001
  user_id      uuid references auth.users(id) on delete set null,
  user_name    text not null,
  user_email   text not null,
  category     text not null,
  priority     text not null default 'Medium', -- Low | Medium | High | Critical
  title        text not null,
  description  text not null,
  steps_tried  text,                          -- steps the user already attempted
  status       text not null default 'open',  -- open | in_progress | resolved | closed
  assigned_to  uuid references auth.users(id) on delete set null,
  photo_urls   text[],                        -- Supabase Storage URLs
  resolution   text,                          -- filled by admin on close
  created_at   timestamptz default now(),
  updated_at   timestamptz default now()
);

-- Auto-generate ticket number
create sequence if not exists ticket_seq start 1;

create or replace function public.set_ticket_no()
returns trigger language plpgsql as $$
begin
  new.ticket_no := 'TKT-' || lpad(nextval('ticket_seq')::text, 4, '0');
  return new;
end;
$$;

drop trigger if exists set_ticket_no_trigger on public.tickets;
create trigger set_ticket_no_trigger
  before insert on public.tickets
  for each row execute procedure public.set_ticket_no();

-- Updated_at trigger
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end;
$$;

drop trigger if exists tickets_updated_at on public.tickets;
create trigger tickets_updated_at
  before update on public.tickets
  for each row execute procedure public.touch_updated_at();

alter table public.tickets enable row level security;

-- Users see only their own tickets
drop policy if exists "Users can insert own tickets" on public.tickets;
create policy "Users can insert own tickets"
  on public.tickets for insert
  with check (auth.uid() = user_id);

drop policy if exists "Users can view own tickets" on public.tickets;
create policy "Users can view own tickets"
  on public.tickets for select
  using (auth.uid() = user_id);

-- Admins see all tickets
drop policy if exists "Admins can view all tickets" on public.tickets;
create policy "Admins can view all tickets"
  on public.tickets for select
  using (public.is_admin(auth.uid()));

drop policy if exists "Admins can update tickets" on public.tickets;
create policy "Admins can update tickets"
  on public.tickets for update
  using (public.is_admin(auth.uid()));


-- ── COMMENTS ──────────────────────────────────────────────
create table if not exists public.comments (
  id         uuid default gen_random_uuid() primary key,
  ticket_id  uuid references public.tickets(id) on delete cascade not null,
  author_id  uuid references auth.users(id) on delete set null,
  author_name text not null,
  body       text not null,
  is_internal boolean default false,   -- internal = admin-only note
  created_at timestamptz default now()
);

alter table public.comments enable row level security;

drop policy if exists "Users can view public comments on own tickets" on public.comments;
create policy "Users can view public comments on own tickets"
  on public.comments for select
  using (
    (not is_internal) and
    exists (select 1 from public.tickets where id = ticket_id and user_id = auth.uid())
  );

drop policy if exists "Admins can view all comments" on public.comments;
create policy "Admins can view all comments"
  on public.comments for select
  using (public.is_admin(auth.uid()));

drop policy if exists "Anyone authenticated can insert comments" on public.comments;
create policy "Anyone authenticated can insert comments"
  on public.comments for insert
  with check (
    auth.uid() = author_id and (
      public.is_admin(auth.uid()) or (
        not is_internal and
        exists (select 1 from public.tickets t where t.id = ticket_id and t.user_id = auth.uid())
      )
    )
  );


-- ── SESSIONS (troubleshoot log) ───────────────────────────
create table if not exists public.sessions (
  id         uuid default gen_random_uuid() primary key,
  user_id    uuid references auth.users(id) on delete cascade,
  issue_id   text not null,
  issue_title text not null,
  category   text not null,
  status     text not null,             -- solved | open | escalated
  steps_reached int default 1,
  ticket_id  uuid references public.tickets(id) on delete set null,
  created_at timestamptz default now()
);

alter table public.sessions enable row level security;

drop policy if exists "Users manage own sessions" on public.sessions;
create policy "Users manage own sessions"
  on public.sessions for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Admins view all sessions" on public.sessions;
create policy "Admins view all sessions"
  on public.sessions for select
  using (public.is_admin(auth.uid()));


-- ── STORAGE BUCKET ────────────────────────────────────────
-- Run this separately in Supabase Dashboard > Storage > New Bucket
-- Name: ticket-photos | Public: false
insert into storage.buckets (id, name, public)
values ('ticket-photos', 'ticket-photos', false)
on conflict (id) do nothing;

drop policy if exists "Authenticated users can upload photos" on storage.objects;
create policy "Authenticated users can upload photos"
  on storage.objects for insert
  with check (bucket_id = 'ticket-photos' and auth.role() = 'authenticated');

drop policy if exists "Users can view own photos" on storage.objects;
create policy "Users can view own photos"
  on storage.objects for select
  using (bucket_id = 'ticket-photos' and auth.uid()::text = (storage.foldername(name))[1]);

drop policy if exists "Admins can view all photos" on storage.objects;
create policy "Admins can view all photos"
  on storage.objects for select
  using (
    bucket_id = 'ticket-photos' and
    public.is_admin(auth.uid())
  );


-- ── REALTIME ──────────────────────────────────────────────
-- Enable realtime for admin dashboard live updates
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'tickets'
  ) then
    alter publication supabase_realtime add table public.tickets;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'comments'
  ) then
    alter publication supabase_realtime add table public.comments;
  end if;

  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'profiles'
  ) then
    alter publication supabase_realtime add table public.profiles;
  end if;
end $$;


-- ── INDEXES ───────────────────────────────────────────────
create index if not exists tickets_user_id_idx    on public.tickets(user_id);
create index if not exists tickets_status_idx     on public.tickets(status);
create index if not exists tickets_created_at_idx on public.tickets(created_at desc);
create index if not exists comments_ticket_id_idx on public.comments(ticket_id);
create index if not exists sessions_user_id_idx   on public.sessions(user_id);


-- ── SEED: default admin user ──────────────────────────────
-- After running this schema, sign up normally in the app with your email,
-- then run this to make yourself admin (replace with your actual email):
--
-- update public.profiles
-- set role = 'admin'
-- where id = (select id from auth.users where email = 'your@email.com');
