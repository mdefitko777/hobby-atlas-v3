"""기말 시연판의 메자스타 예시 기록 만들기 → lib/data/class_demo_seed.dart 의 _plays.

쓰는 법: python tool/class_demo_plays.py <Gunpula 저장소>/data/atlas/mezastar-intl.json > plays.json
태그는 한국판 실제 태그 id · 등급, 판 · 가게 · 볼 · 잡은 것은 정해진 씨앗으로 만든 예시다 (실제로 한 판이 아니다).
"""
import datetime
import json
import random
import sys

random.seed(1223)
d = json.load(open(sys.argv[1], encoding='utf-8'))
tags = []
for t in d['tags']:
    if t.get('kind') != 'standard':
        continue
    kr = [p for p in t.get('printings', []) if p.get('region') == 'KR' and p.get('img_front')]
    if kr and t.get('grade'):
        tags.append((kr[0]['id'], t['grade'], t['names'].get('ko')))
by = {g: [x for x in tags if x[1] == g] for g in range(1, 7)}
stores = ['이마트 명일점', '이마트 천호점', 'GS더프레시 고덕그라시움']
balls = ['monster', 'monster', 'monster', 'great', 'great', 'ultra', 'master']
plays = []
start = datetime.datetime(2026, 11, 8, 15, 0)
days = sorted(random.sample(range(0, 45), 26))
favs = [random.choice(by[6]), random.choice(by[5]), random.choice(by[5])]
for i, dd in enumerate(days):
    at = start + datetime.timedelta(days=dd, hours=random.randint(0, 5), minutes=random.randint(0, 59))
    n = random.choice([1, 2, 3, 3, 3])
    foes = []
    for k in range(n):
        g = random.choices([6, 5, 4, 3, 2], [2, 5, 6, 5, 3])[0] if k == 0 else random.choice([2, 3, 4])
        foes.append(random.choice(by[g]))
    if random.random() < 0.35:
        foes[0] = random.choice(favs)
    ball = random.choice(balls)
    rate = {'monster': .45, 'great': .6, 'ultra': .75, 'master': .95}[ball]
    catches = []
    for f in foes:
        r = rate - (0.12 if f[1] >= 5 else 0)
        if random.random() < r:
            catches.append({'tag': f[0], 'grade': f[1], 'bought': False})
    target = foes[0]
    if catches:
        best = max(catches, key=lambda c: c['grade'])
        best['bought'] = True
        if random.random() < 0.25 and len(catches) > 1:
            other = [c for c in catches if c is not best][0]
            other['bought'] = True
    for c in catches:
        if not c['bought']:
            del c['bought']
    bought = sum(1 for c in catches if c.get('bought'))
    cap = {'price': 1500 * bought, 'target': target[0], 'target_grade': target[1], 'ball': ball,
           'caught': any(c['tag'] == target[0] for c in catches), 'catches': catches}
    if bought and random.random() < 0.2:
        g = random.choice(by[random.choice([3, 4, 5])])
        gave = [c for c in catches if c.get('bought')][0]
        cap['trade'] = {'gave': gave['tag'], 'gave_grade': gave['grade'], 'got': g[0], 'got_grade': g[1]}
    plays.append({'id': 'demo-%02d' % (i + 1), 'at': at.isoformat(), 'store': random.choice(stores),
                  'start_price': 1500, 'foes': [f[0] for f in foes], 'foe_grades': [f[1] for f in foes],
                  'captures': [cap]})
json.dump(plays, sys.stdout, ensure_ascii=False, indent=1)
