# 포켓몬 도감 파일 (Gunpula data/atlas/pokedex*.json) — 앱 도감 › 포켓몬 도감 화면이 읽는다.
# 출처: PokeAPI/pokeapi data/v2/csv (공식 게임 데이터 정리본). 바탕 표(종 · 생활)는 pokedex.py 와 같은 규칙.
# 만드는 파일 4개 (필요한 화면이 처음 부를 때 받는다):
#   pokedex.json        1~1025 한 줄씩: 이름 · 분류(한 · 중 · 일 · 영), 타입, 키 · 몸무게, 세대, 표시(전설 …), 종족값, 특성,
#                       알 그룹, 진화 전 · 조건, 성비, 포획률, 부화 걸음, 성장 속도, 지역 도감 번호
#   pokedex-names.json  번호 → 이름 표 (타입 · 특성(+설명) · 알 그룹 · 도구 · 게임 · 장소 · 성격 · 지역 도감 · 기술) 네 말
#   pokedex-text-<말>.json  도감 설명 (게임마다, 같은 글은 한 번) — ko · zh · ja · en 따로
#   pokedex-moves.json  기술 표(타입 · 분류 · 위력 · 명중 · PP) + 종마다 배우는 기술 (가장 새 게임 하나)
#   pokedex-where.json  종마다 나오는 곳 (게임 → [장소, 방법, 최저 Lv, 최고 Lv])
# 쓰기: python tool/pokedex_atlas.py <csv 폴더> <내보낼 폴더>
# 다음에 python tool/place_names.py <PKHeX 장소 글 폴더> <내보낸 폴더>/pokedex-names.json — 장소 이름 한 · 중 · 일 (PokeAPI 에 없는 것)
import csv, json, os, sys
from collections import defaultdict

SRC, OUT = sys.argv[1], sys.argv[2]
LANG = {'ko': ['3'], 'zh': ['12', '4'], 'ja': ['11', '1'], 'en': ['9']}
MAX = 1025


def table(name):
    return list(csv.DictReader(open(os.path.join(SRC, name + '.csv'), encoding='utf-8')))


def langs(rows, key, field='name'):
    """번호 → {말: 글} (말마다 첫 번째로 맞는 언어 번호)"""
    by = defaultdict(dict)
    for r in rows:
        by[r[key]][r['local_language_id']] = r[field]
    out = {}
    for k, m in by.items():
        v = {}
        for l, ids in LANG.items():
            for i in ids:
                if m.get(i):
                    v[l] = ' '.join(m[i].split())
                    break
        if 'en' in v:
            for l in LANG:
                v.setdefault(l, v['en'])  # 그 말 이름이 없으면 영어
        if v:
            out[k] = v
    return out


species = {int(r['id']): r for r in table('pokemon_species') if int(r['id']) <= MAX}
mons = {int(r['species_id']): r for r in table('pokemon') if r['is_default'] == '1' and int(r['species_id']) in species}
pid = {int(m['id']): s for s, m in mons.items()}
tid = {r['id']: r['identifier'] for r in table('types')}
shape = {r['id']: r['identifier'] for r in table('pokemon_shapes')}
habitat = {r['id']: r['identifier'] for r in table('pokemon_habitats')}
color = {r['id']: r['identifier'] for r in table('pokemon_colors')}
growth = {r['id']: r['identifier'] for r in table('growth_rates')}
sp_names = defaultdict(dict)
for r in table('pokemon_species_names'):
    sp_names[r['pokemon_species_id']][r['local_language_id']] = r
types, stats, abil, eggs = defaultdict(list), defaultdict(dict), defaultdict(list), defaultdict(list)
for r in table('pokemon_types'):
    if int(r['pokemon_id']) in pid: types[pid[int(r['pokemon_id'])]].append((int(r['slot']), tid[r['type_id']]))
for r in table('pokemon_stats'):
    if int(r['pokemon_id']) in pid: stats[pid[int(r['pokemon_id'])]][int(r['stat_id'])] = int(r['base_stat'])
for r in table('pokemon_abilities'):
    if int(r['pokemon_id']) in pid: abil[pid[int(r['pokemon_id'])]].append((int(r['slot']), int(r['ability_id']), r['is_hidden'] == '1'))
for r in table('pokemon_egg_groups'):
    if int(r['species_id']) in species: eggs[int(r['species_id'])].append(int(r['egg_group_id']))

# 진화 조건 (기본 한 줄): lv 레벨 · item 도구 · trade 통신교환 · friend 친밀도 · held 지닌 도구 · move 기술 · time 낮밤 · other
evo = {}
trig = {r['id']: r['identifier'] for r in table('evolution_triggers')}
for r in table('pokemon_evolution'):
    s = int(r['evolved_species_id'])
    if s not in species or s in evo: continue
    c = {}
    if r['minimum_level']: c['lv'] = int(r['minimum_level'])
    if r['trigger_item_id']: c['item'] = int(r['trigger_item_id'])
    if r['held_item_id']: c['held'] = int(r['held_item_id'])
    if r['minimum_happiness']: c['friend'] = int(r['minimum_happiness'])
    if r['known_move_id']: c['move'] = int(r['known_move_id'])
    if r['time_of_day']: c['time'] = r['time_of_day']
    t = trig.get(r['evolution_trigger_id'], '')
    if t == 'trade': c['trade'] = 1
    if not c: c['other'] = t or 1
    evo[s] = c

