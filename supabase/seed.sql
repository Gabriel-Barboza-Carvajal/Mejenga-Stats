-- Run once in Supabase SQL Editor to add the default roster to a fresh project.
-- Safe to rerun: existing names are not duplicated (case-insensitive).
insert into public.players (name)
select defaults.name
from (values ('pelon'), ('daniel'), ('pablo'), ('aldo'), ('ian'), ('janro'), ('gabriel'), ('jeff')) as defaults(name)
where not exists (
  select 1 from public.players p where lower(p.name) = lower(defaults.name)
);
