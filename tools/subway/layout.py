import os, sys, math, collections
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import numpy as np
from gen import build

def rotated(pos, members, stops):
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
        r = math.hypot(x, y)
        k = 4.0
        s = (math.log(1 + r / k) * k / r) if r > 0 else 1.0
        out[c] = (x * s * 60.0, -y * s * 60.0)  # map units
    return out, by

SMOOTH = 0.35
def relax(P0, adj, hubs, iters=600, dmin=13.0, dhub=40.0, gap=12.0, emin=14.0):
    nodes = list(P0)
    idx = {n: i for i, n in enumerate(nodes)}
    X0 = np.array([P0[n] for n in nodes], float)
    X = X0.copy()
    E = np.array(sorted({tuple(sorted((idx[a], idx[b]))) for a in adj for b in adj[a]}))
    L0 = np.linalg.norm(X0[E[:,0]] - X0[E[:,1]], axis=1)
    target = np.maximum(L0, emin)
    ishub = np.array([n in hubs for n in nodes])
    N = len(nodes)
    pair_min = np.where(ishub[:,None] & ishub[None,:], dhub, np.where(ishub[:,None] | ishub[None,:], (dhub+dmin)/2, dmin))
    np.fill_diagonal(pair_min, 0)
    inc = np.zeros((N, len(E)), bool)
    inc[E[:,0], np.arange(len(E))] = True
    inc[E[:,1], np.arange(len(E))] = True
    deg2 = np.array([i for i, n in enumerate(nodes) if len(adj[n]) == 2])
    nb = np.array([[idx[m] for m in adj[nodes[i]]] for i in deg2])
    for it in range(iters):
        F = np.zeros_like(X)
        D = X[:,None,:] - X[None,:,:]
        dist = np.linalg.norm(D, axis=2) + 1e-9
        over = np.clip(pair_min - dist, 0, None)
        F += (D / dist[:,:,None] * over[:,:,None]).sum(1) * 0.8
        # edge springs
        v = X[E[:,1]] - X[E[:,0]]
        l = np.linalg.norm(v, axis=1) + 1e-9
        f = ((l - target) / l)[:,None] * v * 0.3
        np.add.at(F, E[:,0], f); np.add.at(F, E[:,1], -f)
        # node vs edge clearance
        A = X[E[:,0]]; B = X[E[:,1]]; AB = B - A
        t = np.clip(((X[:,None,:] - A[None]) * AB[None]).sum(2) / (AB*AB).sum(1)[None], 0, 1)
        Q = A[None] + t[:,:,None] * AB[None]
        dv = X[:,None,:] - Q
        dd = np.linalg.norm(dv, axis=2) + 1e-9
        g = np.where(ishub[:,None], gap * 1.6, gap)
        push = np.where(inc, 0, np.clip(g - dd, 0, None))
        pf = dv / dd[:,:,None] * push[:,:,None]
        F += pf.sum(1) * 0.5
        back = pf * 0.25
        np.add.at(F, E[:,0], -(back * (1 - t)[:,:,None]).sum(0))
        np.add.at(F, E[:,1], -(back * t[:,:,None]).sum(0))
        F += (X0 - X) * 0.01
        F[deg2] += ((X[nb[:,0]] + X[nb[:,1]]) / 2.0 - X[deg2]) * SMOOTH
        X += np.clip(F, -6, 6)
    for it in range(300):  # final pass: only keep stations apart
        D = X[:,None,:] - X[None,:,:]
        dist = np.linalg.norm(D, axis=2) + 1e-9
        over = np.clip(pair_min - dist, 0, None)
        if over.max() < 0.5 and it > 100: break
        F = (D / dist[:,:,None] * over[:,:,None]).sum(1) * 0.5
        if it < 100:
            F[deg2] += ((X[nb[:,0]] + X[nb[:,1]]) / 2.0 - X[deg2]) * 0.04
            F += (X0 - X) * 0.01
        X += np.clip(F, -3, 3)
    return {n: (float(X[i,0]), float(X[i,1])) for n, i in idx.items()}

if __name__ == '__main__':
    stops, members, edges, node_routes, pos, adj, name = build(sys.argv[1])
    P0, by = rotated(pos, members, stops)
    hubs = {c for c in adj if len(adj[c]) != 2}
    import time; t = time.time()
    P = relax(P0, adj, hubs, iters=1500)
    print('relax', time.time() - t)
    import pickle; pickle.dump((P0, P), open(sys.argv[2], 'wb'))
