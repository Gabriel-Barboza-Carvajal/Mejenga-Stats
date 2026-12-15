-- Add accurate whole-group goal totals for the public overview.
create or replace view public.public_groups with (security_barrier = true) as
with player_counts as (
  select group_id, count(*)::integer as active_players
  from public.players where is_active group by group_id
), match_totals as (
  select m.group_id, m.id as match_id, coalesce(sum(mp.goals), 0)::integer as goals
  from public.matches m
  left join public.match_players mp on mp.group_id = m.group_id and mp.match_id = m.id
  group by m.group_id, m.id
), group_totals as (
  select group_id, count(*)::integer as match_count,
    coalesce(sum(goals), 0)::integer as total_goals,
    coalesce(avg(goals), 0)::double precision as average_goals_per_match
  from match_totals group by group_id
)
select g.id, g.name, g.created_at,
  coalesce(pc.active_players, 0)::integer as active_players,
  coalesce(gt.match_count, 0)::integer as match_count,
  coalesce(gt.total_goals, 0)::integer as total_goals,
  coalesce(gt.average_goals_per_match, 0)::double precision as average_goals_per_match
from public.groups g
left join player_counts pc on pc.group_id = g.id
left join group_totals gt on gt.group_id = g.id;

grant select on public.public_groups to anon, authenticated;
