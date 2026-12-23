// 수집 레벨 한 벌 — 왼쪽 위 아바타 옆 Lv · 레벨 시트가 같은 막대 · 같은 ? 를 쓴다 (도감 화면에는 막대를 두지 않는다).
// 경험치: 구매 10 · 도감 새 칸 5 · 사진 인증 3 · 좋아요 0 (lib/logic/level_math.dart collectorXp)
import 'package:flutter/material.dart';

import 'api.dart';
import 'data/user_store.dart';
import 'l10n/l10n.dart';
import 'logic/level_math.dart';
import 'marks.dart';
import 'models.dart' show GuideWork, World;
import 'theme.dart';
import 'widgets.dart';

/// 레벨 색 — 10레벨마다 바뀐다: 회색 · 초록 · 파랑 · 보라 · 금색 · 빨강(50+)
Color levelColor(int level) => Gp.levelTiers[(level ~/ 10).clamp(0, Gp.levelTiers.length - 1)];

/// Lv 표 (레벨 색) — 위 줄 · 레벨 시트 · 서랍 머리 · 내 정보
class LevelChip extends StatelessWidget {
  const LevelChip({super.key, required this.level, this.small = false});
  final int level;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 6 : 9, vertical: small ? 1 : 3),
      // 레벨 색은 그대로, 위쪽을 조금 밝게 + 같은 색 그림자 (빛 받은 듯)
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Gp.rSmall),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(levelColor(level), Colors.white, 0.25)!, levelColor(level)],
        ),
        boxShadow: [
          BoxShadow(color: levelColor(level).withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 3)),
        ],
      ),
      child: Text(
        'Lv.$level',
        style: TextStyle(fontSize: small ? Gp.t11 : Gp.t12, fontWeight: FontWeight.w700, color: Colors.white),
      ),
    );
  }
}

/// 레벨 시트의 한 칸 (도감 작품 · 세대 · 라인). 누르면 그 도감으로 — 건담은 [work], 그 밖은 [world]
typedef LitSeries = ({String title, String image, int owned, int total, GuideWork? work, World? world});

/// 레벨 시트 칸을 눌렀을 때 그 도감 열기 (앱 셸이 정한다 — 이 파일은 화면을 모른다)
typedef OpenLitSeries = void Function(BuildContext context, LitSeries series);

/// 레벨 계산 재료
class LevelData {
  const LevelData({required this.owned, required this.lit, required this.series});
  final int owned;
  final int lit;
  final List<LitSeries> series;

  int get xp => collectorXp(owned: owned, lit: lit);
}

/// 내 채널의 도감에서 켜진 칸을 모은다 (건담 = 작품, 그 밖 = 세계관 묶음)
Future<LevelData> loadLevel(Loaders loaders) async {
  final me = UserStore.instance;
  final series = <LitSeries>[];
  var lit = 0;
  try {
    // 건담 도감은 건담 채널을 고른 기기에만 있다 (고르지 않은 채널의 도감 파일은 받지 않는다)
    if (me.myChannels.contains('gundam')) {
      for (final w in await loaders.guideWorks()) {
        lit += w.owned;
        if (w.owned > 0) {
          series.add((title: w.name, image: w.image, owned: w.owned, total: w.total, work: w, world: null));
        }
      }
    }
  } on Object {
    // 도감 데이터가 없으면 구매 수만으로
  }
  for (final ch in me.myChannels.where((c) => c != 'gundam')) {
    try {
      for (final w in await loaders.worlds(ch)) {
        if (w.owned > 0) {
          series.add((title: w.label, image: w.image, owned: w.owned, total: w.total, work: null, world: w));
        }
      }
    } on Object {
      // 그 채널만 건너뛴다
    }
  }
  series.sort((a, b) => b.owned.compareTo(a.owned));
  return LevelData(owned: me.ownedCount, lit: lit, series: series);
}

/// 레벨 막대 — Lv 표 · 경험치 막대 · 남은 양 · ? (레벨 시트. 도감 화면 위 막대는 2026-11-20 뺐다)
class LevelBar extends StatelessWidget {
  const LevelBar({super.key, required this.xp, this.padding = const EdgeInsets.fromLTRB(16, 6, 16, 12)});
  final int xp;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final lv = levelOf(xp);
    return Padding(
      padding: padding,
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: LevelChip(key: ValueKey(lv.level), level: lv.level),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: lv.need == 0 ? 0 : lv.into / lv.need),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => AccentBar(value: v, height: 6),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '${lv.into} / ${lv.need}',
            style: TextStyle(fontSize: Gp.t11, color: Gp.muted),
          ),
          const LevelHelpButton(),
        ],
      ),
    );
  }
}

/// ? — 칸 단계와 경험치만 짧게 (레벨 시트 · 도감 같은 내용). 모양은 다른 화면의 ? (HelpButton) 와 같다
class LevelHelpButton extends StatelessWidget {
  const LevelHelpButton({super.key});

  @override
  Widget build(BuildContext context) => HelpButton(tour: levelTour, auto: false);
}

