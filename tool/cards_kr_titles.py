# 포켓몬 카드 도감 한국판 — 상품 페이지의 제목(medium-title) · 그림 목록 · 발매일을 상태 파일에 더한다 (1초에 한 번).
# 카드 목록 링크가 없는 상품(배틀 강화 BOX · 스타터 덱 …)도 제목으로 확장팩 표지를 찾게 (tool/cards_kr.py --build 가 씀).
# 쓰기: python tool/cards_kr_titles.py <작업 폴더>   (작업 폴더/kr_state.json)
import html, json, os, re, sys, time, urllib.request

S = os.path.join(sys.argv[1], 'kr_state.json')
st = json.load(open(S, encoding='utf-8'))
UA = 'hobby-atlas-tool (+https://github.com/mdefitko777/Gunpula)'
for n in range(1011, 1081):
    st['products'].setdefault(str(n), {'name': '', 'date': '', 'img': ''})
for k, v in sorted(st['products'].items(), key=lambda x: int(x[0])):
    if v.get('title'):
        continue
    try:
        req = urllib.request.Request(f'https://pokemoncard.co.kr/card/{k}', headers={'User-Agent': UA})
        h = urllib.request.urlopen(req, timeout=30).read().decode('utf-8', 'ignore')
    except Exception as e:
        print(k, 'ERR', e); time.sleep(1); continue
    m = re.search(r'medium-title[^>]*>([^<]*)', h)
    if not v.get('date') and (d := re.search(r'발매일[^0-9]*(\d{4})[.\-년 ]+(\d{1,2})[.\-월 ]+(\d{1,2})', h)):
        v['date'] = f'{d.group(1)}-{int(d.group(2)):02d}-{int(d.group(3)):02d}'
    v['title'] = html.unescape(m.group(1)).strip() if m else '-'
    v['imgs'] = list(dict.fromkeys(re.findall(r"/s3\.php\?key=[^\"' )]+", h)))
    print(k, v['title'][:60], len(v['imgs']), flush=True)
    json.dump(st, open(S, 'w', encoding='utf-8'), ensure_ascii=False)
    time.sleep(1)
