# 포켓몬 카드 도감 일본판 보충 — TCGdex 에 그림이 없는 새 탄(MEGA · 블랙볼트/화이트플레어 …)을 공식 카드 검색에서.
# 출처: www.pokemon-card.com/card-search (robots.txt 없음). 1초에 한 번. 목록 = resultAPI.php?pg=<상품>, 번호 · 등급 = 카드 상세.
# 이미 pokemon-cards-jp.json 에 있는 탄(그림 폴더 코드가 같은 것)은 건너뛴다. 프로모 · 재록 덱(Generations)은 뺀다.
# 쓰기: python tool/cards_jp_official.py <PokeAPI csv 폴더> <pokemon-cards-jp.json> <상태 파일>
import csv, html, json, os, re, sys, time, urllib.request

CSV, OUT, STATE = sys.argv[1], sys.argv[2], sys.argv[3]
BASE = 'https://www.pokemon-card.com'
UA = 'hobby-atlas-tool (+https://github.com/mdefitko777/Gunpula)'
_last = [0.0]


def get(url, as_json=False):
    wait = 1.0 - (time.time() - _last[0])
    if wait > 0: time.sleep(wait)
    _last[0] = time.time()
    for i in range(3):
        try:
            req = urllib.request.Request(url, headers={'User-Agent': UA})
            body = urllib.request.urlopen(req, timeout=60).read().decode('utf-8', 'ignore')
            return json.loads(body) if as_json else body
        except Exception as e:  # noqa: BLE001
            if i == 2:
                print('fail', url, e, flush=True)
                return None
            time.sleep(5)


names = []
for r in csv.DictReader(open(os.path.join(CSV, 'pokemon_species_names.csv'), encoding='utf-8')):
    if int(r['pokemon_species_id']) <= 1025 and r['local_language_id'] in ('11', '1'):
        names.append((r['name'], int(r['pokemon_species_id'])))
names.sort(key=lambda x: -len(x[0]))


def dex_of(n):
    for k, d in names:
        if len(k) >= 2 and k in n: return d
    return 0


st = json.load(open(STATE, encoding='utf-8')) if os.path.exists(STATE) else {'cards': {}, 'sets': {}}
book = json.load(open(OUT, encoding='utf-8'))
have = {s['id'].split('-', 1)[1] for s in book['sets']}

page = get(BASE + '/card-search/index.php')
products = re.findall(r'pg", value: "(\d+)", group: "group-item-name", label: "([^"]*)"', page)
skip_words = ('プロモ', 'Generations', 'スタートデッキ100')  # 스타트덱 100 은 재록 774장 — 한국판에서 이미 본다
for pg, label in products:
    label = html.unescape(label)
    if int(pg) < 942 or any(w in label for w in skip_words):
        continue
    s = st['sets'].get(pg)
    if s is None:
        cards, n = [], 1
        while True:
            d = get(f'{BASE}/card-search/resultAPI.php?keyword=&regulation_sidebar_form=all&pg={pg}&page={n}&sm_and_keyword=true', True)
            if not d: break
            cards += d.get('cardList', [])
            if n >= d.get('maxPage', 1): break
            n += 1
        if not cards:
            continue
        code = cards[0]['cardThumbFile'].split('/')[-2]
        s = st['sets'][pg] = {'label': label, 'code': code, 'cards': cards}
        json.dump(st, open(STATE, 'w', encoding='utf-8'), ensure_ascii=False)
    if s['code'] in have:
        print('있음', pg, s['code'], label, flush=True)
        continue
    for c in s['cards']:
        cid = c['cardID']
        if cid in st['cards']: continue
        h = get(f'{BASE}/card-search/details.php/card/{cid}/regu/all') or ''
        m = re.search(r'(\d{3})&nbsp;/&nbsp;(\d{3})', h)
        r = re.search(r'ic_rare_([a-z]+)', h)
        st['cards'][cid] = {'no': m.group(1) if m else '', 'total': m.group(2) if m else '', 'rare': r.group(1).upper() if r else ''}
        if len(st['cards']) % 20 == 0:
            json.dump(st, open(STATE, 'w', encoding='utf-8'), ensure_ascii=False)
            print(len(st['cards']), s['code'], flush=True)
    json.dump(st, open(STATE, 'w', encoding='utf-8'), ensure_ascii=False)

# 탄 날짜 · 표지(로고)는 TCGdex 탄 정보에서 (있으면)
added = 0
for pg, s in st['sets'].items():
    if s['code'] in have: continue
    info = get(f'https://api.tcgdex.net/v2/ja/sets/{s["code"]}', True) or {}
    cards = []
    for c in s['cards']:
        meta = st['cards'].get(c['cardID'], {})
        cards.append({'id': f'{s["code"]}-{meta.get("no") or c["cardID"]}', 'no': meta.get('no', ''),
                      'name': html.unescape(c['cardNameViewText']), 'img': BASE + c['cardThumbFile'],
                      'rarity': meta.get('rare', ''), 'dex': dex_of(c['cardNameViewText'])})
    cards.sort(key=lambda x: x['no'])
    total = next((int(st['cards'][c['cardID']]['total']) for c in s['cards'] if st['cards'].get(c['cardID'], {}).get('total')), 0)
    book['sets'].append({'id': f'jp-{s["code"]}', 'name': s['label'], 'date': info.get('releaseDate', ''),
                         'cover': (info['logo'] + '.webp') if info.get('logo') else '', 'total': total, 'cards': cards})
    have.add(s['code'])
    added += 1
book['sets'].sort(key=lambda x: x['date'] or '9999', reverse=True)
book['source'] = 'TCGdex · pokemon-card.com'
json.dump(book, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print('더한 탄', added, flush=True)
