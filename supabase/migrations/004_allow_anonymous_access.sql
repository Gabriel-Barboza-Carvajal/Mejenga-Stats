-- Enable the no-login prototype. Anyone with the app URL and public key can
-- read and modify these records, so only use this for data meant to be public.
grant usage on schema public to anon;
grant select, insert, update, delete on public.players, public.matches, public.match_players to anon;
grant select on public.player_statistics to anon;
grant execute on function public.save_match(uuid, date, integer, jsonb) to anon;

drop policy if exists "anonymous access players" on public.players;
create policy "anonymous access players" on public.players for all to anon using (true) with check (true);

drop policy if exists "anonymous access matches" on public.matches;
create policy "anonymous access matches" on public.matches for all to anon using (true) with check (true);

drop policy if exists "anonymous access match players" on public.match_players;
create policy "anonymous access match players" on public.match_players for all to anon using (true) with check (true);
