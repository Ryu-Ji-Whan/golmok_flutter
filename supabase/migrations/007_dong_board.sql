-- 골목대장 3판: 동네별 2주 리더보드 + 1등 골목대장 랜드마크 (7번째 수정, 2026-12-31)
-- 006까지 실행한 뒤, 이 파일 전체를 SQL Editor에 붙여 넣고 Run. 여러 번 실행해도 괜찮다.
--
-- 바뀌는 점
--   · 2주(한국 시간 월요일 0시, 2026-01-05부터 14일씩)마다 동네별 점수를 겨룬다 (dong_scores)
--     점수 = 그 동에 들른 날 ×3 + 연속 출석 일수 ×3 + 점유율 1%당 2점 + 걸은 거리 1km당 1점 (앱이 계산해서 올림)
--   · 지난 2주 1등 = 이번 2주의 "1등 골목대장". 자기 스티커 하나를 골라 그 동네 랜드마크로 세운다 (dong_kings)
--     그 동네를 보는 사람 모두에게 그 자리 하나가 보인다 (1등 본인이 고른 곳만, 사용자 결정 2026-12-31)
--   · 리더보드에 나 숨기기(profiles.hide_rank)를 켠 사람은 순위·1등에서 빠진다
--   · 다른 사람 점수 줄은 직접 못 읽고, 아래 함수로 닉네임·점수만 받는다
--   · 데모라 점수 재료(들른 날·출석·점유율·거리)는 앱이 보낸 값을 범위만 잘라 믿는다 (서버 검증은 나중에)
--   · 랜드마크 자리는 원본 스티커(spots)에서 그때그때 읽는다. 원본을 지우거나 unclaim_king으로 내리면 사라진다

-- 지금 몇 번째 2주인지 (2026-01-05 월요일 = 0번)
create or replace function public.board_period()
returns int
language sql
stable
as $$
  select floor(((now() at time zone 'Asia/Seoul')::date - date '2026-01-05') / 14.0)::int;
$$;
grant execute on function public.board_period() to anon, authenticated;

create table if not exists public.dong_scores (
  user_id    uuid not null default auth.uid() references auth.users on delete cascade,
  dong       text not null,
  period     int  not null,
  score      int  not null default 0,
  visits     int  not null default 0,
  streak     int  not null default 0,
  occupancy  real not null default 0,
  meters     int  not null default 0,
  updated_at timestamptz not null default now(),
  primary key (user_id, dong, period)
);
create index if not exists dong_scores_dong_period on public.dong_scores (dong, period, score desc);
alter table public.dong_scores enable row level security;
drop policy if exists "본인" on public.dong_scores;
create policy "본인" on public.dong_scores for select using (auth.uid() = user_id);

-- 내 점수 올리기 (지금 2주에만, 값은 범위 안으로 자른다)
create or replace function public.save_dong_score(dong_code text, v int, st int, occ real, m int)
returns int
language plpgsql
security definer
set search_path = public
as $$
declare
  vv int := least(greatest(coalesce(v, 0), 0), 14);
  ss int := least(greatest(coalesce(st, 0), 0), 3650);
  oo real := least(greatest(coalesce(occ, 0), 0), 100);
  mm int := least(greatest(coalesce(m, 0), 0), 300000);
  sc int;
begin
  if auth.uid() is null then raise exception 'login required'; end if;
  if dong_code !~ '^[0-9]{10}$' then raise exception 'bad dong'; end if;
  sc := vv * 3 + ss * 3 + round(oo * 2)::int + (mm / 1000);
  insert into public.dong_scores (user_id, dong, period, score, visits, streak, occupancy, meters, updated_at)
  values (auth.uid(), dong_code, public.board_period(), sc, vv, ss, oo, mm, now())
  on conflict (user_id, dong, period)
  do update set score = excluded.score, visits = excluded.visits, streak = excluded.streak,
                occupancy = excluded.occupancy, meters = excluded.meters,
                updated_at = case when public.dong_scores.score = excluded.score then public.dong_scores.updated_at else now() end;
  return sc;
end;
$$;
revoke all on function public.save_dong_score(text, int, int, real, int) from public, anon;
grant execute on function public.save_dong_score(text, int, int, real, int) to authenticated;

-- 1등 골목대장이 세운 랜드마크 (동네마다 2주에 하나)
create table if not exists public.dong_kings (
  dong       text not null,
  period     int  not null,
  user_id    uuid not null references auth.users on delete cascade,
  spot_id    text,
  title      text,
  sticker_id text,
  lat        double precision,
  lng        double precision,
  created_at timestamptz not null default now(),
  primary key (dong, period)
);
alter table public.dong_kings enable row level security;
-- 직접 읽기·쓰기 없음 (아래 함수로만)