PSEUDO = {149, 248, 373, 376, 445, 635, 706, 784, 887, 998}
ULTRA = set(range(793, 800)) | {803, 804, 805, 806}
PARADOX = set(range(984, 996)) | {1005, 1006, 1009, 1010, 1020, 1021, 1022, 1023}

# 지역 도감 번호 (본편만, 전국 제외)
dexes = {r['id']: r['identifier'] for r in table('pokedexes') if r['is_main_series'] == '1' and r['identifier'] != 'national'}
dexno = defaultdict(dict)
for r in table('pokemon_dex_numbers'):
    if r['pokedex_id'] in dexes and int(r['species_id']) in species:
        dexno[int(r['species_id'])][dexes[r['pokedex_id']]] = int(r['pokedex_number'])

# 생활 (pokedex.py 와 같은 규칙) — 지도에서 같이 쓴다
_src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'pokedex.py'), encoding='utf-8').read()
exec(_src[_src.index('LEVITATE ='):_src.index('def pick(')])  # LIFE 표 · life() 를 그대로 쓴다
life_of = {}
for d in species:
    ty = [t for _, t in sorted(types[d])]
    s = species[d]
    life_of[d] = life(d, ty, shape.get(s['shape_id']), habitat.get(s['habitat_id']), [a for _, a, _ in abil[d]])  # noqa: F821


def names4(d, field):
    m = sp_names[str(d)]
    v = {}
    for l, ids in LANG.items():
        for i in ids:
            if m.get(i, {}).get(field):
                v[l] = m[i][field]
                break
    return v


dex = []
for d in sorted(species):
    s = species[d]
    ab = sorted(abil[d])
    row = {
        'id': d,
        'name': names4(d, 'name'),
        'genus': names4(d, 'genus'),
        'types': [t for _, t in sorted(types[d])],
        'h': int(mons[d]['height']) / 10,
        'w': int(mons[d]['weight']) / 10,
        'gen': int(s['generation_id']),
        'tags': [t for t, on in [('legendary', s['is_legendary'] == '1'), ('mythical', s['is_mythical'] == '1'), ('baby', s['is_baby'] == '1'),
                                  ('pseudo', d in PSEUDO), ('ultra', d in ULTRA), ('paradox', d in PARADOX)] if on],
        'color': color.get(s['color_id']),
        'life': life_of[d],
        'stats': [stats[d].get(i, 0) for i in range(1, 7)],
        'abilities': [a for _, a, h in ab if not h],
        'hidden': [a for _, a, h in ab if h],
        'eggs': eggs[d],
        'from': int(s['evolves_from_species_id'] or 0),
        'chain': int(s['evolution_chain_id']),
        'catch': int(s['capture_rate']),
        'gender': int(s['gender_rate']),  # -1 성별 없음, 0~8 = 암컷 8분의 몇
        'hatch': int(s['hatch_counter'] or 0),
        'growth': growth.get(s['growth_rate_id'], ''),
    }
    if d in evo: row['evo'] = evo[d]
    if dexno[d]: row['dex'] = dexno[d]
    dex.append(row)

# 배우는 기술 — 종마다 가장 새 본편 게임 하나 (스칼렛 · 바이올렛 → 레전드 Z-A → 소드 · 실드 → …)
ORDER = ['25', '30', '20', '23', '24', '18', '17', '16', '15', '14', '11', '10', '9', '8', '7', '6', '5', '4', '3', '2', '1']
by_vg = defaultdict(lambda: defaultdict(list))
for r in table('pokemon_moves'):
    p = int(r['pokemon_id'])
    if p not in pid: continue
    by_vg[pid[p]][r['version_group_id']].append((int(r['move_id']), int(r['pokemon_move_method_id']), int(r['level'] or 0)))
learn, used = {}, set()
for d in species:
    for vg in ORDER:
        if vg in by_vg[d]:
            seen, rows = set(), []
            for m, meth, lv in sorted(by_vg[d][vg], key=lambda x: (x[1], x[2], x[0])):
                if (m, meth) in seen: continue
                seen.add((m, meth))
                rows.append([m, meth, lv])
                used.add(m)
            learn[d] = {'vg': int(vg), 'm': rows}
            break
dclass = {r['id']: r['identifier'] for r in table('move_damage_classes')}
moves = {}
for r in table('moves'):
    if int(r['id']) in used:
        moves[r['id']] = [tid.get(r['type_id'], ''), dclass.get(r['damage_class_id'], ''), int(r['power'] or 0),
                          int(r['accuracy'] or 0), int(r['pp'] or 0)]

