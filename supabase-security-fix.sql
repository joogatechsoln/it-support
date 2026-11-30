-- ============================================================
--  SECURITY FIX: run this on any existing database, as soon as possible.
--  Before this fix any user could make themselves an admin (at signup or by
--  editing their own profile) and could comment on other users' tickets.
-- ============================================================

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


drop policy if exists "Users can insert own tickets" on public.tickets;
create policy "Users can insert own tickets"
  on public.tickets for insert
  with check (auth.uid() = user_id);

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


-- AUDIT: this patch does NOT demote anyone. Check every admin below is expected.
select p.id, u.email, p.full_name, p.role, p.created_at,
       u.raw_user_meta_data->>'role' as role_sent_at_signup
from public.profiles p join auth.users u on u.id = p.id
where p.role = 'admin' or u.raw_user_meta_data ? 'role'
order by p.created_at;
