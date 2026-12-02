create extension if not exists pgcrypto;

create table if not exists public.players (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 1 and 80),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.matches (
  id uuid primary key default gen_random_uuid(),
  played_at date not null,
  target_goals integer not null check (target_goals > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.match_players (
  id uuid primary key default gen_random_uuid(),
  match_id uuid not null references public.matches(id) on delete cascade,
  player_id uuid not null references public.players(id) on delete restrict,
  team text not null check (team in ('A', 'B')),
  goals integer not null default 0 check (goals >= 0),
  unique (match_id, player_id)
);

create index if not exists match_players_player_id_idx on public.match_players(player_id);
create index if not exists matches_played_at_idx on public.matches(played_at desc);

-- Atomic create/update: invalid results raise an exception and roll back all writes.
create or replace function public.save_match(
  p_match_id uuid,
  p_played_at date,
  p_target_goals integer,
  p_participants jsonb
) returns uuid language plpgsql security invoker set search_path = public as $$
declare
  v_match_id uuid := coalesce(p_match_id, gen_random_uuid());
  v_count integer;
  v_a integer;
  v_b integer;
begin
  if p_target_goals is null or p_target_goals < 1 then raise exception 'La meta debe ser al menos 1 gol'; end if;
  if jsonb_typeof(p_participants) <> 'array' then raise exception 'Participantes inválidos'; end if;
  select count(*), coalesce(sum((x->>'goals')::integer) filter (where x->>'team'='A'),0),
         coalesce(sum((x->>'goals')::integer) filter (where x->>'team'='B'),0)
    into v_count, v_a, v_b from jsonb_array_elements(p_participants) x;
  if v_count < 2 then raise exception 'Se requiere al menos un jugador por equipo'; end if;
  if exists(select 1 from jsonb_array_elements(p_participants) x where x->>'team' not in ('A','B') or coalesce((x->>'goals')::integer,-1)<0) then raise exception 'Participante inválido'; end if;
  if (select count(distinct x->>'player_id') from jsonb_array_elements(p_participants) x) <> v_count then raise exception 'Un jugador no puede repetirse'; end if;
  if not exists(select 1 from jsonb_array_elements(p_participants) x where x->>'team'='A') or not exists(select 1 from jsonb_array_elements(p_participants) x where x->>'team'='B') then raise exception 'Se requiere al menos un jugador por equipo'; end if;
  if greatest(v_a,v_b)<p_target_goals or v_a=v_b then raise exception 'El resultado no cumple la meta o termina empatado'; end if;

  if p_match_id is null then
    insert into public.matches(id,played_at,target_goals) values(v_match_id,p_played_at,p_target_goals);
  else
    update public.matches set played_at=p_played_at,target_goals=p_target_goals,updated_at=now() where id=v_match_id;
    if not found then raise exception 'Partido no encontrado'; end if;
    delete from public.match_players where match_id=v_match_id;
  end if;
  insert into public.match_players(match_id,player_id,team,goals)
  select v_match_id,(x->>'player_id')::uuid,x->>'team',(x->>'goals')::integer from jsonb_array_elements(p_participants) x;
  return v_match_id;
end; $$;

create or replace view public.player_statistics with (security_invoker = true) as
with scores as (
  select m.id as match_id, m.played_at, mp.player_id, mp.team, mp.goals,
    coalesce(sum(mp.goals) filter(where mp.team='A') over(partition by m.id),0) as score_a,
    coalesce(sum(mp.goals) filter(where mp.team='B') over(partition by m.id),0) as score_b
  from public.matches m join public.match_players mp on mp.match_id=m.id
), outcomes as (
  select *, (score_a>score_b and team='A') or (score_b>score_a and team='B') as won
  from scores
)
select p.id as player_id,p.name,p.is_active,count(o.match_id)::integer as played,
  count(o.match_id) filter(where o.won)::integer as wins,
  count(o.match_id) filter(where not o.won)::integer as losses,
  coalesce(sum(o.goals),0)::integer as goals,
  case when count(o.match_id)=0 then 0 else round(100.0*count(o.match_id) filter(where o.won)/count(o.match_id),1) end as win_rate,
  case when count(o.match_id)=0 then 0 else round(sum(o.goals)::numeric/count(o.match_id),2) end as average_goals
from public.players p left join outcomes o on o.player_id=p.id group by p.id,p.name,p.is_active;

alter table public.players enable row level security;
alter table public.matches enable row level security;
alter table public.match_players enable row level security;

-- Private single-admin MVP: create the admin in Supabase Auth; authenticated users can manage data.
create policy "authenticated users manage players" on public.players for all to authenticated using (true) with check (true);
create policy "authenticated users manage matches" on public.matches for all to authenticated using (true) with check (true);
create policy "authenticated users manage match players" on public.match_players for all to authenticated using (true) with check (true);
grant select on public.player_statistics to authenticated;
grant execute on function public.save_match(uuid,date,integer,jsonb) to authenticated;
