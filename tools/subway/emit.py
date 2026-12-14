import os, sys, pickle, collections, math, heapq
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from gen import build, TRUNK
stops, members, edges, node_routes, pos, adj, name = build(sys.argv[1])
P0, P = pickle.load(open(sys.argv[2], 'rb'))
UNIT = float(sys.argv[3]) if len(sys.argv) > 3 else 40.0

CARD = {'blue':'blue','orange':'orange','yellow':'yellow','red':'red','green':'green','purple':'purple'}
PREF = {  # display names for multi-station complexes
 'World Trade Center': 'World Trade Center', 'Lexington Av/59 St': 'Lexington Av/59 St', 'Broadway-Lafayette St': 'Broadway-Lafayette St',
 'Jackson Hts-Roosevelt Av': 'Jackson Hts-Roosevelt Av', '42 St-Bryant Pk': '42 St-Bryant Pk', 'Brooklyn Bridge-City Hall': 'Brooklyn Bridge-City Hall',
 'Lexington Av/53 St': 'Lexington Av/53 St', 'Borough Hall': 'Borough Hall', 'Franklin Av-Medgar Evers College': 'Franklin Av-Medgar Evers College',
 'Times Sq-42 St': 'Times Sq-42 St', 'Court Sq': 'Court Sq', 'Livonia Av': 'Livonia Av', 'New Utrecht Av': 'New Utrecht Av', 'Lorimer St': 'Lorimer St',
}
def cname(c):
    ns = [stops[m][0] for m in members[c]]
    for n in ns:
        if n in PREF: return PREF[n]
    if set(ns) == {'14 St', '6 Av'}: return '14 St-6 Av'
    if set(ns) == {'14 St', '8 Av'}: return '14 St-8 Av'
    return collections.Counter(ns).most_common(1)[0][0]

ROUTE_ORDER = ['1','2','3','4','5','6','7','A','B','C','D','E','F','G','J','L','M','N','Q','R','W','Z','S','SIR']
def bullets(rs):
    out = set()
    for r in rs:
        r = {'FX':'F','6X':'6','7X':'7','GS':'S','FS':'S','H':'S','SI':'SIR'}.get(r, r)
        out.add(r)
    return ' '.join(sorted(out, key=lambda x: ROUTE_ORDER.index(x)))

def ekey(a, b): return tuple(sorted((a, b)))
def services(a, b): return edges.get(ekey(a, b), set())

hubs = {c for c in adj if len(adj[c]) != 2}
# chains between hubs
chains = []; used = set()
for h in hubs:
    for n in adj[h]:
        if ekey(h, n) in used: continue
        chain = [h, n]; used.add(ekey(h, n))
        while chain[-1] not in hubs:
            nxt = [m for m in adj[chain[-1]] if m != chain[-2]][0]
            used.add(ekey(chain[-1], nxt)); chain.append(nxt)
        chains.append(chain)
# split long chains
def arclen(ch): return sum(math.dist(P[a], P[b]) for a, b in zip(ch, ch[1:]))
pieces = []
for ch in chains:
    L = arclen(ch)
    k = max(1, math.ceil(L / (6.4 * UNIT)))
    if k == 1:
        pieces.append(ch); continue
    cum = [0.0]
    for a, b in zip(ch, ch[1:]): cum.append(cum[-1] + math.dist(P[a], P[b]))
    cuts = [0]
    for j in range(1, k):
        target = L * j / k
        i = min(range(1, len(ch) - 1), key=lambda i: abs(cum[i] - target))
        if i > cuts[-1]: cuts.append(i)
    cuts.append(len(ch) - 1)
    for s, e in zip(cuts, cuts[1:]):
        pieces.append(ch[s:e+1])
nodes = set()
for p in pieces: nodes.add(p[0]); nodes.add(p[-1])

# unique names for game stops
nm = {c: cname(c) for c in members}
dup = collections.Counter(nm[c] for c in nodes)
gname = {}
for c in nodes:
    n = nm[c]
    if dup[n] > 1:
        n = '%s (%s)' % (n, bullets(node_routes[c]))
    gname[c] = n
assert len(set(gname.values())) == len(nodes), collections.Counter(gname.values()).most_common(3)

routes = []
for p in pieces:
    trunks = collections.Counter()
    svc = set()
    for a, b in zip(p, p[1:]):
        s = services(a, b); svc |= s
        for t in {TRUNK[r] for r in s}: trunks[t] += 1
    top = [t for t, _ in trunks.most_common()]
    color = 'gray'
    if top and top[0] in CARD:
        color = [CARD[t] for t in top if t in CARD]
    L = arclen(p)
    length = max(1, min(6, round(L / UNIT)))
    routes.append({'a': gname[p[0]], 'b': gname[p[-1]], 'length': length, 'color': color, 'lines': bullets(svc),
                   'path': [P[c] for c in p], 'stops': [nm[c] for c in p[1:-1]], 'ids': p})
# Staten Island Ferry: St George <-> South Ferry / Whitehall
sg = [c for c in nodes if nm[c] == 'St George'][0]
sf = [c for c in nodes if 'South Ferry' in name(c) or 'Whitehall' in name(c)]
sf = min(sf, key=lambda c: math.dist(P[c], P[sg]))
routes.append({'a': gname[sg], 'b': gname[sf], 'length': max(1, min(6, round(math.dist(P[sg], P[sf]) / UNIT))), 'color': 'gray',
               'lines': 'Ferry', 'path': [P[sg], P[sf]], 'stops': [], 'ids': [sg, sf], 'ferry': True})

used = collections.Counter()
for r in sorted(routes, key=lambda r: -r['length']):
    if isinstance(r['color'], list):
        c = min(r['color'], key=lambda c: (used[c], r['color'].index(c)))
        r['color'] = c
    used[r['color']] += r['length']
pickle.dump(dict(routes=routes, gname=gname, nodes=nodes, nm=nm, node_routes=node_routes, hubs=hubs), open(sys.argv[4], 'wb'))
print('stations(complexes)', len(members), 'game stops', len(nodes), 'routes', len(routes), 'total trains', sum(r['length'] for r in routes))
print('colors', collections.Counter(r['color'] for r in routes), {c: sum(r['length'] for r in routes if r['color'] == c) for c in set(r['color'] for r in routes)})
print('lengths', sorted(collections.Counter(r['length'] for r in routes).items()))
pairs = collections.Counter(tuple(sorted((r['a'], r['b']))) for r in routes)
print('parallel pairs', [p for p, n in pairs.items() if n > 1])
print('loops', [ (r['a']) for r in routes if r['a'] == r['b']])
