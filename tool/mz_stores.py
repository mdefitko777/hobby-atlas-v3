# 메자스타(포켓몬태그스타) 설치 장소 → lib/data/mz_stores.dart
# 출처: 공식 사이트 설치장소 페이지 (robots.txt 허용). 다시 만들기: python tool/mz_stores.py
# 페이지의 coordX 는 경도, coordY 는 위도다 (주석은 거꾸로지만 지도 코드가 LatLng(coordY, coordX) 로 쓴다).
import html, re, sys, urllib.request

URL = 'https://pokemontagstar.co.kr/kr/sub/place.php'
AREAS = {1: '서울', 2: '강원', 3: '경기', 4: '경남', 5: '경북', 6: '광주', 7: '대구', 8: '대전', 9: '부산', 10: '세종',
         11: '울산', 12: '인천', 13: '전남', 14: '전북', 15: '제주', 16: '충남', 17: '충북'}

def main():
    if len(sys.argv) > 1:
        s = open(sys.argv[1], encoding='utf-8').read()
    else:
        req = urllib.request.Request(URL, headers={'User-Agent': 'Mozilla/5.0'})
        s = urllib.request.urlopen(req, timeout=30).read().decode('utf-8')
    # 표는 20줄씩 나뉘어 있어서 지도 스크립트의 배열(전체)을 읽는다
    def arr(name):
        body = re.search(r'var %s\s*=\s*\[(.*?)\];' % name, s, re.S).group(1)
        return re.findall(r"'((?:[^'\\]|\\.)*)'", body)
    cates = [int(x) for x in re.findall(r'\d+', re.search(r'var cateId = \[(.*?)\]', s, re.S).group(1))]
    addrs, names, lngs, lats = arr('listData'), arr('listData2'), arr('coordX'), arr('coordY')
    assert len({len(x) for x in (cates, addrs, names, lngs, lats)}) == 1 and len(cates) >= 100, \
        [len(x) for x in (cates, addrs, names, lngs, lats)]
    rows = list(zip(lngs, lats, names, addrs))
    def q(t):
        return "'" + ' '.join(html.unescape(t).split()).replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$') + "'"
    out = []
    for (lng, lat, name, addr), c in zip(rows, cates):
        la, ln = float(lat.strip() or 0), float(lng.strip() or 0)
        if not (32 < la < 39.5 and 124 < ln < 132):
            print('좌표 없음/이상:', name, lat, lng); la = ln = 0.0
        out.append((c, q(name), q(addr), la, ln))
    out.sort(key=lambda r: (r[0], r[2], r[1]))
    with open('lib/data/mz_stores.dart', 'w', encoding='utf-8', newline='\n') as f:
        f.write('// 자동으로 만든 파일 — python tool/mz_stores.py (손으로 고치지 않는다)\n'
                '// 출처: 포켓몬태그스타 공식 설치 장소 %s · %d곳\nlibrary;\n\n' % (URL, len(out)))
        f.write("/// 메자스타 기계가 있는 가게 (한국 공식 목록). lat · lng 가 0 이면 위치 모름\n"
                'typedef MzShop = ({String area, String name, String addr, double lat, double lng});\n\n')
        f.write('const List<MzShop> mzShops = [\n')
        for c, n, a, la, ln in out:
            f.write("  (area: '%s', name: %s, addr: %s, lat: %.5f, lng: %.5f),\n" % (AREAS[c], n, a, la, ln))
        f.write('];\n')
    print(len(out), '곳')

main()
