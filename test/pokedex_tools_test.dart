// 포켓몬 도감 도구 (2026-12-28): GO 능력치 · 경험치 · 개체값 · 포획률 · 게임 로고 · 발매 순서 · 메자스타 한국 출시 알림

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hobby_atlas/data/blob_store.dart';
import 'package:hobby_atlas/data/pokedex.dart';
import 'package:hobby_atlas/data/tag_atlas.dart';
import 'package:hobby_atlas/notifications/tag_arrivals.dart';

void main() {
  test('포켓몬 GO 능력치: 이상해씨 118 · 111 · 128, 최대 CP 1260', () {
    expect(dexGoStats([45, 49, 49, 65, 65, 45]), (118, 111, 128, 1260));
  });

  test('경험치 · 개체값 · 포획률', () {
    expect(dexExpAt('medium-slow', 100), 1059860);
    expect(dexExpAt('fast', 100), 800000);
    expect(dexExpAt('erratic', 100), 1000000); // 모르는 이름은 보통 빠르기
    // Lv 50 HP 종족값 45, 개체값 31 → 120
    expect(dexStat(0, 45, level: 50), 120);
    expect(dexIvRange(0, 45, 120, level: 50), (30, 31)); // Lv 50 에서는 개체값 둘이 같은 HP
    expect(dexIvRange(0, 45, 300, level: 50), isNull);
    final plain = dexCatchChanceWith(45);
    expect(plain, closeTo(dexCatchChance(45), 1e-9));
    expect(dexCatchChanceWith(45, ball: 2, hp: 0.1, status: 2.5), greaterThan(plain));
    expect(dexCatchChanceWith(3, ball: 255), 1);
  });

  test('게임 로고: 추가 콘텐츠는 본편 로고 · 로고 없는 게임은 null · 발매 순서', () {
    expect(dexVersionLogo(33), 'assets/games/sword.png');
    expect(dexVersionLogo(35), 'assets/games/sword.png'); // 갑옷의 외딴섬
    expect(dexVersionLogo(19), isNull); // 콜로세움
    for (final f in {...dexVersionLogos.values}) {
      expect(File('assets/games/$f.png').existsSync(), isTrue, reason: f);
    }
    // 일본판 그린(45)은 번호가 커도 가장 옛 게임
    final list = [45, 40, 1]..sort(dexNewerFirst);
    expect(list, [40, 1, 45]);
  });

  test('메자스타 한국 출시: 처음 ♡ 는 기준만, 그다음 새 태그만 알린다', () async {
    BlobStore.debugDirectory = Directory.systemTemp.createTempSync('ha_tag_arrivals');
    TagCard c(String tag, int dex) => TagCard(
      id: 'mz:$tag@KR',
      tagId: 'mz:$tag',
      game: TagGame.mezastar,
      region: 'KR',
      number: tag,
      name: tag,
      setIds: const [],
      dex: dex,
    );
    TagBook book(List<TagCard> cards) =>
        TagBook(game: TagGame.mezastar, region: mezastarRegions.first, sets: const [], cards: cards);

    expect(await takeTagArrivals({1}, book([c('a', 1), c('x', 2)])), isEmpty);
    final fresh = await takeTagArrivals({1}, book([c('a', 1), c('b', 1), c('y', 2)]));
    expect([for (final t in fresh) t.tagId], ['mz:b']);
    expect(await takeTagArrivals({1}, book([c('a', 1), c('b', 1)])), isEmpty);
    expect(tagArrivalAlert(fresh.first).payload, 'dex:1');
  });
}
