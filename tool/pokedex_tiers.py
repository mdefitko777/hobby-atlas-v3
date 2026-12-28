"""포켓몬 도감 배틀 › 등급 — Smogon(Pokémon Showdown) 싱글 · 더블 · 내셔널 도감 등급을 pokedex.json 에 넣는다.

출처: smogon/pokemon-showdown data/formats-data.ts (MIT). 기본 모습(이름 그대로)만.
사용: python tool/pokedex_tiers.py <formats-data.ts> <pokedex.json>   (파일을 고쳐 씀)
"""
import json, re, sys, unicodedata

src, out = sys.argv[1], sys.argv[2]
text = open(src, encoding='utf-8').read()
tiers = {}
for m in re.finditer(r'^\t(\w+): \{(.*?)^\t\},', text, re.S | re.M):
    body = m.group(2)
    t = {k: v for k, v in re.findall(r'(\w+): "([^"]*)"', body)}
    tiers[m.group(1)] = t
dex = json.load(open(out, encoding='utf-8'))
hit = 0
for x in dex:
    en = x['name']['en'].replace('♀', 'f').replace('♂', 'm')  # 니드런♀ → nidoranf
    en = unicodedata.normalize('NFKD', en).encode('ascii', 'ignore').decode()  # Flabébé → flabebe
    key = re.sub(r'[^a-z0-9]', '', en.lower())
    t = tiers.get(key)
    x.pop('tier', None)
    if not t:
        continue
    v = {}
    if t.get('tier') and t['tier'] != 'Illegal':
        v['s'] = t['tier']
    if t.get('doublesTier'):
        v['d'] = t['doublesTier']
    if t.get('natDexTier') and t['natDexTier'] != 'Illegal':
        v['n'] = t['natDexTier']
    if v:
        x['tier'] = v
        hit += 1
json.dump(dex, open(out, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print('등급', hit, '/', len(dex))
