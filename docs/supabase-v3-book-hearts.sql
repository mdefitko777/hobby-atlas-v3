-- Hobby Atlas v3 — 같이 쓰는 메자스타 도감에 서로의 하트 (2026-12-27)
--
-- 순서 (Supabase → SQL Editor, 파일 전체를 붙여 넣고 Run):
--   docs/supabase-v3-books.sql 을 이미 돌린 뒤에 이 파일 하나.
-- 여러 번 돌려도 된다 (if not exists · or replace). 있던 줄 · 표시는 그대로 두고 칸 둘과 함수만 더한다.
--
-- 돌리기 전 앱: 내 하트만 보인다 (상대 하트 줄 · 「나 · 상대 · 둘」 고르기가 숨겨진다). 나머지는 그대로 쓴다.
--
-- 하트는 사람마다 따로다 — 구매함 · 갖고 싶음처럼 한 칸에 하나가 아니다.
--   hearts = { "<user uuid>": { "<태그 id>": 1 | 2 | 3 } }
--   앱은 내 하트 전체를 보낸다 (gunpula_v3_book_hearts) — 바뀌면 덮어쓴다.
--   목록 · 결과에는 my_hearts · friend_hearts 로 준다 (상대 uuid 를 앱에 내보내지 않는다).
--
-- 하트 모양도 사람마다 (2026-12-27 더함 — 이 파일을 다시 돌리면 된다):
--   heart_styles = { "<user uuid>": { "t": "<전체 모양 id>", "tags": { "<태그 id>": "<모양 id>" } } }
--   모양 id = 영문 소문자 · 숫자 · : · - 만, 80자까지 (lib/logic/heart_style.dart). 태그마다는 2000장까지.
--   앱은 내 모양 전체를 보낸다 (gunpula_v3_book_heart_style). 목록에는 my_heart_style · friend_heart_style.

-- ---------------------------------------------------------------------------
-- 1. 칸
-- ---------------------------------------------------------------------------

alter table public.gunpula_v3_shared_books
  add column if not exists hearts jsonb not null default '{}'::jsonb;

alter table public.gunpula_v3_shared_books
  add column if not exists heart_styles jsonb not null default '{}'::jsonb;

-- ---------------------------------------------------------------------------
-- 2. 앱에 줄 한 줄 — books.sql 의 것에 my_hearts · friend_hearts · my_heart_style · friend_heart_style 을 더했다
-- ---------------------------------------------------------------------------

create or replace function public.gunpula_v3_book_json(b public.gunpula_v3_shared_books, p_me uuid)
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'id', b.id,
    'kind', b.kind,
    'status', b.status,
    'role', case when b.owner_id = p_me then 'owner' else 'partner' end,
    'incoming', b.status = 'pending' and b.partner_id = p_me,
    'notice', case when b.owner_id = p_me then not b.owner_seen else not b.partner_seen end,
    'ended_by_me', b.ended_by is not null and b.ended_by = p_me,
    'friend', public.gunpula_v3_public_profile(case when b.owner_id = p_me then b.partner_id else b.owner_id end),
    'items', (
      select coalesce(jsonb_object_agg(e.key, jsonb_build_object(
               's', e.value ->> 's',
               'by', case when e.value ->> 'by' = p_me::text then 'me' else 'friend' end,
               'at', e.value ->> 'at')), '{}'::jsonb)
        from jsonb_each(b.items) e
    ),
    'my_hearts', coalesce(b.hearts -> p_me::text, '{}'::jsonb),
    'friend_hearts', coalesce(
      b.hearts -> (case when b.owner_id = p_me then b.partner_id else b.owner_id end)::text, '{}'::jsonb),
    'my_heart_style', coalesce(b.heart_styles -> p_me::text, '{"t": "", "tags": {}}'::jsonb),
    'friend_heart_style', coalesce(
      b.heart_styles -> (case when b.owner_id = p_me then b.partner_id else b.owner_id end)::text,
      '{"t": "", "tags": {}}'::jsonb),
    'revision', b.revision,
    'created_at', b.created_at,
    'responded_at', b.responded_at,
    'updated_at', b.updated_at
  );
$$;

-- ---------------------------------------------------------------------------
-- 3. RPC — 내 하트 전체 보내기 (같이 쓰는 중일 때만) → 그 한 줄
-- ---------------------------------------------------------------------------

