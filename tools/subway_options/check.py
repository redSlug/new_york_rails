import sys, math, itertools, collections
sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from design import OPTIONS
from PIL import Image, ImageDraw
COL = dict(red='#d32f2f', blue='#1e88e5', green='#43a047', yellow='#fdd835', orange='#ff6319', purple='#b933ad', gray='#9e9e9e')
def routes(o):
    out, seen = [], set()
    for c, ln in o['lines']:
        for a, b in zip(ln, ln[1:]):
            k = frozenset((a, b))
            assert k not in seen, ('dup', a, b); seen.add(k)
            d = math.dist(o['stops'][a], o['stops'][b])
            out.append(dict(a=a, b=b, color=c, length=max(1, min(6, round(d / o['unit'])))))
    return out
def segx(p1, p2, p3, p4):
    def o(a, b, c): return (b[0]-a[0])*(c[1]-a[1]) - (b[1]-a[1])*(c[0]-a[0])
    return o(p1,p2,p3)*o(p1,p2,p4) < 0 and o(p3,p4,p1)*o(p3,p4,p2) < 0
def dseg(p, a, b):
    ax, ay = a; bx, by = b; px, py = p
    t = max(0, min(1, ((px-ax)*(bx-ax)+(py-ay)*(by-ay)) / ((bx-ax)**2+(by-ay)**2)))
    return math.dist(p, (ax+t*(bx-ax), ay+t*(by-ay)))
for k, o in OPTIONS.items():
    S = o['stops']; R = routes(o)
    used = {r['a'] for r in R} | {r['b'] for r in R}
    probs = [s for s in S if s not in used]
    for r1, r2 in itertools.combinations(R, 2):
        if {r1['a'], r1['b']} & {r2['a'], r2['b']}: continue
        if segx(S[r1['a']], S[r1['b']], S[r2['a']], S[r2['b']]): probs.append(('cross', r1['a'], r1['b'], r2['a'], r2['b']))
    for r in R:
        for s in S:
            if s in (r['a'], r['b']): continue
            if dseg(S[s], S[r['a']], S[r['b']]) < 30: probs.append(('near', s, r['a'], r['b']))
    mind = min(math.dist(S[a], S[b]) for a, b in itertools.combinations(S, 2))
    cc = collections.Counter(r['color'] for r in R); ln = collections.Counter(r['length'] for r in R)
    tot = collections.Counter()
    for r in R: tot[r['color']] += r['length']
    print(k, len(S), 'stops', len(R), 'routes', sum(r['length'] for r in R), 'trains; min spacing', round(mind), dict(cc), 'trains/color', dict(tot), 'lengths', sorted(ln.items()))
    for pr in probs: print('  PROBLEM', pr)
    xs = [v[0] for v in S.values()]; ys = [v[1] for v in S.values()]
    W, H = max(xs)+120, max(ys)+80
    im = Image.new('RGB', (int(W), int(H)), '#f3efe6'); d = ImageDraw.Draw(im)
    for r in R: d.line([S[r['a']], S[r['b']]], fill=COL[r['color']], width=12)
    for r in R:
        a, b = S[r['a']], S[r['b']]
        d.text(((a[0]+b[0])/2, (a[1]+b[1])/2), str(r['length']), fill='black')
    for s, (x, y) in S.items():
        d.ellipse([x-9, y-9, x+9, y+9], fill='white', outline='black', width=3); d.text((x+10, y-22), s, fill='black')
    im.save(f'/tmp/prev_{k}.png')
