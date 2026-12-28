# 포켓몬 카드 도감 (한국) — pokemoncard.co.kr (robots.txt: Allow /) 공개 화면만 읽는다. 1초에 한 번.
# 카드 목록 검색은 화면 안 요청이라 막혀 있어(접근불가) 쓰지 않고, 카드 화면 주소의 번호 규칙으로 하나씩 읽는다:
#   /cards/detail/BS<연도><탄 3자리><번호 3자리>  — 없는 번호는 빈 화면 (15 KB 쯤)
#   1) 카드: 이름 · 번호/총수 · 등급 · 확장팩 이름 · 그림 · 도감 번호 · 카드 종류 · HP
#   2) 제품 /card/<번호>: 이름 · 발매일 · 첫 그림 (확장팩 표지)
# 결과: <작업 폴더>/kr_state.json (이어 받기) → --build 로 pokemon-cards-kr.json
# 쓰기: python tool/cards_kr.py <작업 폴더> [--years 2023-2026] [--products 700-1010] [--build <내보낼 파일> --csv <PokeAPI csv 폴더>]
import html, json, os, re, sys, time, urllib.parse, urllib.request

WORK = sys.argv[1]
args = sys.argv[2:]
opt = lambda k, d=None: args[args.index(k) + 1] if k in args else d
BASE = 'https://pokemoncard.co.kr'
UA = 'hobby-atlas-tool (+https://github.com/mdefitko777/Gunpula)'
os.makedirs(WORK, exist_ok=True)
STATE = os.path.join(WORK, 'kr_state.json')
state = json.load(open(STATE, encoding='utf-8')) if os.path.exists(STATE) else {}
state.setdefault('products', {})
state.setdefault('cards', {})
state.setdefault('missing', [])
missing = set(state['missing'])
_last = [0.0]


def get(path):
    wait = 1.0 - (time.time() - _last[0])
    if wait > 0: time.sleep(wait)
    _last[0] = time.time()
    req = urllib.request.Request(BASE + path, headers={'User-Agent': UA})
    for i in range(3):
        try:
            return urllib.request.urlopen(req, timeout=40).read().decode('utf-8', 'replace')
        except Exception as e:  # noqa: BLE001
            if i == 2:
                print('fail', path, e, flush=True)
                return None
            time.sleep(5)


def lines_of(s):
    i = s.find('<body')
    t = re.sub(r'<script.*?</script>|<style.*?</style>', '', s[i:], flags=re.S)
    t = re.sub(r'<[^>]+>', '\n', t)
    return [l.strip() for l in html.unescape(t).split('\n') if l.strip()]


def save():
    state['missing'] = sorted(missing)
    json.dump(state, open(STATE, 'w', encoding='utf-8'), ensure_ascii=False)


RARITY = re.compile(r'^(C|U|R|RR|RRR|AR|SR|SAR|UR|HR|ACE|CHR|CSR|S|SSR|K|A|TR|PR|MUR|MA|BWR|IR|SIR|-)$')


def card(cid):
    """카드 하나 — 없으면 None"""
    if cid in state['cards']: return state['cards'][cid]
    if cid in missing: return None
    s = get(f'/cards/detail/{cid}')
    if s is None: return None
    img = re.search(r'src="([^"]+)"\s+class="feature_image"', s)
    if not img:
        missing.add(cid)
        return None
    L = lines_of(s)
    d = {'img': html.unescape(img.group(1)).split('?')[0]}
    st = re.search(r'class="search_href">([^<]+)<', s)
    if st: d['set'] = html.unescape(st.group(1)).strip()
    for j, l in enumerate(L):
        if 'num' not in d and re.fullmatch(r'[A-Za-z]*\d+\s*/\s*[A-Za-z-]*\d+|\d+', l) and j < 40 and j > 10:
            d['num'] = l.replace(' ', '')
            if j + 1 < len(L) and RARITY.match(L[j + 1]): d['rarity'] = L[j + 1]
        if l == '일러스트' and j + 2 < len(L) and 'name' not in d:
            d['illust'] = L[j + 1]
            d['name'] = L[j + 2]
        if l.startswith('HP') and l[2:].strip().isdigit() and 'hp' not in d: d['hp'] = int(l[2:])
        if l.startswith('카드 종류 :'): d['kind'] = l.split(':', 1)[1].strip()
        m = re.match(r'No\.\s*(\d+)', l)
        if m and 'dex' not in d: d['dex'] = int(m.group(1))
    state['cards'][cid] = d
    return d