create or replace function public.gunpula_v3_book_hearts(p_book uuid, p_hearts jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  me uuid;
  b public.gunpula_v3_shared_books%rowtype;
  clean jsonb;
begin
  perform public.gunpula_v3_ensure_self();
  me := auth.uid();
  select * into b from public.gunpula_v3_shared_books
   where id = p_book and (owner_id = me or partner_id = me) and status = 'active' for update;
  if not found then
    raise exception 'gunpula book not active' using errcode = '22023';
  end if;
  -- 메자스타 태그 id 만 · 1 ~ 3 만
  select coalesce(jsonb_object_agg(e.key, (e.value #>> '{}')::int), '{}'::jsonb)
    into clean
    from jsonb_each(case when jsonb_typeof(p_hearts) = 'object' then p_hearts else '{}'::jsonb end) e
   where e.key like 'mz-%' and length(e.key) <= 120
     and jsonb_typeof(e.value) = 'number'
     and (e.value #>> '{}') in ('1', '2', '3');
  if pg_column_size(clean) > 262144 then
    raise exception 'gunpula hearts too large' using errcode = '54000';
  end if;
  update public.gunpula_v3_shared_books
     set hearts = coalesce(b.hearts, '{}'::jsonb) || jsonb_build_object(me::text, clean), updated_at = now()
   where id = p_book
  returning * into b;
  return public.gunpula_v3_book_json(b, me);
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. RPC — 내 하트 모양 보내기 (같이 쓰는 중일 때만) → 그 한 줄
-- ---------------------------------------------------------------------------

create or replace function public.gunpula_v3_book_heart_style(p_book uuid, p_style jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  me uuid;
  b public.gunpula_v3_shared_books%rowtype;
  theme text;
  tags jsonb;
begin
  perform public.gunpula_v3_ensure_self();
  me := auth.uid();
  select * into b from public.gunpula_v3_shared_books
   where id = p_book and (owner_id = me or partner_id = me) and status = 'active' for update;
  if not found then
    raise exception 'gunpula book not active' using errcode = '22023';
  end if;
  -- 전체 모양: id 모양이 아니면 '' (= 기본)
  theme := case when jsonb_typeof(p_style) = 'object' and jsonb_typeof(p_style -> 't') = 'string'
                 and (p_style ->> 't') ~ '^[a-z0-9:-]{1,80}$'
                then p_style ->> 't' else '' end;
  -- 태그마다: 메자스타 태그 id · id 모양만 · 2000장까지
  select coalesce(jsonb_object_agg(k, v), '{}'::jsonb)
    into tags
    from (
      select e.key as k, e.value as v
        from jsonb_each(case when jsonb_typeof(p_style) = 'object' and jsonb_typeof(p_style -> 'tags') = 'object'
                             then p_style -> 'tags' else '{}'::jsonb end) e
       where e.key like 'mz-%' and length(e.key) <= 120
         and jsonb_typeof(e.value) = 'string'
         and (e.value #>> '{}') ~ '^[a-z0-9:-]{1,80}$'
       order by e.key
       limit 2000
    ) t;
  if pg_column_size(tags) > 262144 then
    raise exception 'gunpula heart style too large' using errcode = '54000';
  end if;
  update public.gunpula_v3_shared_books
     set heart_styles = coalesce(b.heart_styles, '{}'::jsonb)
                        || jsonb_build_object(me::text, jsonb_build_object('t', theme, 'tags', tags)),
         updated_at = now()
   where id = p_book
  returning * into b;
  return public.gunpula_v3_book_json(b, me);
end;
$$;

-- ---------------------------------------------------------------------------
-- 5. 권한
-- ---------------------------------------------------------------------------

revoke all on function public.gunpula_v3_book_json(public.gunpula_v3_shared_books, uuid) from public, anon, authenticated;
revoke all on function public.gunpula_v3_book_hearts(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.gunpula_v3_book_hearts(uuid, jsonb) to authenticated;
revoke all on function public.gunpula_v3_book_heart_style(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.gunpula_v3_book_heart_style(uuid, jsonb) to authenticated;

-- PostgREST 가 새 함수를 바로 보게
notify pgrst, 'reload schema';
