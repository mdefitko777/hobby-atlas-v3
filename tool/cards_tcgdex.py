# 포켓몬 카드 도감 (일본 · 대만 · 중국 · 미국) — TCGdex API (api.tcgdex.net, robots.txt 는 크롤러만 막고 API 는 쓰라고 적혀 있다).
# 스칼렛&바이올렛 · MEGA 시대 탄만, 그림이 있는 카드만 (중국판은 그림이 없어 뺐다). 카드 이름 → 도감 번호는 PokeAPI 이름 표로 맞춘다 (긴 이름부터).
# 결과: <내보낼 폴더>/pokemon-cards-<jp|tw|us>.json  {region, sets: [{id, name, date, cover, cards: [{id, no, name, img, dex}]}]}
# 쓰기: python tool/cards_tcgdex.py <PokeAPI csv 폴더> <내보낼 폴더>
import csv, json, os, re, sys, time, urllib.request

CSV, OUT = sys.argv[1], sys.argv[2]
API = 'https://api.tcgdex.net/v2'
UA = 'hobby-atlas-tool (+https://github.com/mdefitko777/Gunpula)'
# 말 · 시리즈 · 지역 · 이름 표 언어 (PokeAPI local_language_id)
PLAN = [
    ('ja', ['SV', 'M'], 'jp', ['11', '1']),
    ('zh-tw', ['SV'], 'tw', ['4']),
    ('en', ['sv', 'me'], 'us', ['9']),
]
_last = [0.0]


def get(path):
    wait = 0.4 - (time.time() - _last[0])
    if wait > 0: time.sleep(wait)
    _last[0] = time.time()
    for i in range(3):
        try:
            req = urllib.request.Request(API + path, headers={'User-Agent': UA})
            return json.loads(urllib.request.urlopen(req, timeout=60).read().decode('utf-8'))
        except Exception as e:  # noqa: BLE001
            if i == 2:
                print('fail', path, e, flush=True)
                return None
            time.sleep(3)


names = {}
for r in csv.DictReader(open(os.path.join(CSV, 'pokemon_species_names.csv'), encoding='utf-8')):
    if int(r['pokemon_species_id']) <= 1025:
        names.setdefault(r['local_language_id'], []).append((r['name'], int(r['pokemon_species_id'])))
for k in names:
    names[k].sort(key=lambda x: -len(x[0]))  # 긴 이름부터 (메가리자몽 X 안의 리자몽 · 피카츄 안의 피츄 …)


def dex_of(card_name, langs):
    for l in langs:
        for n, d in names.get(l, []):
            if l != '9' and len(n) >= 2 and n in card_name: return d
            if l == '9' and re.search(r'\b' + re.escape(n.lower()) + r'\b', card_name.lower()): return d
    return 0


os.makedirs(OUT, exist_ok=True)
for lang, series, region, langs in PLAN:
    sets = []
    for sid in series:
        s = get(f'/{lang}/series/{sid}')
        for brief in (s or {}).get('sets', []):
            d = get(f'/{lang}/sets/{brief["id"]}')
            if not d: continue
            cards = [c for c in d.get('cards', []) if c.get('image')]
            if not cards: continue
            sets.append({
                'id': f'{region}-{d["id"]}',
                'name': d.get('name', ''),
                'date': d.get('releaseDate', ''),
                'cover': (d['logo'] + '.webp') if d.get('logo') else '',
                'total': (d.get('cardCount') or {}).get('official', 0),
                'cards': [{'id': c['id'], 'no': c.get('localId', ''), 'name': c.get('name', ''),
                           'img': c['image'] + '/low.webp', 'dex': dex_of(c.get('name', ''), langs)} for c in cards],
            })
            print(region, d['id'], d.get('name'), len(cards), flush=True)
    sets.sort(key=lambda x: x['date'], reverse=True)
    p = os.path.join(OUT, f'pokemon-cards-{region}.json')
    json.dump({'region': region.upper(), 'source': 'TCGdex', 'sets': sets}, open(p, 'w', encoding='utf-8'), ensure_ascii=False,
              separators=(',', ':'))
    print(region, len(sets), 'sets', sum(len(s['cards']) for s in sets), 'cards', os.path.getsize(p) // 1024, 'KB', flush=True)
