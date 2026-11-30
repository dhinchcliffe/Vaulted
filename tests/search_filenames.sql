-- Run against a disposable vault database. All fixtures roll back.
begin;
insert into public.vault_files (path, content) values
    ('Tests/ZvNeedle %_.md', ''),
    ('Tests/ZvNeedle ZvNeedle.md', 'One zvneedle in the body.'),
    ('Tests/Body.md', 'zvneedle zvneedle zvneedle zvneedle'),
    ('Tests/ZvNeedle/Other.md', 'Folder-only match'),
    ('Tests/ZvNeedle.png', null);

do $$
declare
    paths text[];
    counts integer[];
begin
    select array_agg(path order by ordinality), array_agg(matches order by ordinality)
    into paths, counts from public.vault_search('zVnEeDlE') with ordinality;
    if paths is distinct from array['Tests/ZvNeedle ZvNeedle.md', 'Tests/ZvNeedle %_.md', 'Tests/Body.md']
       or counts is distinct from array[3, 1, 4] then
        raise exception 'Unexpected search results: %, %', paths, counts;
    end if;
    if (select preview from public.vault_search('zvneedle') where path = 'Tests/ZvNeedle ZvNeedle.md')
           is distinct from 'One zvneedle in the body.' then
        raise exception 'Body preview changed';
    end if;
    if (select preview from public.vault_search('Needle %_')) is distinct from 'Filename match'
       or exists (select from public.vault_search('')) then
        raise exception 'Literal filename or empty search failed';
    end if;
end;
$$;

insert into public.vault_files (path, content)
select 'Tests/Limit ' || i || '.md', 'zvneedle zvneedle'
from generate_series(1, 201) as i;
do $$
begin
    if (select count(*) from public.vault_search('zvneedle')) <> 200
       or not exists (select from public.vault_search('zvneedle') where path = 'Tests/ZvNeedle %_.md') then
        raise exception 'Filename-only match lost at the result limit';
    end if;
end;
$$;
rollback;
