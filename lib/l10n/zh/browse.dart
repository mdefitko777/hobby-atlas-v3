// 중국어 화면 글 — 묶음 "browse" (lib/l10n/zh_text.dart 가 합친다). 한국어 원본 → 간체 중국어, docs/terms.md 를 따른다.
const Map<String, String> zhBrowse = {
  // 종류 묶음 이름 (lib/logic/category_browse.dart _typeSectionDefs title — docs/terms.md 「종류 · 세대 묶음 이름」).
  // 완성품 · 굿즈 · 이펙트 · 기타 · 세트 · 게임 · 본체 · 주변기기 · amiibo · 프라모델 은 common
  '기타 등급': '其他等级',
  'SD건담': 'SD高达',
  '가샤폰 · 식완': '扭蛋 · 食玩',
  '피규어 · 봉제인형': '手办 · 毛绒玩偶',
  '가샤폰 · 경품 · 이치방쿠지': '扭蛋 · 景品 · 一番赏',
  '도서 · 음반 · 영상': '图书 · 音像',
  '게임 · 티켓': '游戏 · 门票',
  '티켓': '门票',
  '미니피겨 · 부품': '小人仔 · 零件',
  '스타터 · 부스터': '入门套装 · 补充包',
  '세트 · 런처 · 스타디움': '套装 · 发射器 · 对战盘',

  // 세대 묶음 이름 (worldSectionOf — 작품 · 시리즈 · 라인 · 캐릭터 · 블레이더 는 common)
  '본편 세대': '正篇世代',
  '여러 세대': '跨世代',
  '테마': '主题',

  // 탄 칸 (lib/screens/b_category_products.dart waveLabel — 레고 미니피규어 시리즈. 「{n}탄」 · 「탄」 은 mezastar)
  '시리즈 {n}': '系列 {n}',
  '하쓰네 미쿠 color Ver.': '初音未来 color Ver.',
  '건담 메카': '高达机械',
  '이펙트 종류': '特效类别',
  'Fate 시리즈': 'Fate 系列',
  'FGO 1부 · 1.5부': 'FGO 第 1 部 · 第 1.5 部',
  'FGO 2부 · 주장': 'FGO 第 2 部 · 奏章',
  'FGO 이벤트 · 굿즈': 'FGO 活动 · 周边',
  'TYPE-MOON · 기타': 'TYPE-MOON · 其他',

  // 건담 도감 (lib/data/gundam_atlas.dart roleLabels · unitTypeLabels · episodesLabel)
  '전함': '战舰',
  '전투기': '战斗机',
  '차량': '车辆',
  '{n}화': '第 {n} 集',
  '{from}–{to}화': '第 {from}–{to} 集',

  // 메자스타 · 프렌다 (lib/data/tag_atlas.dart)
  '메자스타 · 태그스타 태그': 'Mezastar · Tagstar 卡匣',
  '프렌다 픽': 'Frienda Pick',
  '프로모 태그': '特典卡匣',
  '서포트 포켓몬 티켓': '支援宝可梦券',
  '서포트 포켓몬 티켓 · 이전': '支援宝可梦券 · 往期',
  '태그 데이터를 받지 못했어요': '没能下载卡匣数据',
};