const _tierSample = 'assets/gp/units/g3000u00100.webp';

/// 도감 칸 견본 (늘 컬러 + 켜진 표시) — ? 도움말 줄 · 레벨 시트 · 설정 도움말
Widget tierSample(CellTier t, {double size = 32}) => SizedBox.square(
  dimension: size,
  child: tierFrame(
    t,
    Stack(
      fit: StackFit.expand,
      children: [
        cellImage(t, _tierSample, null),
        tierMarks(t, size: size * 0.36),
      ],
    ),
    radius: Gp.rSmall,
  ),
);

/// 도감 칸 그림 한 개 (? 도움말 줄)
Widget tierHelpCell(CellTier t) => tierSample(t);

/// 도감 칸 표시 + 경험치 — 레벨 ? 안내
List<CoachStep> tierCoachSteps() => [
  CoachStep.widget(tierHelpCell(CellTier.none), tr('그림 그대로'), tr('아직 모으지 않은 칸도 그림은 컬러로 보여요.')),
  CoachStep.widget(tierHelpCell(CellTier.liked), tr('좋아요'), tr('하트는 레벨 점수에 들어가지 않아요.')),
  CoachStep.widget(tierHelpCell(CellTier.owned), tr('구매함'), tr('리본 하나마다 10점이 올라가요.')),
  CoachStep(Icons.grid_view_rounded, tr('새 칸'), tr('도감에 새 칸이 켜지면 5점이 올라가요.'), color: Gp.own, card: true),
  CoachStep.widget(tierHelpCell(CellTier.photo), tr('사진 인증'), tr('내 사진을 넣으면 3점이 더 올라가요.')),
];

/// 레벨 ? — 칸 표시와 점수
CoachTour get levelTour => CoachTour('level', tr('레벨 · 도감'), [...tierCoachSteps()]);

/// 왼쪽 위 아바타 옆 Lv — 누르면 레벨 시트
class LevelButton extends StatefulWidget {
  const LevelButton({super.key, required this.loaders, this.onOpen});
  final Loaders loaders;

  /// 레벨 시트의 작품 칸을 누르면 (없으면 칸은 보기만)
  final OpenLitSeries? onOpen;

  @override
  State<LevelButton> createState() => _LevelButtonState();
}

class _LevelButtonState extends State<LevelButton> {
  Future<LevelData>? _data;
  int _rev = -1;

  @override
  Widget build(BuildContext context) {
    final rev = Marks.of(context).version; // 구매함이 바뀌면 다시 센다
    if (rev != _rev || _data == null) {
      _rev = rev;
      _data = loadLevel(widget.loaders);
    }
    return FutureBuilder<LevelData>(
      future: _data,
      builder: (context, snap) {
        final xp = snap.data?.xp ?? collectorXp(owned: UserStore.instance.ownedCount);
        return InkWell(
          borderRadius: BorderRadius.circular(Gp.rSmall),
          onTap: () => showLevelSheet(context, widget.loaders, onOpen: widget.onOpen),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: LevelChip(level: levelOf(xp).level),
          ),
        );
      },
    );
  }
}

/// 레벨 시트 — 막대 + 켜진 도감 (작품 그림 · 모은 칸 / 전체). 칸을 누르면 시트를 닫고 그 도감으로 ([onOpen])
Future<void> showLevelSheet(BuildContext context, Loaders loaders, {OpenLitSeries? onOpen}) => showGpSheet<void>(
  context,
  heightFactor: gpSheetHeight,
  builder: (sheet) => FutureBuilder<LevelData>(
    future: loadLevel(loaders),
    builder: (context, snap) {
      final d = snap.data;
      if (d == null) return const LoadingView();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LevelBar(xp: d.xp, padding: const EdgeInsets.fromLTRB(16, 0, 8, 8)),
          const Divider(height: 1),
          Expanded(
            child: d.series.isEmpty
                ? Center(
                    child: Icon(Icons.grid_view_rounded, size: Gp.iXL, color: Gp.line),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.all(16),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.82,
                    ),
                    itemCount: d.series.length,
                    itemBuilder: (context, i) {
                      final s = d.series[i];
                      final card = Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: tierFrame(
                              CellTier.owned,
                              Padding(
                                padding: const EdgeInsets.all(6),
                                child: AppImage(s.image, fit: BoxFit.contain),
                              ),
                              radius: Gp.radius,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            s.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: Gp.t12),
                          ),
                          Text(
                            '${s.owned} / ${s.total}',
                            style: TextStyle(fontSize: Gp.t12, fontWeight: FontWeight.w700, color: Gp.own),
                          ),
                        ],
                      );
                      if (onOpen == null) return card;
                      return InkWell(
                        key: ValueKey('level-series-$i'),
                        borderRadius: BorderRadius.circular(Gp.radius),
                        onTap: () {
                          Navigator.pop(sheet);
                          onOpen(context, s); // 시트 아래 화면(앱 셸)에서 연다
                        },
                        child: card,
                      );
                    },
                  ),
          ),
        ],
      );
    },
  ),
);
