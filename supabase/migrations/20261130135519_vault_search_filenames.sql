create or replace function public.vault_search(p_query text)
returns table(path text, preview text, matches integer)
language sql stable security invoker set search_path = '' as $$
    -- Keep the content lookup separate so it can still use the trigram index.
    with body_hits as (
        select f.path,
               substring(f.content from greatest(1, strpos(lower(f.content), lower(p_query)) - 60)
                         for 220) as preview,
               (length(lower(f.content)) - length(replace(lower(f.content), lower(p_query), '')))
                   / greatest(1, length(p_query)) as matches
        from public.vault_files f
        where p_query <> '' and f.content ilike
              '%' || replace(replace(replace(p_query, '\', '\\'), '%', '\%'), '_', '\_') || '%'
    ), document_names as (
        select f.path, lower(split_part(f.path, '/', -1)) as filename
        from public.vault_files f
        where f.content is not null
    ), name_hits as (
        select path, (length(filename) - length(replace(filename, lower(p_query), '')))
                         / greatest(1, length(lower(p_query))) as matches
        from document_names
        where p_query <> '' and strpos(filename, lower(p_query)) > 0
    )
    select path, coalesce(b.preview, 'Filename match') as preview,
           coalesce(b.matches, 0) + coalesce(n.matches, 0) as matches
    from body_hits b full join name_hits n using (path)
    order by (n.path is not null) desc, matches desc, path
    limit 200;
$$;
