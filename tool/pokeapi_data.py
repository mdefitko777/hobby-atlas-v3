# PokeAPI 이름 · 그림 목록 → lib/data/pokeapi_data.dart (포켓몬 이름 1 ~ 1025 · 하트 모양에 쓰는 아이템 · 리본 · 증표)
# 출처: PokeAPI/pokeapi data/v2/csv (공식 게임 이름, 한국어 3 · 간체 12 · 일본어 11 · 영어 9) +
#       PokeAPI/sprites 저장소의 파일 목록 (그림이 있는 것만 넣는다).
# 다시 만들기: python tool/pokeapi_data.py  (받은 파일을 다시 쓰려면 python tool/pokeapi_data.py <폴더>)
# 다트 상수로 두는 까닭: assets/ 가 바뀌면 패치가 아니라 새 APK 가 된다 (AGENTS.md 릴리스와 패치).
import csv, io, json, os, sys, urllib.request

CSV = 'https://raw.githubusercontent.com/PokeAPI/pokeapi/master/data/v2/csv/{}.csv'
TREE = 'https://api.github.com/repos/PokeAPI/sprites/git/trees/{}?recursive=1'
SPRITES = 'https://api.github.com/repos/PokeAPI/sprites/contents/sprites'
OUT = os.path.join(os.path.dirname(__file__), '..', 'lib', 'data', 'pokeapi_data.dart')
KO, ZH, JA, EN = '3', '12', '11', '9'

# 몬스터볼 순서 (본편 → 히스이)
BALLS = ['poke', 'great', 'ultra', 'master', 'safari', 'fast', 'level', 'lure', 'heavy', 'love', 'friend', 'moon',
         'sport', 'net', 'dive', 'nest', 'repeat', 'timer', 'luxury', 'premier', 'dusk', 'heal', 'quick', 'cherish',
         'dream', 'beast', 'park', 'strange', 'lapoke', 'lagreat', 'laultra', 'laheavy', 'laleaden', 'lagigaton',
         'lafeather', 'lawing', 'lajet', 'laorigin']
# 히스이 볼은 게임 이름이 본편과 같아 지역을 붙인다 (같은 이름 칸이 둘 보이지 않게)
HISUI = {'lapoke', 'lagreat', 'laultra', 'laheavy'}
SWEETS = ['strawberry', 'love', 'berry', 'clover', 'flower', 'star', 'ribbon']

cache = sys.argv[1] if len(sys.argv) > 1 else None


def get(url, name):
    if cache and os.path.exists(os.path.join(cache, name)):
        return open(os.path.join(cache, name), encoding='utf-8').read()
    req = urllib.request.Request(url, headers={'User-Agent': 'hobby-atlas-tool'})
    return urllib.request.urlopen(req, timeout=60).read().decode('utf-8')


def table(name):
    return list(csv.DictReader(io.StringIO(get(CSV.format(name), name + '.csv'))))


def tree(sub):
    """sprites/<sub> 아래 파일 경로 (contents API 는 한 폴더에 1000개까지라 트리 API)"""
    dirs = {d['name']: d['sha'] for d in json.loads(get(SPRITES, 'sprites.json'))}
    t = json.loads(get(TREE.format(dirs[sub]), sub + '.json'))
    assert not t['truncated'], sub
    return [e['path'] for e in t['tree'] if e['type'] == 'blob']


def q(s):
    return json.dumps(s, ensure_ascii=False).replace('$', '\\$')


def main():
    names = {}
    for r in table('pokemon_species_names'):
        names.setdefault(int(r['pokemon_species_id']), {})[r['local_language_id']] = r['name']
    count = max(names)
    assert count >= 1025 and all(i in names for i in range(1, count + 1))

    items = {r['identifier']: r for r in table('items')}
    item_names = {}
    for r in table('item_names'):
        item_names.setdefault(r['item_id'], {})[r['local_language_id']] = r['name']
    files = {p[:-4] for p in tree('items') if '/' not in p and p.endswith('.png')}

    def item(ident, region=None):
        n = item_names.get(items[ident]['id'], {}) if ident in items else {}
        ko, zh = n.get(KO, ''), n.get(ZH, '') or n.get('4', '')
        if not ko or ident not in files:
            return None
        if region:
            ko, zh = f'{ko}(히스이)', f'{zh}（洗翠）'
        return f'({q(ident)}, {q(ko)}, {q(zh)})'

    def by_cat(cat, keep=lambda i: True):
        return [i for i, r in items.items() if r['category_id'] == cat and keep(i)]

    groups = {
        'pokeBalls': [item(f'{b}-ball', b in HISUI) for b in BALLS],
        'pokeSweets': [item(f'{s}-sweet') for s in SWEETS],
        'pokeBerries': [item(i) for i in sorted(items, key=lambda i: int(items[i]['id'])) if i.endswith('-berry')],
        'pokeStones': [item(i) for i in by_cat('10', lambda i: i.endswith('-stone'))],
        'pokeCandies': [item(i) for i in ['rare-candy', 'exp-candy-xs', 'exp-candy-s', 'exp-candy-m', 'exp-candy-l',
                                           'exp-candy-xl'] + by_cat('47')],
        'pokeMegaStones': [item(i) for i in by_cat('44')],
    }
    badges = sorted(int(p[:-4]) for p in tree('badges') if p.endswith('.png') and p[:-4].isdigit())
    ribbons = sorted(p.split('/')[1][:-4] for p in tree('ribbons') if p.startswith('generation-ix/') and p.endswith('.png'))
    marks = sorted(p.split('/')[1][:-4] for p in tree('marks') if p.startswith('generation-ix/') and p.endswith('.png'))

    def joined(lang):
        col = [names[i].get(lang, '') for i in range(1, count + 1)]
        assert all('|' not in s for s in col)
        return q('|'.join(col))

    out = [
        '// PokeAPI 에서 만든 표 — tool/pokeapi_data.py 가 쓴다. 손으로 고치지 않는다.',
        '// 포켓몬 이름(도감 번호 순, | 로 나눔) · 하트 모양에 쓰는 아이템 (파일 이름, 한국어, 간체 — 게임 공식 이름) ·',
        '// 배지 번호 · 리본 · 증표 파일 이름 (sprites/ribbons · marks/generation-ix).',
        '',
        f'const pokemonCount = {count};',
        '',
        f'const pokemonNamesKo = {joined(KO)};',
        f'const pokemonNamesZh = {joined(ZH)};',
        f'const pokemonNamesJa = {joined(JA)};',
        f'const pokemonNamesEn = {joined(EN)};',
        '',
    ]
    for name, rows in groups.items():
        rows = [r for r in rows if r]
        out.append(f'const {name} = <(String, String, String)>[')
        out += [f'  {r},' for r in rows]
        out += ['];', '']
    out.append(f'const pokeBadges = <int>[{", ".join(map(str, badges))}];')
    out.append('')
    out.append('const pokeRibbons = <String>[' + ', '.join(q(r) for r in ribbons) + '];')
    out.append('')
    out.append('const pokeMarks = <String>[' + ', '.join(q(m) for m in marks) + '];')
    with open(OUT, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(out) + '\n')
    print(count, {k: len([r for r in v if r]) for k, v in groups.items()}, len(badges), len(ribbons), len(marks))


if __name__ == '__main__':
    main()
