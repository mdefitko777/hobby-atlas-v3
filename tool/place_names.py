"""포켓몬 도감 서식지 장소 이름 — PokeAPI 에 한국어 · 중국어 · 일본어가 없는 곳을 게임 안 글로 채운다.

출처: PKHeX (kwsch/PKHeX, GPLv3) PKHeX.Core/Resources/text/locations/* — 게임 데이터에서 뽑은 장소 이름표.
같은 번호 줄의 영어 ↔ 각 말 짝을 모아 영어 이름으로 찾는다.

사용: python tool/place_names.py <pkhex 글 폴더> <pokedex-names.json>   (파일을 고쳐 씀)
"""
import collections, glob, json, os, re, sys

SRC, NAMES = sys.argv[1], sys.argv[2]
LANGS = {'ko': 'ko', 'zh': 'zh-Hans', 'ja': 'ja'}
HAN = {'ko': '[가-힣]', 'zh': '[\u4e00-\u9fff]', 'ja': '[\u3040-\u30ff\u4e00-\u9fff]'}


def norm(s):
    return s.replace('’', "'").replace('Pokemon', 'Pokémon').lower().strip()


def table(lang):
    m = collections.defaultdict(collections.Counter)
    for en in glob.glob(os.path.join(SRC, '*_en.txt')):
        other = en.replace('_en.txt', f'_{LANGS[lang]}.txt')
        if not os.path.exists(other):
            continue
        E = open(en, encoding='utf-8-sig').read().split('\n')
        O = open(other, encoding='utf-8-sig').read().split('\n')
        for a, b in zip(E, O):
            a, b = a.strip(), b.strip()
            if a and b and re.search(HAN[lang], b):
                m[norm(a)][b] += 1
                # 「탄생의 섬 (FRLG)」 → 「탄생의 섬」 도 찾게
                if (k := re.sub(r'\s*\([^)]*\)$', '', a)) != a:
                    m[norm(k)][re.sub(r'\s*[(（][^)）]*[)）]$', '', b)] += 1
    return {k: v.most_common(1)[0][0] for k, v in m.items()}


# PokeAPI 이름이 게임 글과 다른 곳 → 게임 글 영어 이름
ALIAS = {
    'hoenn battle frontier': 'battle frontier', 'johto safari zone': 'safari zone',
    'kanto power plant': 'power plant', 'kanto underground path': 'underground path',
    'rocky mountain room': 'rock peak chamber', 'glacier room': 'iceberg chamber', 'iron room': 'iron chamber',
    'viapos chamber': 'viapois chamber', 'alola berry fields': 'berry fields',
    'max dens in the galar wild area': 'max lair', 'ultra space': 'ultra space wilds',
}
# 게임 글에도 없는 묶음 이름 (말마다)
EXTRA = {
    'roaming kanto': {'ko': '관동지방 곳곳', 'zh': '关都地区各地', 'ja': 'カントー地方 各地'},
    'roaming johto': {'ko': '성도지방 곳곳', 'zh': '城都地区各地', 'ja': 'ジョウト地方 各地'},
    'roaming hoenn': {'ko': '호연지방 곳곳', 'zh': '丰缘地区各地', 'ja': 'ホウエン地方 各地'},
    'roaming sinnoh': {'ko': '신오지방 곳곳', 'zh': '神奥地区各地', 'ja': 'シンオウ地方 各地'},
    'kalos (roaming)': {'ko': '칼로스지방 곳곳', 'zh': '卡洛斯地区各地', 'ja': 'カロス地方 各地'},
    'random caves across the isle of armor': {'ko': '갑옷의 외딴섬 동굴', 'zh': '铠岛的洞窟', 'ja': 'ヨロイじまの どうくつ'},
    'lost tower': {'ko': '로스트타워', 'zh': 'Lost Tower', 'ja': 'ロストタワー'},
    'mossdeep space center': {'ko': '이끼시티 우주센터', 'zh': '绿岭宇宙中心', 'ja': 'トクサネうちゅうセンター'},
    'unknown; all poliwag': {'ko': '알 수 없는 곳', 'zh': '不明', 'ja': 'ふめい'},
    'unknown; all rattata': {'ko': '알 수 없는 곳', 'zh': '不明', 'ja': 'ふめい'},
    'unknown; all bugs': {'ko': '알 수 없는 곳', 'zh': '不明', 'ja': 'ふめい'},
}
ROUTE = {'ko': '{n}번도로', 'zh': '{n}号道路', 'ja': '{n}ばんどうろ'}
SEA = {'ko': '{n}번수로', 'zh': '{n}号水路', 'ja': '{n}ばんすいどう'}

data = json.load(open(NAMES, encoding='utf-8'))
places = data['place']
left = collections.Counter()
for lang in LANGS:
    t = table(lang)
    for v in places.values():
        e = norm(v['en'])
        e = ALIAS.get(e, e)
        got = t.get(e) or t.get(e.replace("'", '’'))
        if not got and (r := re.match(r'^(?:(?:kanto|johto|hoenn|sinnoh|unova|kalos|alola|galar) )?(sea )?route (\d+)', e)):
            got = (SEA if r.group(1) else ROUTE)[lang].format(n=r.group(2))
        if not got and e in EXTRA:
            got = EXTRA[e][lang]
        if got:
            v[lang] = got
        elif v.get(lang) == v['en']:
            left[v['en']] += 1
json.dump(data, open(NAMES, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print('영어로 남은 곳 (콜로세움 · XD 처럼 한국어판이 없는 게임):', sorted(left))
