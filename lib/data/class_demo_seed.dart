// 기말 시연판만: 처음 열었을 때 메자스타 기록이 비어 있으면 예시 26판을 넣어 통계 화면(R-S)이 비지 않게.
// 베이블레이드 X 조합 · 덱 · 배틀 기록이 비어 있으면 예시를 넣어 조합 · 통계 화면이 비지 않게.
// 구매함이 비어 있으면 실제 상품 여섯 개를 내 기록(구매가 · 구매일 · 보관 장소 · 메모)과 함께 넣어 월별 지출이 비지 않게.
// 시연판은 --dart-define=CLASS_DEMO=true 로 묶는다 (docs/final/실기기.md). 보통 앱에서는 아무것도 하지 않는다.
// 태그는 Gunpula atlas/mezastar-intl.json 의 한국판 실제 태그 id · 등급, 판 · 가게 · 볼 · 잡은 것은 만든 예시다
// (tool/class_demo_plays.py 가 만들었다 — 실제로 한 판이 아니다).
import 'dart:convert';

import '../bbx/battle.dart';
import '../bbx/combo.dart';
import '../bbx/parts.dart';
import '../logic/mezastar_play.dart';
import '../models.dart' show CollectStatus;
import 'user_store.dart';

const classDemo = bool.fromEnvironment('CLASS_DEMO');

