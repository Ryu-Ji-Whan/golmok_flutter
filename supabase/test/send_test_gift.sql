-- 테스트용: 닉네임 '대장님' 계정에 추천 스티커 하나 보내기
-- Supabase → SQL Editor에 붙여 넣고 Run. (앱에 데모 데이터를 넣지 않으려고 서버에서 한 번만 직접 넣는다)
-- 보낸 사람은 대장님 본인으로 들어간다 → 앱에는 "대장님님이 장소를 추천했어요"로 보임
do $$
declare
  me uuid;
begin
  select user_id into me from public.profiles where nickname = '대장님';
  if me is null then
    raise exception '닉네임이 대장님인 계정을 찾지 못했어요';
  end if;
  insert into public.gifts (from_user, to_user, lat, lng, sticker_id, title, memo)
  values (me, me, 37.28175, 127.01390, 'b00', '행궁동 골목 끝 작은 카페',
          '창가 자리에서 화성행궁이 보여요. 오후 4시쯤 햇살이 제일 예뻐요! (테스트 추천)');
end $$;

-- 확인: 방금 넣은 줄
select g.id, p.nickname as 받는사람, g.title, g.created_at
from public.gifts g join public.profiles p on p.user_id = g.to_user
where p.nickname = '대장님' order by g.created_at desc limit 3;