-- 한 동네·한 2주의 1등 (점수 같으면 먼저 그 점수가 된 사람)
create or replace function public._dong_winner(dong_code text, p int)
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select s.user_id
  from public.dong_scores s join public.profiles pr on pr.user_id = s.user_id
  where s.dong = dong_code and s.period = p and s.score > 0 and not pr.hide_rank
  order by s.score desc, s.updated_at asc
  limit 1;
$$;
revoke all on function public._dong_winner(text, int) from public, anon, authenticated;

-- 한 동네의 이번 2주 순위 (위 30명 + 나) + 전체 인원 + 내 순위
create or replace function public.dong_board(dong_code text)
returns table (rank int, nickname text, character_id text, score int, is_me boolean, people int)
language sql
stable
security definer
set search_path = public
as $$
  with r as (
    select s.user_id, pr.nickname, pr.character_id, s.score,
           (rank() over (order by s.score desc, s.updated_at asc))::int as rank
    from public.dong_scores s join public.profiles pr on pr.user_id = s.user_id
    where s.dong = dong_code and s.period = public.board_period() and s.score > 0
      and (not pr.hide_rank or s.user_id = auth.uid())
  )
  select r.rank, r.nickname, r.character_id, r.score, (r.user_id = auth.uid()), (select count(*) from r)::int
  from r
  where r.rank <= 30 or r.user_id = auth.uid()
  order by r.rank;
$$;
revoke all on function public.dong_board(text) from public, anon;
grant execute on function public.dong_board(text) to authenticated;

-- 동네들의 이번 2주 1등 골목대장 (지난 2주 1등). 랜드마크를 세웠으면 자리·스티커도
create or replace function public.dong_kings_of(dong_codes text[])
returns table (dong text, nickname text, character_id text, is_me boolean, title text, sticker_id text, lat double precision, lng double precision, until_day date)
language sql
stable
security definer
set search_path = public
as $$
  with w as (
    select d as dong, public._dong_winner(d, public.board_period() - 1) as user_id
    from unnest(dong_codes[1:200]) as d
  )
  -- 자리·스티커·제목은 지금 남아 있는 원본 스티커에서 읽는다 (원본을 지우면 랜드마크도 사라짐)
  select w.dong, pr.nickname, pr.character_id, (w.user_id = auth.uid()), sp.title, sp.sticker_id, sp.lat, sp.lng,
         (date '2026-01-05' + (public.board_period() + 1) * 14 - 1)
  from w
  join public.profiles pr on pr.user_id = w.user_id
  left join public.dong_kings k on k.dong = w.dong and k.period = public.board_period() and k.user_id = w.user_id
  left join public.spots sp on sp.id = k.spot_id and sp.user_id = w.user_id and sp.from_name is null;
$$;
revoke all on function public.dong_kings_of(text[]) from public, anon;
grant execute on function public.dong_kings_of(text[]) to authenticated;

-- 1등 골목대장이 내 스티커 하나를 랜드마크로 세우기 (바꾸기도 됨). 성공하면 null, 아니면 이유
create or replace function public.claim_king(dong_code text, spot text)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  sp record;
  p int := public.board_period();
begin
  if auth.uid() is null then return '로그인이 필요해요'; end if;
  if public._dong_winner(dong_code, p - 1) is distinct from auth.uid() then
    return '지난 2주 1등만 랜드마크를 세울 수 있어요';
  end if;
  select * into sp from public.spots s where s.id = spot and s.user_id = auth.uid();
  if not found then return '내 스티커를 찾지 못했어요. 잠시 뒤 다시 해 주세요'; end if;
  if sp.from_name is not null then return '친구에게 받은 스티커는 고를 수 없어요'; end if;
  insert into public.dong_kings (dong, period, user_id, spot_id, title, sticker_id, lat, lng)
  values (dong_code, p, auth.uid(), sp.id, sp.title, sp.sticker_id, sp.lat, sp.lng)
  on conflict (dong, period)
  do update set user_id = excluded.user_id, spot_id = excluded.spot_id, title = excluded.title,
                sticker_id = excluded.sticker_id, lat = excluded.lat, lng = excluded.lng, created_at = now();
  return null;
end;
$$;
revoke all on function public.claim_king(text, text) from public, anon;
grant execute on function public.claim_king(text, text) to authenticated;

-- 1등 골목대장이 세운 랜드마크 내리기
create or replace function public.unclaim_king(dong_code text)
returns void
language sql
security definer
set search_path = public
as $$
  delete from public.dong_kings where dong = dong_code and period = public.board_period() and user_id = auth.uid();
$$;
revoke all on function public.unclaim_king(text) from public, anon;
grant execute on function public.unclaim_king(text) to authenticated;
