// 베이 배틀 기록 — 한 판 = 내 조합 하나 · 이겼나 · 어떻게 끝났나. 점수는 베이블레이드 X 공식 규칙:
// 스핀 1 · 오버 2 · 버스트 2 · 익스트림 3 (진 판은 상대가 그 점수를 얻는다).
// 저장은 UserStore.bbxBattles (local_state bbx_battles, 계정 기기끼리 맞춤 — device_state records). 2026-12-23 주인 요청: 메자스타처럼 기록 · 통계.

/// 끝난 방법 — 점수가 붙는다
enum BbxFinish {
  spin('spin', 1),
  over('over', 2),
  burst('burst', 2),
  xtreme('xtreme', 3);

  const BbxFinish(this.json, this.points);
  final String json;
  final int points;

  static BbxFinish? fromJson(Object? v) => values.where((f) => f.json == v).firstOrNull;
}

/// 한 판
class BbxBattle {
  const BbxBattle({
    required this.id,
    required this.at,
    required this.comboId,
    required this.win,
    required this.finish,
    this.foe = '',
    this.updatedAt = '',
  });

  final String id;
  final DateTime at;

  /// 저장한 조합 id (UserStore.bbxCombos)
  final String comboId;
  final bool win;
  final BbxFinish finish;

  /// 상대 (적어 두고 싶을 때만, 조합 이름 · 사람)
  final String foe;
  final String updatedAt;

  /// 내가 얻은 점수 (진 판은 0)
  int get myPoints => win ? finish.points : 0;

  Map<String, Object?> toJson() => {
    'id': id,
    'at': at.toUtc().toIso8601String(),
    'combo_id': comboId,
    'win': win,
    'finish': finish.json,
    if (foe.isNotEmpty) 'foe': foe,
    if (updatedAt.isNotEmpty) 'updated_at': updatedAt,
  };

  static BbxBattle? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], combo = json['combo_id'], at = DateTime.tryParse('${json['at']}');
    final finish = BbxFinish.fromJson(json['finish']);
    if (id is! String || combo is! String || at == null || finish == null) return null;
    return BbxBattle(
      id: id,
      at: at,
      comboId: combo,
      win: json['win'] == true,
      finish: finish,
      foe: json['foe'] is String ? json['foe'] as String : '',
      updatedAt: json['updated_at'] is String ? json['updated_at'] as String : '',
    );
  }
}

/// 조합 하나의 합계
class BbxComboTally {
  BbxComboTally(this.comboId);
  final String comboId;
  int games = 0, wins = 0, points = 0;

  /// 끝난 방법마다 이긴 판 수
  final Map<BbxFinish, int> winsBy = {};

  double get winRate => games == 0 ? 0 : wins / games;

  /// 한 판에 얻은 평균 점수
  double get avgPoints => games == 0 ? 0 : points / games;
}

/// 조합마다 합계 — 판이 많은 조합부터 (같으면 승률 높은 것)
List<BbxComboTally> bbxTally(Iterable<BbxBattle> battles) {
  final by = <String, BbxComboTally>{};
  for (final b in battles) {
    final t = by[b.comboId] ??= BbxComboTally(b.comboId);
    t.games++;
    if (b.win) {
      t.wins++;
      t.points += b.finish.points;
      t.winsBy[b.finish] = (t.winsBy[b.finish] ?? 0) + 1;
    }
  }
  return by.values.toList()..sort((a, b) {
    final g = b.games.compareTo(a.games);
    return g != 0 ? g : b.winRate.compareTo(a.winRate);
  });
}
