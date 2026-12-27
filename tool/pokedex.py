# 포켓몬 도감 바탕 표 (1 ~ 1025 전부) — 앱 도감과 3D 지도가 같이 쓴다.
# 출처: PokeAPI/pokeapi data/v2/csv (공식 게임 데이터 정리본).
# 넣는 것: 이름 · 분류(한 · 중 · 일 · 영), 타입, 키 · 몸무게, 세대, 전설 · 환상 · 아기 · 준전설(600족) · 울트라비스트 · 패러독스,
#   모양 · 색 · 서식지(1~3세대만 공식), 생활(땅 g · 물 w · 물가 a · 하늘 f · 떠다님 l), 종족값 6, 특성(숨은 특성 따로),
#   알 그룹, 진화 전 · 진화 묶음 번호, 포획률.
# '생활'은 공식 값이 없어 만든다: 손으로 정한 표 → 모양(날개 · 물고기 …) · 타입 · 서식지 · 부유 특성 순으로 본다.
# 쓰기: python tool/pokedex.py <csv 폴더 또는 생략> [--out build/pokedex.json] [--map ../mapwork/web/regions/dex.json]
import csv, io, json, os, sys, urllib.request
from collections import defaultdict

CSV = 'https://raw.githubusercontent.com/PokeAPI/pokeapi/master/data/v2/csv/{}.csv'
args = sys.argv[1:]
opt = lambda k, d=None: args[args.index(k) + 1] if k in args else d
cache = args[0] if args and not args[0].startswith('--') else None
OUT = opt('--out', os.path.join(os.path.dirname(__file__), '..', 'build', 'pokedex.json'))
MAP = opt('--map')
LANG = {'ko': ['3'], 'zh': ['12', '4'], 'ja': ['11', '1'], 'en': ['9']}


def table(name):
    if cache and os.path.exists(os.path.join(cache, name + '.csv')):
        txt = open(os.path.join(cache, name + '.csv'), encoding='utf-8').read()
    else:
        txt = urllib.request.urlopen(urllib.request.Request(CSV.format(name), headers={'User-Agent': 'hobby-atlas-tool'}), timeout=60).read().decode('utf-8')
    return list(csv.DictReader(io.StringIO(txt)))


species = {int(r['id']): r for r in table('pokemon_species') if int(r['id']) <= 1025}
mons = {int(r['species_id']): r for r in table('pokemon') if r['is_default'] == '1' and int(r['species_id']) in species}
tname = {r['id']: r['identifier'] for r in table('types')}
shape = {r['id']: r['identifier'] for r in table('pokemon_shapes')}
habitat = {r['id']: r['identifier'] for r in table('pokemon_habitats')}
color = {r['id']: r['identifier'] for r in table('pokemon_colors')}
names = defaultdict(dict)
for r in table('pokemon_species_names'):
    names[int(r['pokemon_species_id'])][r['local_language_id']] = (r['name'], r['genus'])
types, stats, abil, eggs = defaultdict(list), defaultdict(dict), defaultdict(list), defaultdict(list)
pid = {int(m['id']): s for s, m in mons.items()}
for r in table('pokemon_types'):
    if int(r['pokemon_id']) in pid: types[pid[int(r['pokemon_id'])]].append((int(r['slot']), tname[r['type_id']]))
for r in table('pokemon_stats'):
    if int(r['pokemon_id']) in pid: stats[pid[int(r['pokemon_id'])]][int(r['stat_id'])] = int(r['base_stat'])
for r in table('pokemon_abilities'):
    if int(r['pokemon_id']) in pid: abil[pid[int(r['pokemon_id'])]].append((int(r['slot']), int(r['ability_id']), r['is_hidden'] == '1'))
for r in table('pokemon_egg_groups'):
    if int(r['species_id']) in species: eggs[int(r['species_id'])].append(int(r['egg_group_id']))

PSEUDO = {149, 248, 373, 376, 445, 635, 706, 784, 887, 998}
ULTRA = set(range(793, 800)) | {803, 804, 805, 806}
PARADOX = set(range(984, 996)) | {1005, 1006, 1009, 1010, 1020, 1021, 1022, 1023}
LEVITATE = 26

