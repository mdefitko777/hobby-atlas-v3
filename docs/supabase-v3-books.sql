-- Hobby Atlas v3 — 친구와 같이 쓰는 도감 (먼저: 메자스타 태그 구매함 · 좋아요)
--
-- 순서 (Supabase → SQL Editor, 파일 전체를 붙여 넣고 Run):
--   1) Gunpula 저장소 docs/supabase-setup-v3.sql · supabase-v3-fix-grants.sql   (이미 돌림)
--   2) 이 저장소 docs/supabase-v3-photos.sql → supabase-v3-social.sql → supabase-v3-sync.sql (이미 돌림)
--   3) 이 파일 docs/supabase-v3-books.sql
-- 여러 번 돌려도 된다 (if not exists · or replace). 표 · 함수를 새로 만들기만 하고, 있던 표는 건드리지 않는다.
--
-- 돌리기 전 앱: 친구 서랍의 「같이 쓰기」가 숨겨진다 (함수가 없으면 앱이 알아서 감춘다).
--
-- 흐름
--   A 가 친구 B 에게 「메자스타 도감 같이 쓰기」 요청 (A 의 지금 표시가 처음 내용)
--   → B 의 친구 서랍에 빨간 점 → 눌러서 설명 카드 → 수락 · 거절
--   → 수락: B 의 표시를 합친다 (둘 다 있으면 구매함 > 좋아요), A 에게 「수락했어요」 빨간 점
--   → 그 뒤로 둘 다 같은 도감에 표시 — 한 칸에 마지막으로 바꾼 사람의 것이 남고, 누가 표시했는지도 남는다
--   → 그만 쓰기: 둘 다 그때 내용을 각자 기기에 그대로 가진다 (서버 쪽 줄은 ended, 상대에게 알림)
--   친구를 끊으면 다음 저장 때 ended.
--
-- 만드는 것
--   1. 표 gunpula_v3_shared_books — 요청 · 같이 쓰기 한 줄. 직접 읽기 · 쓰기 막음, RPC 로만
--      items = { "<태그 id>": {"s": "owned" | "liked" | "none", "by": "<user uuid>", "at": "<시각>"} }
--      ("none" = 지운 표시 — 지운 것도 상대에게 전해지게 남긴다)
--   2. RPC
--      gunpula_v3_get_books()                                   내 요청 · 같이 쓰기 목록 (빨간 점 = notice)
--      gunpula_v3_book_invite(p_handle, p_kind, p_items)        요청 보내기
--      gunpula_v3_book_respond(p_book, p_accept, p_items)       받은 요청 수락(내 표시 합치기) · 거절
--      gunpula_v3_book_save(p_book, p_changes)                  바뀐 칸만 보내기 → 합친 결과
--      gunpula_v3_book_end(p_book)                              그만 쓰기 (요청 취소도 이것)
--      gunpula_v3_book_seen(p_book)                             알림 봤음 (빨간 점 끄기)
--   목록 · 결과의 items 는 "by" 를 "me" · "friend" 로 바꿔서 준다 (상대 uuid 를 앱에 내보내지 않는다).

-- ---------------------------------------------------------------------------
-- 1. 표
-- ---------------------------------------------------------------------------

create table if not exists public.gunpula_v3_shared_books (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('mezastar')),
  owner_id uuid not null references auth.users(id) on delete cascade,    -- 요청한 사람
  partner_id uuid not null references auth.users(id) on delete cascade,  -- 요청 받은 사람
  status text not null default 'pending' check (status in ('pending', 'active', 'declined', 'ended')),
  items jsonb not null default '{}'::jsonb,
  revision bigint not null default 0,
  owner_seen boolean not null default true,     -- false = 요청한 사람에게 보일 알림이 있다 (수락 · 거절 · 상대가 그만둠)
  partner_seen boolean not null default false,  -- false = 받은 사람에게 보일 알림이 있다 (새 요청 · 상대가 그만둠)
  ended_by uuid,
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  updated_at timestamptz not null default now(),
  constraint gunpula_v3_book_not_self check (owner_id <> partner_id)
);

-- 두 사람 · 한 종류에 살아 있는 줄(요청 중 · 같이 쓰는 중)은 하나만
create unique index if not exists gunpula_v3_shared_books_live
  on public.gunpula_v3_shared_books (least(owner_id, partner_id), greatest(owner_id, partner_id), kind)
  where status in ('pending', 'active');
create index if not exists gunpula_v3_shared_books_partner on public.gunpula_v3_shared_books (partner_id);
create index if not exists gunpula_v3_shared_books_owner on public.gunpula_v3_shared_books (owner_id);

alter table public.gunpula_v3_shared_books enable row level security;
revoke all on public.gunpula_v3_shared_books from anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. 도우미 (내부용, EXECUTE 없음)
-- ---------------------------------------------------------------------------