if '--build' not in args:
    # 1) 카드 — 연도마다 탄 001 부터, 번호는 3장 연속 없을 때까지, 탄은 8개 연속 없을 때까지
    y0, y1 = [int(x) for x in opt('--years', '2023-2026').split('-')]
    for y in range(y1, y0 - 1, -1):  # 새 연도부터
        gone = 0
        for st in range(1, 60):
            got, miss = 0, 0
            for n in range(1, 1000):
                if card(f'BS{y}{st:03d}{n:03d}'):
                    got += 1
                    miss = 0
                else:
                    miss += 1
                    if miss >= (3 if got else 1): break
            print('set', y, st, got, flush=True)
            save()
            gone = 0 if got else gone + 1
            if gone >= 8: break  # 탄 번호가 비는 해가 있다 (2023 의 5번)
    # 2) 제품 (표지 · 발매일)
    p0, p1 = [int(x) for x in opt('--products', '700-1010').split('-')]
    for n in range(p0, p1 + 1):
        if str(n) in state['products']: continue
        s = get(f'/card/{n}')
        if s is None: continue
        L = lines_of(s)
        m = re.search(r'cards\?s=([^"\']+)', s)
        name = urllib.parse.unquote(html.unescape(m.group(1))) if m else ''
        date = L[L.index('발매일') + 1] if '발매일' in L and L.index('발매일') + 1 < len(L) else ''
        imgs = re.findall(r'<img src="(/s3\.php\?key=[^"]+)"', s)
        state['products'][str(n)] = {'name': name, 'date': date, 'img': html.unescape(imgs[0]) if imgs else ''}
        if n % 20 == 0:
            save()
            print('product', n, name, date, flush=True)
    save()
    print('done', len(state['cards']), 'cards', flush=True)
else:
    # 내보내기: 탄(확장팩)마다 묶고, 표지는 같은 이름의 제품 그림
    out = opt('--build')
    # 카드 화면에 「No.」 가 없는 포켓몬 카드는 이름 속 포켓몬 이름으로 도감 번호 (긴 이름부터: 메가리자몽 · 민화의 뚜벅쵸 …)
    ko = []
    if opt('--csv'):
        import csv
        for r in csv.DictReader(open(os.path.join(opt('--csv'), 'pokemon_species_names.csv'), encoding='utf-8')):
            if r['local_language_id'] == '3' and int(r['pokemon_species_id']) <= 1025:
                ko.append((r['name'], int(r['pokemon_species_id'])))
        ko.sort(key=lambda x: -len(x[0]))

    def dex_of(d):
        if d.get('dex'): return d['dex']
        kind = d.get('kind', '')
        if '포켓몬' not in kind or '도구' in kind: return 0
        name = d.get('name', '')
        words = name.split()
        return next((i for n, i in ko if (n in name if len(n) >= 2 else n in words)), 0)  # 뮤 · 삐 는 한 낱말일 때만

    # 제품 이름 ↔ 카드의 확장팩 이름: 「포켓몬 카드 게임」 · 띄어쓰기 · 가운뎃점 모양은 빼고 맞춘다
    norm = lambda t: re.sub(r'[\s·・]', '', t).replace('포켓몬카드게임', '')
    # 이름은 카드 목록 링크(name)에서, 없으면 상품 페이지 제목(title — tool/cards_kr_titles.py 가 채움)에서
    by_name = {norm(p['name']): p for p in state['products'].values() if p.get('name')}
    for p in state['products'].values():  # 제목은 이름으로 못 찾은 것만
        if p.get('title') and p['title'] != '-': by_name.setdefault(norm(p['title']), p)
    sets = {}
    for cid, d in sorted(state['cards'].items()):
        key = cid[2:9]  # 연도 + 탄
        d = {**d, 'set': d.get('set', '').replace('・', '·'), 'name': d.get('name', '').replace('・', '·')}  # 일본식 가운뎃점
        s = sets.setdefault(key, {'id': f'kr-{key}', 'name': d['set'], 'cards': []})
        if not s['name'] and d.get('set'): s['name'] = d['set']
        s['cards'].append({'id': cid, 'no': d.get('num', ''), 'name': d.get('name', ''), 'rarity': d.get('rarity', ''),
                           'img': BASE + d['img'] if d['img'].startswith('/') else d['img'], 'dex': dex_of(d),
                           'kind': d.get('kind', ''), 'hp': d.get('hp', 0), 'illust': d.get('illust', '')})
    result = []
    for key, s in sorted(sets.items(), reverse=True):
        p = by_name.get(norm(s['name']), {})
        s['date'] = p.get('date', '')
        s['cover'] = BASE + p['img'] if p.get('img') else ''
        # 탄 홍보 그림 (가로 큰 그림 — 상품 페이지의 *_bg_* 파일). 없으면 ''
        bg = next((i for i in p.get('imgs', []) if '_bg_' in i.lower()), '')
        s['banner'] = BASE + html.unescape(bg) if bg else ''
        result.append(s)
    json.dump({'region': 'KR', 'source': BASE, 'sets': result}, open(out, 'w', encoding='utf-8'), ensure_ascii=False,
              separators=(',', ':'))
    print(len(result), 'sets', sum(len(s['cards']) for s in result), 'cards →', out)