# 나오는 곳 — 게임 → [장소 번호, 방법, 최저, 최고] (같은 곳 · 방법은 한 줄로)
slot = {r['id']: r for r in table('encounter_slots')}
area = {r['id']: r for r in table('location_areas')}
where = defaultdict(lambda: defaultdict(dict))
places = set()
for r in table('encounters'):
    p = int(r['pokemon_id'])
    if p not in pid: continue
    loc = area[r['location_area_id']]['location_id']
    meth = slot[r['encounter_slot_id']]['encounter_method_id']
    k = (loc, meth)
    lo, hi = int(r['min_level']), int(r['max_level'])
    cur = where[pid[p]][r['version_id']].get(k)
    where[pid[p]][r['version_id']][k] = (min(lo, cur[0]), max(hi, cur[1])) if cur else (lo, hi)
    places.add(loc)
where_out = {
    str(d): {v: [[int(l), int(m), lo, hi] for (l, m), (lo, hi) in sorted(rows.items(), key=lambda x: (int(x[0][0]), int(x[0][1])))]
             for v, rows in sorted(vs.items(), key=lambda x: int(x[0]))}
    for d, vs in sorted(where.items())
}

# 도감 설명 — 말마다 게임 순서대로, 같은 글은 처음 게임에만
text = {l: {} for l in LANG}
fl = defaultdict(lambda: defaultdict(dict))
for r in table('pokemon_species_flavor_text'):
    if int(r['species_id']) <= MAX:
        fl[r['species_id']][r['language_id']][int(r['version_id'])] = ' '.join(r['flavor_text'].replace('\u000c', ' ').split())
for d, by_lang in fl.items():
    for l, ids in LANG.items():
        rows, seen = [], set()
        merged = {}
        for i in reversed(ids):
            merged.update(by_lang.get(i, {}))
        for v in sorted(merged):
            t = merged[v]
            if t in seen: continue
            seen.add(t)
            rows.append([v, t])
        if rows: text[l][d] = rows

# 이름 표
ab_names = langs(table('ability_names'), 'ability_id')
ab_text = defaultdict(dict)
for r in table('ability_flavor_text'):
    ab_text[r['ability_id']][r['language_id']] = (int(r['version_group_id']), ' '.join(r['flavor_text'].split()))
used_ab = {a for x in dex for a in x['abilities'] + x['hidden']}
abilities = {}
for a in sorted(used_ab):
    v = {'name': ab_names.get(str(a), {})}
    t = {}
    for l, ids in LANG.items():
        for i in ids:
            if i in ab_text[str(a)]:
                t[l] = ab_text[str(a)][i][1]
                break
    v['text'] = t
    abilities[str(a)] = v
items_used = {c[k] for x in dex for k in ('item', 'held') if (c := x.get('evo')) and k in c}
item_names = {k: v for k, v in langs(table('item_names'), 'item_id').items() if int(k) in items_used}
move_names = {k: v for k, v in langs(table('move_names'), 'move_id').items() if k in moves}
for x in dex:
    if (c := x.get('evo')) and 'move' in c:
        move_names.setdefault(str(c['move']), langs(table('move_names'), 'move_id').get(str(c['move']), {}))
loc_names = {k: v for k, v in langs(table('location_names'), 'location_id').items() if k in places}
vnames = langs(table('version_names'), 'version_id')
names = {
    'type': {tid[k]: v for k, v in langs(table('type_names'), 'type_id').items() if k in tid},
    'ability': abilities,
    'egg': langs(table('egg_group_prose'), 'egg_group_id'),
    'item': item_names,
    'move': move_names,
    'version': vnames,
    'versionGroup': {r['id']: [int(v['id']) for v in table('versions') if v['version_group_id'] == r['id']] for r in table('version_groups')},
    'place': loc_names,
    'nature': {r['id']: {'name': langs(table('nature_names'), 'nature_id').get(r['id'], {}), 'up': int(r['increased_stat_id']),
                         'down': int(r['decreased_stat_id'])} for r in table('natures')},
    'dex': {dexes[k]: v for k, v in langs(table('pokedex_prose'), 'pokedex_id').items() if k in dexes},
    'method': {r['id']: r['identifier'] for r in table('encounter_methods')},
}
# 타입 상성 (공격 → 방어 배율 ×100, 100 은 뺀다)
eff = defaultdict(dict)
for r in table('type_efficacy'):
    if r['damage_factor'] != '100' and r['damage_type_id'] in tid and r['target_type_id'] in tid:
        eff[tid[r['damage_type_id']]][tid[r['target_type_id']]] = int(r['damage_factor'])
names['efficacy'] = eff

os.makedirs(OUT, exist_ok=True)


def dump(name, v):
    p = os.path.join(OUT, name)
    json.dump(v, open(p, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'), sort_keys=False)
    print(name, os.path.getsize(p) // 1024, 'KB')


dump('pokedex.json', dex)
dump('pokedex-names.json', names)
for l in LANG:
    dump(f'pokedex-text-{l}.json', text[l])  # 말마다 따로 (고른 말 하나만 받는다)
dump('pokedex-moves.json', {'moves': moves, 'learn': {str(k): v for k, v in sorted(learn.items())}})
dump('pokedex-where.json', where_out)
