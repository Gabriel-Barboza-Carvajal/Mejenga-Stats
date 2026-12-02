-- Run this in Supabase SQL Editor for existing projects so the authenticated
-- client can use the tables, view, and transactional match RPC under RLS.
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.players, public.matches, public.match_players to authenticated;
grant select on public.player_statistics to authenticated;
grant execute on function public.save_match(uuid, date, integer, jsonb) to authenticated;
