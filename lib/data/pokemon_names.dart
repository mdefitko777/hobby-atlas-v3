// 포켓몬 이름 · PokeAPI 그림 주소 — 표는 lib/data/pokeapi_data.dart (tool/pokeapi_data.py 가 만든다).
// 하트 모양이 먼저 쓰고, 포켓몬 도감이 같은 표를 다시 쓴다.
import 'pokeapi_data.dart';

export 'pokeapi_data.dart';

const _sprites = 'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites';

List<String> _split(String s) => s.split('|');
final _ko = _split(pokemonNamesKo), _zh = _split(pokemonNamesZh);
final _ja = _split(pokemonNamesJa), _en = _split(pokemonNamesEn);

/// 도감 번호 → 이름 (없으면 '') — [zh] 면 간체
String pokemonName(int dex, {bool zh = false}) => dex < 1 || dex > pokemonCount ? '' : (zh ? _zh : _ko)[dex - 1];

/// 이름(한 · 중 · 일 · 영) 일부 · 번호로 찾기 — 번호가 맞는 것 먼저, 그다음 이름 앞이 맞는 것, 도감 순
List<int> pokemonSearch(String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return [for (var i = 1; i <= pokemonCount; i++) i];
  final n = int.tryParse(q.replaceFirst('#', '').replaceFirst(RegExp('^no\\.?'), ''));
  final head = <int>[], rest = <int>[];
  for (var i = 1; i <= pokemonCount; i++) {
    final names = [_ko[i - 1], _zh[i - 1], _ja[i - 1], _en[i - 1].toLowerCase()];
    if (names.any((s) => s.startsWith(q))) {
      head.add(i);
    } else if (names.any((s) => s.contains(q))) {
      rest.add(i);
    }
  }
  return [if (n != null && n >= 1 && n <= pokemonCount) n, ...head.where((i) => i != n), ...rest.where((i) => i != n)];
}

/// 포켓몬 그림 종류 — PokeAPI sprites 의 폴더 하나씩. 그림자는 도트를 한 색으로 채운다
enum PokeArt { dot, shiny, home, art, anim, shadow }

/// 그 그림의 주소 (그림자 = 도트)
String pokemonArtUrl(int dex, PokeArt art) => switch (art) {
  PokeArt.dot || PokeArt.shadow => '$_sprites/pokemon/$dex.png',
  PokeArt.shiny => '$_sprites/pokemon/shiny/$dex.png',
  PokeArt.home => '$_sprites/pokemon/other/home/$dex.png',
  PokeArt.art => '$_sprites/pokemon/other/official-artwork/$dex.png',
  PokeArt.anim => '$_sprites/pokemon/other/showdown/$dex.gif',
};

/// 점 그림(도트) — 키울 때 흐리게 섞지 않는다
bool pokemonArtPixel(PokeArt art) => art != PokeArt.home && art != PokeArt.art;

String pokeItemUrl(String file) => '$_sprites/items/$file.png';
String pokeBadgeUrl(int n) => '$_sprites/badges/$n.png';
String pokeRibbonUrl(String file) => '$_sprites/ribbons/generation-ix/$file.png';
String pokeMarkUrl(String file) => '$_sprites/marks/generation-ix/$file.png';
