-- Public visitors can browse group names and player summaries without access to raw match records.
revoke all on public.groups, public.profiles, public.players, public.matches, public.match_players from anon;
revoke all on public.player_statistics from anon;
grant usage on schema public to anon;

create or replace view public.public_groups with (security_barrier = true) as
select g.id, g.name, g.created_at,
  count(distinct p.id)::integer as active_players,
  count(distinct m.id)::integer as match_count
from public.groups g
left join public.players p on p.group_id = g.id and p.is_active
left join public.matches m on m.group_id = g.id
group by g.id, g.name, g.created_at;

create or replace view public.public_group_statistics with (security_barrier = true) as
with scores as (
  select m.id as match_id, m.group_id,
    coalesce(sum(mp.goals) filter (where mp.team = 'A'), 0)::integer as score_a,
    coalesce(sum(mp.goals) filter (where mp.team = 'B'), 0)::integer as score_b
  from public.matches m
  join public.match_players mp on mp.group_id = m.group_id and mp.match_id = m.id
  group by m.id, m.group_id
), player_totals as (
  select p.group_id, p.id as player_id, p.name,
    count(m.id)::integer as played,
    count(m.id) filter (where (s.score_a > s.score_b and mp.team = 'A') or (s.score_b > s.score_a and mp.team = 'B'))::integer as wins,
    coalesce(sum(mp.goals), 0)::integer as goals
  from public.players p
  left join public.match_players mp on mp.group_id = p.group_id and mp.player_id = p.id
  left join public.matches m on m.group_id = mp.group_id and m.id = mp.match_id
  left join scores s on s.group_id = m.group_id and s.match_id = m.id
  where p.is_active
  group by p.group_id, p.id, p.name
)
select group_id, player_id, name, played, wins,
  (played - wins)::integer as losses,
  goals,
  case when played = 0 then 0::double precision else round(100.0 * wins / played, 1)::double precision end as win_rate,
  case when played = 0 then 0::double precision else round(goals::numeric / played, 2)::double precision end as average_goals
from player_totals;

grant select on public.public_groups, public.public_group_statistics to anon, authenticated;