-- 앱이 보낸 표시를 믿을 수 있는 모양으로: 그 종류의 태그 id 만 · s 는 정해진 값만 · by = 보낸 사람 · at = 지금
create or replace function public.gunpula_v3_book_clean(p_items jsonb, p_kind text, p_by uuid, p_allow_none boolean)
returns jsonb
language sql
stable  -- now() 를 쓰므로 immutable 이 아니다
as $$
  select coalesce(jsonb_object_agg(e.key, jsonb_build_object('s', e.value ->> 's', 'by', p_by, 'at', now())), '{}'::jsonb)
    from jsonb_each(case when jsonb_typeof(p_items) = 'object' then p_items else '{}'::jsonb end) e
   where p_kind = 'mezastar' and e.key like 'mz-%' and length(e.key) <= 120
     and jsonb_typeof(e.value) = 'object'
     and (e.value ->> 's' in ('owned', 'liked') or (p_allow_none and e.value ->> 's' = 'none'));
$$;

-- 수락할 때 두 사람 표시 합치기: 한쪽에만 있으면 그대로, 둘 다 있으면 구매함 > 좋아요 (같으면 요청한 사람 것)
create or replace function public.gunpula_v3_book_union(p_a jsonb, p_b jsonb)
returns jsonb
language sql
immutable
as $$
  select coalesce(jsonb_object_agg(k, v), '{}'::jsonb) from (
    select coalesce(a.key, b.key) as k,
           case
             when b.value is null then a.value
             when a.value is null then b.value
             when (case b.value ->> 's' when 'owned' then 2 when 'liked' then 1 else 0 end)
                > (case a.value ->> 's' when 'owned' then 2 when 'liked' then 1 else 0 end) then b.value
             else a.value
           end as v
      from jsonb_each(p_a) a full outer join jsonb_each(p_b) b on a.key = b.key
  ) m;
$$;

-- 앱에 줄 한 줄 — by 는 me · friend 로, 상대는 공개 프로필(이름 · 아이디)만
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
    'revision', b.revision,
    'created_at', b.created_at,
    'responded_at', b.responded_at,
    'updated_at', b.updated_at
  );
$$;

-- ---------------------------------------------------------------------------
-- 3. RPC
-- ---------------------------------------------------------------------------

-- 요청 중 · 같이 쓰는 중 + 아직 안 본 알림(거절 · 그만둠)
create or replace function public.gunpula_v3_get_books()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  me uuid;
  out jsonb;
begin
  perform public.gunpula_v3_ensure_self();
  me := auth.uid();
  select coalesce(jsonb_agg(public.gunpula_v3_book_json(b, me) order by b.created_at desc), '[]'::jsonb)
    into out
    from public.gunpula_v3_shared_books b
   where (b.owner_id = me or b.partner_id = me)
     and (b.status in ('pending', 'active')
          or (b.owner_id = me and not b.owner_seen)
          or (b.partner_id = me and not b.partner_seen and b.status <> 'declined'));
  return out;
end;
$$;