void seedClassDemo(UserStore store) {
  if (!classDemo) return;
  if (store.mzPlays.isEmpty) {
    for (final raw in jsonDecode(_plays) as List) {
      if (MzPlay.fromJson(raw) case final p?) store.saveMzPlay(p);
    }
  }
  if (store.idsWith(const {CollectStatus.owned}).isEmpty) {
    for (final (id, price, day, storage, note) in _owned) {
      store.setStatus(id, CollectStatus.owned);
      store.setRecord(id, price: price, day: day, storage: storage, note: note);
    }
  }
  // 베이블레이드 X: 조합 4개 · 덱 1개 · 12월 배틀 16판 — 조합 · 덱 · 배틀 기록 · 통계 화면이 비지 않게 (2026-12-23)
  // 예시 배틀이 가리키는 조합이니, 다른 조합이 이미 있어도 예시 조합이 없으면 넣는다
  if (!store.bbxCombos.any((c) => c.id == 'demo-c1')) {
    for (final (id, name, blade, ratchet, bit) in _bbxCombos.reversed) {
      store.saveBbxCombo(
        Combo(
          id: id,
          arch: Arch.standard,
          parts: {Slot.blade: blade, Slot.ratchet: ratchet, Slot.bit: bit},
          nickname: name,
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      );
    }
    store.saveBbxDeck(const Deck(id: 'demo-deck', name: '대회용', comboIds: ['demo-c1', 'demo-c2', 'demo-c3']));
  }
  if (store.bbxBattles.isEmpty) {
    for (final (i, (day, combo, win, finish, foe)) in _bbxBattles.indexed) {
      store.saveBbxBattle(
        BbxBattle(
          id: 'demo-b${i + 1}',
          at: DateTime(2026, 12, day, 15, i * 3 % 60),
          comboId: combo,
          win: win,
          finish: finish,
          foe: foe,
        ),
      );
    }
  }
}

/// 베이 조합 예시 — 처음 나온 네 상자(BX-01 ~ 04)의 실제 부품 id 를 바꿔 끼운 것 (Gunpula bbx-database.json)
const _bbxCombos = [
  ('demo-c1', '드랜 소드 기본', 'BL-PRD-910381-00', 'RC-PRD-910381-00', 'BT-PRD-910381-00'),
  ('demo-c2', '헬즈 볼', 'BL-PRD-910398-00', 'RC-PRD-910473-00', 'BT-PRD-910473-00'),
  ('demo-c3', '나이트 니들', 'BL-PRD-910404-00', 'RC-PRD-910404-00', 'BT-PRD-910404-00'),
  ('demo-c4', '위저드 테이퍼', 'BL-PRD-910473-00', 'RC-PRD-910398-00', 'BT-PRD-910398-00'),
];

/// 12월 배틀 예시 — (날, 조합, 이겼나, 끝난 방법, 상대). 만든 값이다
const _bbxBattles = [
  (6, 'demo-c1', true, BbxFinish.xtreme, '친구 A'),
  (6, 'demo-c1', false, BbxFinish.burst, '친구 A'),
  (6, 'demo-c2', true, BbxFinish.spin, '친구 A'),
  (6, 'demo-c3', true, BbxFinish.over, '친구 A'),
  (13, 'demo-c1', true, BbxFinish.over, ''),
  (13, 'demo-c2', false, BbxFinish.xtreme, ''),
  (13, 'demo-c2', true, BbxFinish.spin, ''),
  (13, 'demo-c3', false, BbxFinish.over, ''),
  (13, 'demo-c4', false, BbxFinish.burst, ''),
  (20, 'demo-c1', true, BbxFinish.xtreme, '가게 대회'),
  (20, 'demo-c1', true, BbxFinish.burst, '가게 대회'),
  (20, 'demo-c2', true, BbxFinish.spin, '가게 대회'),
  (20, 'demo-c3', true, BbxFinish.over, '가게 대회'),
  (20, 'demo-c3', false, BbxFinish.spin, '가게 대회'),
  (21, 'demo-c4', true, BbxFinish.over, ''),
  (21, 'demo-c1', false, BbxFinish.xtreme, ''),
];

/// Gunpula 상품 id · 구매가(원) · 산 날 · 보관 장소 · 메모 — 예시 값
const _owned = [
  ('rg-rg-1-144-4573102674661000', 72000, '2026-09-14', '책장 2칸', ''),
  ('mg-mg-1-100-4573102638205000', 65000, '2026-10-03', '책장 2칸', '조립 끝'),
  ('rg-rg-1-144-msn-04ff-4573102653864000', 98000, '2026-10-26', '진열장', '사이드7 한정'),
  ('hg-hg-1-144-4573102642387000', 24000, '2026-11-15', '상자째 보관', ''),
  ('hg-hg-1-144-4573102653963000', 23000, '2026-12-05', '책장 1칸', '생일 선물'),
  ('hg-hg-1-144-gq-4573102691903000', 27000, '2026-12-20', '책상 위', '이번 주에 조립'),
];

const _plays = r'''[
 {
  "id": "demo-01",
  "at": "2026-11-08T15:52:00",
  "store": "이마트 명일점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-024@KR",
   "mz-intl:1-2-026@KR",
   "mz-intl:1-3-027@KR"
  ],
  "foe_grades": [
   5,
   4,
   3
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-3-024@KR",
    "target_grade": 5,
    "ball": "great",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-3-024@KR",
      "grade": 5,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-02",
  "at": "2026-11-09T19:23:00",
  "store": "이마트 명일점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-2-043@KR",
   "mz-intl:1-3-053@KR",
   "mz-intl:1-1-053@KR"
  ],
  "foe_grades": [
   4,
   4,
   2
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-2-043@KR",
    "target_grade": 4,
    "ball": "great",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-2-043@KR",
      "grade": 4,
      "bought": true
     },
     {
      "tag": "mz-intl:1-3-053@KR",
      "grade": 4
     },
     {
      "tag": "mz-intl:1-1-053@KR",
      "grade": 2
     }
    ]
   }
  ]
 },
 {
  "id": "demo-03",
  "at": "2026-11-10T20:34:00",
  "store": "이마트 천호점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-004@KR"
  ],
  "foe_grades": [
   6
  ],
  "captures": [
   {
    "price": 0,
    "target": "mz-intl:1-3-004@KR",
    "target_grade": 6,
    "ball": "monster",
    "caught": false,
    "catches": []
   }
  ]
 },
 {
  "id": "demo-04",
  "at": "2026-11-11T17:28:00",
  "store": "GS더프레시 고덕그라시움",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-1-028@KR",
   "mz-intl:1-1-047@KR",
   "mz-intl:1-2-066@KR"
  ],
  "foe_grades": [
   2,
   4,
   3
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-1-028@KR",
    "target_grade": 2,
    "ball": "monster",
    "caught": false,
    "catches": [
     {
      "tag": "mz-intl:1-2-066@KR",
      "grade": 3,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-05",
  "at": "2026-11-12T18:44:00",
  "store": "GS더프레시 고덕그라시움",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-2-040@KR",
   "mz-intl:1-3-038@KR",
   "mz-intl:1-2-062@KR"
  ],
  "foe_grades": [
   4,
   2,
   4
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-2-040@KR",
    "target_grade": 4,
    "ball": "ultra",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-2-040@KR",
      "grade": 4,
      "bought": true
     },
     {
      "tag": "mz-intl:1-3-038@KR",
      "grade": 2
     },
     {
      "tag": "mz-intl:1-2-062@KR",
      "grade": 4
     }
    ]
   }
  ]
 },
 {
  "id": "demo-06",
  "at": "2026-11-14T15:46:00",
  "store": "이마트 천호점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-1-034@KR",
   "mz-intl:1-1-030@KR"
  ],
  "foe_grades": [
   4,
   2
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-1-034@KR",
    "target_grade": 4,
    "ball": "monster",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-1-034@KR",
      "grade": 4,
      "bought": true
     },
     {
      "tag": "mz-intl:1-1-030@KR",
      "grade": 2
     }
    ]
   }
  ]
 },
 {
  "id": "demo-07",
  "at": "2026-11-18T18:22:00",
  "store": "GS더프레시 고덕그라시움",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-055@KR",
   "mz-intl:1-3-056@KR"
  ],
  "foe_grades": [
   3,
   4
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-3-055@KR",
    "target_grade": 3,
    "ball": "monster",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-3-055@KR",
      "grade": 3,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-08",
  "at": "2026-11-20T17:49:00",
  "store": "이마트 천호점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-062@KR",
   "mz-intl:1-1-054@KR",
   "mz-intl:1-2-055@KR"
  ],
  "foe_grades": [
   4,
   4,
   3
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-3-062@KR",
    "target_grade": 4,
    "ball": "monster",
    "caught": false,
    "catches": [
     {
      "tag": "mz-intl:1-2-055@KR",
      "grade": 3,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-09",
  "at": "2026-11-21T17:32:00",
  "store": "이마트 천호점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-2-039@KR",
   "mz-intl:1-2-070@KR",
   "mz-intl:1-3-063@KR"
  ],
  "foe_grades": [
   3,
   3,
   2
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-2-039@KR",
    "target_grade": 3,
    "ball": "great",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-2-039@KR",
      "grade": 3,
      "bought": true
     },
     {
      "tag": "mz-intl:1-2-070@KR",
      "grade": 3
     },
     {
      "tag": "mz-intl:1-3-063@KR",
      "grade": 2
     }
    ]
   }
  ]
 },
 {
  "id": "demo-10",
  "at": "2026-11-22T18:11:00",
  "store": "이마트 명일점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-004@KR",
   "mz-intl:1-3-043@KR",
   "mz-intl:1-3-038@KR"
  ],
  "foe_grades": [
   6,
   2,
   2
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-3-004@KR",
    "target_grade": 6,
    "ball": "master",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-3-004@KR",
      "grade": 6,
      "bought": true
     },
     {
      "tag": "mz-intl:1-3-043@KR",
      "grade": 2
     },
     {
      "tag": "mz-intl:1-3-038@KR",
      "grade": 2
     }
    ]
   }
  ]
 },
 {
  "id": "demo-11",
  "at": "2026-11-23T15:35:00",
  "store": "GS더프레시 고덕그라시움",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-022@KR",
   "mz-intl:1-3-062@KR"
  ],
  "foe_grades": [
   5,
   4
  ],
  "captures": [
   {
    "price": 0,
    "target": "mz-intl:1-3-022@KR",
    "target_grade": 5,
    "ball": "monster",
    "caught": false,
    "catches": []
   }
  ]
 },
 {
  "id": "demo-12",
  "at": "2026-11-24T17:08:00",
  "store": "이마트 명일점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-004@KR",
   "mz-intl:1-2-046@KR"
  ],
  "foe_grades": [
   6,
   4
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-3-004@KR",
    "target_grade": 6,
    "ball": "monster",
    "caught": false,
    "catches": [
     {
      "tag": "mz-intl:1-2-046@KR",
      "grade": 4,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-13",
  "at": "2026-11-28T15:15:00",
  "store": "GS더프레시 고덕그라시움",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-1-055@KR",
   "mz-intl:1-1-065@KR",
   "mz-intl:1-2-033@KR"
  ],
  "foe_grades": [
   3,
   2,
   3
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-1-055@KR",
    "target_grade": 3,
    "ball": "great",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-1-055@KR",
      "grade": 3,
      "bought": true
     },
     {
      "tag": "mz-intl:1-1-065@KR",
      "grade": 2
     },
     {
      "tag": "mz-intl:1-2-033@KR",
      "grade": 3
     }
    ]
   }
  ]
 },
 {
  "id": "demo-14",
  "at": "2026-12-05T19:02:00",
  "store": "GS더프레시 고덕그라시움",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-022@KR"
  ],
  "foe_grades": [
   5
  ],
  "captures": [
   {
    "price": 0,
    "target": "mz-intl:1-3-022@KR",
    "target_grade": 5,
    "ball": "great",
    "caught": false,
    "catches": []
   }
  ]
 },
 {
  "id": "demo-15",
  "at": "2026-12-06T19:34:00",
  "store": "이마트 천호점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-1-046@KR",
   "mz-intl:1-3-028@KR",
   "mz-intl:1-3-043@KR"
  ],
  "foe_grades": [
   4,
   3,
   2
  ],
  "captures": [
   {
    "price": 3000,
    "target": "mz-intl:1-1-046@KR",
    "target_grade": 4,
    "ball": "monster",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-1-046@KR",
      "grade": 4,
      "bought": true
     },
     {
      "tag": "mz-intl:1-3-028@KR",
      "grade": 3,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-16",
  "at": "2026-12-07T19:05:00",
  "store": "GS더프레시 고덕그라시움",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-023@KR",
   "mz-intl:1-3-060@KR",
   "mz-intl:1-3-056@KR"
  ],
  "foe_grades": [
   5,
   3,
   4
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-3-023@KR",
    "target_grade": 5,
    "ball": "monster",
    "caught": false,
    "catches": [
     {
      "tag": "mz-intl:1-3-060@KR",
      "grade": 3
     },
     {
      "tag": "mz-intl:1-3-056@KR",
      "grade": 4,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-17",
  "at": "2026-12-08T19:37:00",
  "store": "이마트 명일점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-2-037@KR",
   "mz-intl:1-1-064@KR"
  ],
  "foe_grades": [
   4,
   4
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-2-037@KR",
    "target_grade": 4,
    "ball": "monster",
    "caught": false,
    "catches": [
     {
      "tag": "mz-intl:1-1-064@KR",
      "grade": 4,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-18",
  "at": "2026-12-10T19:46:00",
  "store": "이마트 천호점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-1-014@KR",
   "mz-intl:1-1-040@KR",
   "mz-intl:1-3-044@KR"
  ],
  "foe_grades": [
   5,
   4,
   3
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-1-014@KR",
    "target_grade": 5,
    "ball": "great",
    "caught": false,
    "catches": [
     {
      "tag": "mz-intl:1-1-040@KR",
      "grade": 4,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-19",
  "at": "2026-12-11T15:28:00",
  "store": "이마트 천호점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-1-059@KR",
   "mz-intl:1-2-037@KR",
   "mz-intl:1-2-036@KR"
  ],
  "foe_grades": [
   4,
   4,
   3
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-1-059@KR",
    "target_grade": 4,
    "ball": "monster",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-1-059@KR",
      "grade": 4,
      "bought": true
     },
     {
      "tag": "mz-intl:1-2-037@KR",
      "grade": 4
     },
     {
      "tag": "mz-intl:1-2-036@KR",
      "grade": 3
     }
    ],
    "trade": {
     "gave": "mz-intl:1-1-059@KR",
     "gave_grade": 4,
     "got": "mz-intl:1-1-048@KR",
     "got_grade": 4
    }
   }
  ]
 },
 {
  "id": "demo-20",
  "at": "2026-12-13T20:15:00",
  "store": "이마트 천호점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-028@KR",
   "mz-intl:1-2-053@KR"
  ],
  "foe_grades": [
   3,
   3
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-3-028@KR",
    "target_grade": 3,
    "ball": "monster",
    "caught": false,
    "catches": [
     {
      "tag": "mz-intl:1-2-053@KR",
      "grade": 3,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-21",
  "at": "2026-12-14T15:40:00",
  "store": "이마트 천호점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-1-050@KR"
  ],
  "foe_grades": [
   4
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-1-050@KR",
    "target_grade": 4,
    "ball": "master",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-1-050@KR",
      "grade": 4,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-22",
  "at": "2026-12-16T20:14:00",
  "store": "이마트 명일점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-1-039@KR"
  ],
  "foe_grades": [
   3
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-1-039@KR",
    "target_grade": 3,
    "ball": "great",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-1-039@KR",
      "grade": 3,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-23",
  "at": "2026-12-17T16:45:00",
  "store": "이마트 명일점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-020@KR",
   "mz-intl:1-1-027@KR",
   "mz-intl:1-3-067@KR"
  ],
  "foe_grades": [
   5,
   3,
   4
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-3-020@KR",
    "target_grade": 5,
    "ball": "ultra",
    "caught": false,
    "catches": [
     {
      "tag": "mz-intl:1-3-067@KR",
      "grade": 4,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-24",
  "at": "2026-12-19T17:06:00",
  "store": "이마트 명일점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-1-038@KR",
   "mz-intl:1-3-038@KR",
   "mz-intl:1-2-055@KR"
  ],
  "foe_grades": [
   2,
   2,
   3
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-1-038@KR",
    "target_grade": 2,
    "ball": "master",
    "caught": true,
    "catches": [
     {
      "tag": "mz-intl:1-1-038@KR",
      "grade": 2
     },
     {
      "tag": "mz-intl:1-3-038@KR",
      "grade": 2
     },
     {
      "tag": "mz-intl:1-2-055@KR",
      "grade": 3,
      "bought": true
     }
    ]
   }
  ]
 },
 {
  "id": "demo-25",
  "at": "2026-12-20T19:46:00",
  "store": "이마트 천호점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-2-037@KR",
   "mz-intl:1-1-033@KR"
  ],
  "foe_grades": [
   4,
   3
  ],
  "captures": [
   {
    "price": 0,
    "target": "mz-intl:1-2-037@KR",
    "target_grade": 4,
    "ball": "great",
    "caught": false,
    "catches": []
   }
  ]
 },
 {
  "id": "demo-26",
  "at": "2026-12-22T20:36:00",
  "store": "이마트 천호점",
  "start_price": 1500,
  "foes": [
   "mz-intl:1-3-022@KR",
   "mz-intl:1-3-070@KR",
   "mz-intl:1-1-057@KR"
  ],
  "foe_grades": [
   5,
   4,
   2
  ],
  "captures": [
   {
    "price": 1500,
    "target": "mz-intl:1-3-022@KR",
    "target_grade": 5,
    "ball": "great",
    "caught": false,
    "catches": [
     {
      "tag": "mz-intl:1-3-070@KR",
      "grade": 4,
      "bought": true
     },
     {
      "tag": "mz-intl:1-1-057@KR",
      "grade": 2
     }
    ]
   }
  ]
 }
]
''';
