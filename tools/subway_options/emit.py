import sys, math, heapq, random, collections, itertools
sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from design import OPTIONS
from check import routes
TRAINS = {'a': {2: 38, 3: 34, 4: 30, 5: 27}, 'b': {2: 34, 3: 30, 4: 26, 5: 23}, 'c': {2: 38, 3: 34, 4: 30, 5: 27}}
MAXC = {'a': 14, 'b': 13, 'c': 14}
NTICK = {'a': 44, 'b': 34, 'c': 40}
def v(p): return 'Vector2(%d, %d)' % (round(p[0]), round(p[1]))
L = ['extends RefCounted', '',
     '# Three smaller boards that hint at the subway: a fraction of the real stations, with made-up line colors.',
     '# Generated from a design script (see docs); positions are diagrammatic.', '']
for k, o in OPTIONS.items():
    S, R = o['stops'], routes(o)
    adj = collections.defaultdict(list)
    for r in R:
        adj[r['a']].append((r['b'], r['length'])); adj[r['b']].append((r['a'], r['length']))
    def dist(a):
        d = {a: 0}; h = [(0, a)]
        while h:
            c, u = heapq.heappop(h)
            if c > d[u]: continue
            for w, l in adj[u]:
                if c + l < d.get(w, 1e9): d[w] = c + l; heapq.heappush(h, (c + l, w))
        return d
    cands = []
    for a, b in itertools.combinations(sorted(S), 2):
        c = dist(a)[b]
        if 6 <= c <= MAXC[k]: cands.append((a, b, c))
    rng = random.Random(11); rng.shuffle(cands)
    use = collections.Counter(); bycost = collections.Counter(); pick = []
    span = MAXC[k] - 5
    cap = math.ceil(NTICK[k] / span) + 1
    for a, b, c in sorted(cands, key=lambda t: (use[t[0]] + use[t[1]])):
        pass
    for rnd in range(3):
        for a, b, c in cands:
            if len(pick) >= NTICK[k]: break
            if (a, b) in [(x, y) for x, y, _ in pick]: continue
            if use[a] >= 2 + rnd or use[b] >= 2 + rnd or bycost[c] >= cap: continue
            pick.append((a, b, c)); use[a] += 1; use[b] += 1; bycost[c] += 1
    print(k, 'tickets', len(pick), sorted(bycost.items()), 'unused', [s for s in S if not use[s]])
    K = k.upper()
    L.append('const %s_CITIES := {' % K)
    for s, p in S.items(): L.append('\t"%s": %s,' % (s, v(p)))
    L.append('}'); L.append('')
    L.append('const %s_ROUTES := [' % K)
    for r in R: L.append('\t{"a": "%s", "b": "%s", "length": %d, "color": "%s"},' % (r['a'], r['b'], r['length'], r['color']))
    L.append(']'); L.append('')
    L.append('const %s_TICKETS := [' % K)
    for a, b, c in pick: L.append('\t["%s", "%s"],' % (a, b))
    L.append(']'); L.append('')
    xs = [p[0] for p in S.values()]; ys = [p[1] for p in S.values()]
    L.append('const %s_BOUNDS := Rect2(%d, %d, %d, %d)' % (K, min(xs) - 40, min(ys) - 50, max(xs) - min(xs) + 150, max(ys) - min(ys) + 90))
    L.append('const %s_TRAINS := %s' % (K, '{' + ', '.join('%d: %d' % kv for kv in TRAINS[k].items()) + '}'))
    L.append('const %s_MAX_TICKET := %d' % (K, MAXC[k]))
    L.append('')
open('__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)), '..', '..', 'core', 'subway_options.gd')', 'w').write('\n'.join(L) + '\n')
