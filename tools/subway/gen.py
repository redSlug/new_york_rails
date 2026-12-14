import os, sys, math, collections
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from graph import load, km, strip_express, TRUNK

KEEP = {frozenset(['Bergen St', 'Jay St-MetroTech']), frozenset(['Queens Plaza', '59 St/Lexington Av/59 St/Lexington Av/63 St'])}

def build(d, cx_name='Canal St', mag_c=2.6, unit=None):
    stops, members, edges, node_routes = load(d)
    name = lambda c: '/'.join(sorted(set(stops[m][0] for m in members[c])))
    pos = {c: km(stops, members, c) for c in members}
    adj, removed = strip_express(pos, edges)
    for a, b in removed:
        if frozenset([name(a), name(b)]) in KEEP:
            adj[a].add(b); adj[b].add(a)
    return stops, members, edges, node_routes, pos, adj, name

KX, MX, KY, MY = 4.0, 2.0, 0.8, 2.6
def project(pos, members, stops, name):
    # rotate so Manhattan (South Ferry -> Inwood) runs left to right
    by = {}
    for c in members:
        for m in members[c]: by[stops[m][0]] = c
    sf, inw = pos[by['South Ferry']], pos[by['Inwood-207 St']]
    ang = math.atan2(inw[1]-sf[1], inw[0]-sf[0])
    ca, sa = math.cos(-ang), math.sin(-ang)
    center = pos[by['14 St-Union Sq']]
    out = {}
    for c, p in pos.items():
        x, y = p[0]-center[0], p[1]-center[1]
        x, y = x*ca - y*sa, x*sa + y*ca
        def fish(v, k, m):
            return math.copysign(math.log(1 + abs(v) / k) * k * m, v)
        out[c] = (fish(x, KX, MX), -fish(y, KY, MY))
    return out