# 생활: 손으로 정한 것 (모양 · 타입 규칙과 다른 것, 지도에서 눈에 띄는 1 · 2세대 위주). 늘려 가면 된다.
LIFE = {
    'f': [189, 330, 887, 6, 16, 17, 18, 21, 22, 41, 42, 142, 144, 145, 146, 149, 163, 164, 165, 166, 169, 176, 193, 198, 207, 227, 249, 250,
          12, 15, 49, 267, 269, 276, 277, 278, 279, 333, 334, 357, 373, 380, 381, 384, 396, 397, 398, 468, 469, 472, 487],
    'g': [83, 84, 85, 123, 127, 177, 178, 212, 225, 94, 100, 101, 214, 865],
    'l': [187, 188, 92, 93, 81, 82, 109, 110, 137, 200, 201, 233, 474, 429, 436, 437, 462, 479, 480, 481, 482, 442, 425, 426],
    'a': [245, 7, 8, 9, 54, 55, 60, 61, 62, 79, 80, 86, 98, 99, 138, 139, 140, 141, 147, 148, 158, 159, 160, 183, 184, 186, 194, 195, 199, 230],
    'w': [72, 73, 87, 90, 91, 116, 117, 118, 119, 120, 121, 129, 130, 131, 170, 171, 211, 222, 223, 224, 226],
}
LIFE_OF = {d: k for k, ds in LIFE.items() for d in ds}


def life(d, ty, sh, hab, abl):
    if d in LIFE_OF: return LIFE_OF[d]
    if sh in ('wings', 'bug-wings'): return 'f'
    if 'water' in ty:
        if sh in ('fish', 'squiggle', 'tentacles') or hab == 'sea': return 'w'
        if hab == 'waters-edge' or sh in ('upright', 'legs', 'quadruped', 'humanoid', 'arms', 'heads', 'armor'): return 'a'
        return 'w'
    if 'flying' in ty and sh not in ('legs', 'heads', 'quadruped', 'upright', 'humanoid'): return 'f'
    if LEVITATE in abl: return 'l'
    if sh == 'ball' and set(ty) & {'ghost', 'psychic', 'electric', 'steel', 'poison'}: return 'l'
    return 'g'


def pick(d, langs):
    for l in langs:
        if l in names[d]: return names[d][l]
    return ('', '')


dex = []
for d in sorted(species):
    s, m = species[d], mons[d]
    ty = [t for _, t in sorted(types[d])]
    sh, hab = shape.get(s['shape_id']), habitat.get(s['habitat_id'])
    ab = sorted(abil[d])
    dex.append({
        'id': d,
        'name': {k: pick(d, v)[0] for k, v in LANG.items()},
        'genus': {k: pick(d, v)[1] for k, v in LANG.items()},
        'types': ty,
        'h': int(m['height']) / 10, 'w': int(m['weight']) / 10,
        'gen': int(s['generation_id']),
        'tags': [t for t, on in [('legendary', s['is_legendary'] == '1'), ('mythical', s['is_mythical'] == '1'), ('baby', s['is_baby'] == '1'),
                                  ('pseudo', d in PSEUDO), ('ultra', d in ULTRA), ('paradox', d in PARADOX)] if on],
        'shape': sh, 'color': color.get(s['color_id']), 'habitat': hab,
        'life': life(d, ty, sh, hab, [a for _, a, _ in ab]),
        'stats': [stats[d].get(i, 0) for i in range(1, 7)],
        'abilities': [a for _, a, h in ab if not h], 'hidden': [a for _, a, h in ab if h],
        'eggs': eggs[d], 'from': int(s['evolves_from_species_id'] or 0), 'chain': int(s['evolution_chain_id']),
        'catch': int(s['capture_rate']),
    })

os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
json.dump(dex, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print(len(dex), 'species →', OUT, os.path.getsize(OUT) // 1024, 'KB')
from collections import Counter
print('life', Counter(x['life'] for x in dex))
if MAP:  # 3D 지도에 쓰는 것만: {번호: [키 m, 생활]}
    json.dump({x['id']: [x['h'], x['life']] for x in dex}, open(MAP, 'w', encoding='utf-8'), separators=(',', ':'))
    print('map →', MAP)
