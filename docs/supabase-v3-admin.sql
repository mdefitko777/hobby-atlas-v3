-- 관리자 계정 표시 — 설정 › 개발자 메뉴 (lib/dev_mode.dart, AuthService.isAdmin)
-- Supabase 대시보드 › SQL Editor 에서 한 번. <관리자 메일> 자리에 메일을 넣어 돌린다 (이 파일에는 메일을 적지 않는다).
-- app_metadata 는 서버에서만 바뀌어 사용자가 스스로 관리자가 될 수 없다. 돌린 뒤 앱에서 로그아웃 → 다시 로그인하면 반영된다.
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"role": "admin"}'::jsonb
where email = '<관리자 메일>';

-- 되돌리기
-- update auth.users set raw_app_meta_data = raw_app_meta_data - 'role' where email = '<관리자 메일>';
