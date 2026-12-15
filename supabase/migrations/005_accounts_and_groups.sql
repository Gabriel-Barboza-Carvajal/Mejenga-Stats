-- Each account creates one private group. Existing public prototype data is intentionally cleared.
delete from public.matches;
delete from public.players;

drop policy if exists "authenticated users manage players" on public.players;
drop policy if exists "authenticated users manage matches" on public.matches;
drop policy if exists "authenticated users manage match players" on public.match_players;
drop policy if exists "anonymous access players" on public.players;
drop policy if exists "anonymous access matches" on public.matches;
drop policy if exists "anonymous access match players" on public.match_players;

revoke all on public.players, public.matches, public.match_players from anon;
revoke all on public.player_statistics from anon;
revoke execute on function public.save_match(uuid, date, integer, jsonb) from public, anon;

create table public.groups (
  id uuid primary key default gen_random_uuid(),
  created_by uuid not null unique references auth.users(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 80),
  created_at timestamptz not null default now()
);

create table public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  group_id uuid not null unique references public.groups(id) on delete cascade,
  created_at timestamptz not null default now()
);

create or replace function public.current_group_id()
returns uuid language sql stable security definer set search_path = public as $$
  select group_id from public.profiles where user_id = auth.uid()
$$;

create or replace function public.create_group_for_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_group_id uuid;
  v_name text;
begin
  v_name := coalesce(nullif(trim(new.raw_user_meta_data->>'group_name'), ''), 'Mi grupo');
  insert into public.groups(created_by, name) values (new.id, left(v_name, 80)) returning id into v_group_id;
  insert into public.profiles(user_id, group_id) values (new.id, v_group_id);
  return new;
end; $$;

revoke execute on function public.current_group_id() from public, anon;
revoke execute on function public.create_group_for_new_user() from public, anon;

create trigger on_auth_user_created_create_group
  after insert on auth.users
  for each row execute function public.create_group_for_new_user();

-- Accounts created before this migration also receive their own private group.
insert into public.groups(created_by, name)
select u.id, left(coalesce(nullif(trim(u.raw_user_meta_data->>'group_name'), ''), 'Mi grupo'), 80)
from auth.users u
where not exists (select 1 from public.profiles p where p.user_id = u.id);

insert into public.profiles(user_id, group_id)
select g.created_by, g.id
from public.groups g
where not exists (select 1 from public.profiles p where p.user_id = g.created_by);

alter table public.players add column group_id uuid not null default public.current_group_id() references public.groups(id) on delete cascade;
alter table public.matches add column group_id uuid not null default public.current_group_id() references public.groups(id) on delete cascade;
alter table public.match_players add column group_id uuid not null default public.current_group_id() references public.groups(id) on delete cascade;

alter table public.players add constraint players_group_id_id_key unique (group_id, id);
alter table public.matches add constraint matches_group_id_id_key unique (group_id, id);
alter table public.match_players add constraint match_players_match_group_fk
  foreign key (group_id, match_id) references public.matches(group_id, id) on delete cascade;
alter table public.match_players add constraint match_players_player_group_fk
  foreign key (group_id, player_id) references public.players(group_id, id) on delete restrict;

create index players_group_id_idx on public.players(group_id);
create index matches_group_id_idx on public.matches(group_id);
create index match_players_group_id_idx on public.match_players(group_id);

alter table public.groups enable row level security;
alter table public.profiles enable row level security;
alter table public.players enable row level security;
alter table public.matches enable row level security;
alter table public.match_players enable row level security;

create policy "users read their group" on public.groups for select to authenticated
  using (id = public.current_group_id());
create policy "users read their profile" on public.profiles for select to authenticated
  using (user_id = auth.uid());

create policy "group members manage players" on public.players for all to authenticated
  using (group_id = public.current_group_id()) with check (group_id = public.current_group_id());
create policy "group members manage matches" on public.matches for all to authenticated
  using (group_id = public.current_group_id()) with check (group_id = public.current_group_id());
create policy "group members manage match players" on public.match_players for all to authenticated
  using (group_id = public.current_group_id()) with check (group_id = public.current_group_id());

grant usage on schema public to authenticated;
grant select on public.groups, public.profiles to authenticated;
grant select, insert, update, delete on public.players, public.matches, public.match_players to authenticated;
grant select on public.player_statistics to authenticated;
grant execute on function public.current_group_id() to authenticated;
grant execute on function public.save_match(uuid, date, integer, jsonb) to authenticated;