create or replace function public.gunpula_v3_book_invite(p_handle text, p_kind text, p_items jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  me uuid;
  target uuid;
  live public.gunpula_v3_shared_books%rowtype;
begin
  perform public.gunpula_v3_ensure_self();
  me := auth.uid();
  if p_kind is distinct from 'mezastar' then
    raise exception 'gunpula bad book kind' using errcode = '22023';
  end if;
  select u.user_id into target from public.gunpula_v3_users u
   where u.handle = public.gunpula_v3_norm_handle(p_handle);
  if target is null then
    raise exception 'gunpula user not found' using errcode = '22023';
  end if;
  if not public.gunpula_v3_are_friends(me, target) then
    raise exception 'gunpula not friends' using errcode = '42501';
  end if;

  select * into live from public.gunpula_v3_shared_books b
   where b.kind = p_kind and b.status in ('pending', 'active')
     and ((b.owner_id = me and b.partner_id = target) or (b.owner_id = target and b.partner_id = me));
  if found then
    if live.status = 'pending' and live.partner_id = me then
      raise exception 'gunpula book request waiting for you' using errcode = '23505';
    end if;
    raise exception 'gunpula book exists' using errcode = '23505';
  end if;

  insert into public.gunpula_v3_shared_books (kind, owner_id, partner_id, items)
  values (p_kind, me, target, public.gunpula_v3_book_clean(p_items, p_kind, me, false));
  return public.gunpula_v3_get_books();
end;
$$;

create or replace function public.gunpula_v3_book_respond(p_book uuid, p_accept boolean, p_items jsonb default '{}'::jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  me uuid;
  b public.gunpula_v3_shared_books%rowtype;
begin
  perform public.gunpula_v3_ensure_self();
  me := auth.uid();
  select * into b from public.gunpula_v3_shared_books
   where id = p_book and partner_id = me and status = 'pending' for update;
  if not found then
    raise exception 'gunpula book not found' using errcode = '22023';
  end if;

  if not coalesce(p_accept, false) then
    update public.gunpula_v3_shared_books
       set status = 'declined', responded_at = now(), updated_at = now(), owner_seen = false, partner_seen = true
     where id = p_book;
  else
    if not public.gunpula_v3_are_friends(me, b.owner_id) then
      raise exception 'gunpula not friends' using errcode = '42501';
    end if;
    update public.gunpula_v3_shared_books
       set status = 'active',
           items = public.gunpula_v3_book_union(b.items, public.gunpula_v3_book_clean(p_items, b.kind, me, false)),
           revision = b.revision + 1,
           responded_at = now(), updated_at = now(), owner_seen = false, partner_seen = true
     where id = p_book;
  end if;
  return public.gunpula_v3_get_books();
end;
$$;

-- 바뀐 칸만 받아 덮어쓴다 (마지막으로 바꾼 사람 것이 남는다) → 합친 결과 한 줄
create or replace function public.gunpula_v3_book_save(p_book uuid, p_changes jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  me uuid;
  b public.gunpula_v3_shared_books%rowtype;
  merged jsonb;
begin
  perform public.gunpula_v3_ensure_self();
  me := auth.uid();
  select * into b from public.gunpula_v3_shared_books
   where id = p_book and (owner_id = me or partner_id = me) and status = 'active' for update;
  if not found then
    raise exception 'gunpula book not active' using errcode = '22023';
  end if;
  -- 친구를 끊었으면 같이 쓰기도 끝 (둘 다 알림)
  if not public.gunpula_v3_are_friends(b.owner_id, b.partner_id) then
    update public.gunpula_v3_shared_books
       set status = 'ended', ended_by = me, updated_at = now(), owner_seen = false, partner_seen = false
     where id = p_book;
    raise exception 'gunpula not friends' using errcode = '42501';
  end if;

  merged := b.items || public.gunpula_v3_book_clean(p_changes, b.kind, me, true);
  if pg_column_size(merged) > 1048576 then
    raise exception 'gunpula book too large' using errcode = '54000';
  end if;
  update public.gunpula_v3_shared_books
     set items = merged, revision = b.revision + 1, updated_at = now()
   where id = p_book
  returning * into b;
  return public.gunpula_v3_book_json(b, me);
end;
$$;

-- 그만 쓰기 · 보낸 요청 취소 — 상대에게 알림. 표시는 각자 기기에 그대로 남는다 (앱이 지우지 않는다)
create or replace function public.gunpula_v3_book_end(p_book uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  me uuid;
  b public.gunpula_v3_shared_books%rowtype;
begin
  perform public.gunpula_v3_ensure_self();
  me := auth.uid();
  select * into b from public.gunpula_v3_shared_books
   where id = p_book and (owner_id = me or partner_id = me) and status in ('pending', 'active') for update;
  if not found then
    raise exception 'gunpula book not found' using errcode = '22023';
  end if;
  update public.gunpula_v3_shared_books
     set status = 'ended', ended_by = me, updated_at = now(),
         -- 요청 취소(아직 pending)는 받은 사람에게 알리지 않는다 — 빨간 점만 사라진다
         owner_seen = (b.owner_id = me),
         partner_seen = (b.partner_id = me or b.status = 'pending')
   where id = p_book;
  return public.gunpula_v3_get_books();
end;
$$;

create or replace function public.gunpula_v3_book_seen(p_book uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  me uuid;
begin
  perform public.gunpula_v3_ensure_self();
  me := auth.uid();
  update public.gunpula_v3_shared_books
     set owner_seen = case when owner_id = me then true else owner_seen end,
         -- 받은 요청은 수락 · 거절해야 꺼진다 (보기만 해서는 그대로)
         partner_seen = case when partner_id = me and status <> 'pending' then true else partner_seen end
   where id = p_book and (owner_id = me or partner_id = me);
  return public.gunpula_v3_get_books();
end;
$$;

-- ---------------------------------------------------------------------------
-- 4. 권한
-- ---------------------------------------------------------------------------

revoke all on function public.gunpula_v3_book_clean(jsonb, text, uuid, boolean) from public, anon, authenticated;
revoke all on function public.gunpula_v3_book_union(jsonb, jsonb) from public, anon, authenticated;
revoke all on function public.gunpula_v3_book_json(public.gunpula_v3_shared_books, uuid) from public, anon, authenticated;
revoke all on function public.gunpula_v3_get_books() from public, anon, authenticated;
revoke all on function public.gunpula_v3_book_invite(text, text, jsonb) from public, anon, authenticated;
revoke all on function public.gunpula_v3_book_respond(uuid, boolean, jsonb) from public, anon, authenticated;
revoke all on function public.gunpula_v3_book_save(uuid, jsonb) from public, anon, authenticated;
revoke all on function public.gunpula_v3_book_end(uuid) from public, anon, authenticated;
revoke all on function public.gunpula_v3_book_seen(uuid) from public, anon, authenticated;
grant execute on function public.gunpula_v3_get_books() to authenticated;
grant execute on function public.gunpula_v3_book_invite(text, text, jsonb) to authenticated;
grant execute on function public.gunpula_v3_book_respond(uuid, boolean, jsonb) to authenticated;
grant execute on function public.gunpula_v3_book_save(uuid, jsonb) to authenticated;
grant execute on function public.gunpula_v3_book_end(uuid) to authenticated;
grant execute on function public.gunpula_v3_book_seen(uuid) to authenticated;

-- PostgREST 가 새 함수를 바로 보게
notify pgrst, 'reload schema';
