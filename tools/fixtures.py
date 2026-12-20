# iOSのテスト用に、Transitousの応答を1回ずつ保存する。個人の生活に関係しない駅だけを使う。
import json
import os
import urllib.parse
import urllib.request

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../ios/Tests')
UA = 'band-transit/0.1 (+https://github.com/wachgit/band-transit)'


def get(path, **q):
    u = f'https://api.transitous.org/api/{path}?' + urllib.parse.urlencode(q)
    return json.load(urllib.request.urlopen(urllib.request.Request(u, headers={'User-Agent': UA}), timeout=40))


def put(name, d):
    with open(os.path.join(OUT, name), 'w') as f:
        json.dump(d, f, ensure_ascii=False)


plan = get('v5/plan', fromPlace='jp-tokyo-rail_Shibuya', toPlace='jp-tokyo-rail_Yokohama',
           time='2026-12-21T09:00:00Z', numItineraries=6, language='ja')
for i in plan['itineraries']:
    for leg in i['legs']:
        for k in ('legGeometry', 'steps', 'intermediateStops', 'alerts'):
            leg.pop(k, None)
put('plan.json', {'itineraries': plan['itineraries']})
put('geocode.json', get('v1/geocode', text='横浜', language='ja', type='STOP'))
near = get('v1/reverse-geocode', place='35.6812,139.7671', language='ja', type='STOP')
print('東京駅の近く:', [(x['name'], x['id'], x.get('modes')) for x in near][:8])
