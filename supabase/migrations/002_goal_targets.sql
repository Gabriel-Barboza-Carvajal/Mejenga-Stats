-- Apply this migration to an existing database created with 001_initial_schema.sql.
alter table public.matches drop constraint if exists matches_target_goals_check;
alter table public.matches add constraint matches_target_goals_check check (target_goals > 0);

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

grant execute on function public.save_match(uuid,date,integer,jsonb) to authenticated;
