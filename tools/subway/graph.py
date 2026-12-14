import csv, sys, collections, math

TRUNK = {'A':'blue','C':'blue','E':'blue','B':'orange','D':'orange','F':'orange','FX':'orange','M':'orange',
 'N':'yellow','Q':'yellow','R':'yellow','W':'yellow','1':'red','2':'red','3':'red','4':'green','5':'green','6':'green','6X':'green',
 '7':'purple','7X':'purple','G':'lime','J':'brown','Z':'brown','L':'grayL','GS':'shuttle','FS':'shuttle','H':'shuttle','SI':'sir'}

def load(d):
    stops = {}; parent = {}
    for r in csv.DictReader(open(d+'/stops.txt')):
        if r['location_type'] == '1':
            stops[r['stop_id']] = (r['stop_name'], float(r['stop_lat']), float(r['stop_lon']))
        else:
            parent[r['stop_id']] = r['parent_station']
    uf = {s: s for s in stops}
    def find(x):
        while uf[x] != x:
            uf[x] = uf[uf[x]]; x = uf[x]
        return x
    for r in csv.DictReader(open(d+'/transfers.txt')):
        a, b = r['from_stop_id'], r['to_stop_id']
        if a != b and a in stops and b in stops:
            uf[find(a)] = find(b)
    members = collections.defaultdict(list)
    for s in stops: members[find(s)].append(s)
    trip_route = {}
    for r in csv.DictReader(open(d+'/trips.txt')):
        trip_route[r['trip_id']] = r['route_id']
    seqs = collections.defaultdict(list)
    for r in csv.DictReader(open(d+'/stop_times.txt')):
        seqs[r['trip_id']].append((int(r['stop_sequence']), r['stop_id']))
    edges = collections.defaultdict(set)   # (u,v) sorted -> routes
    node_routes = collections.defaultdict(set)
    seen_patterns = set()
    for t, s in seqs.items():
        s.sort()
        pat = tuple(x[1] for x in s)
        route = trip_route[t]
        key = (route, pat)
        if key in seen_patterns: continue
        seen_patterns.add(key)
        cs = [find(parent.get(x, x)) for x in pat]
        for c in cs: node_routes[c].add(route)
        for a, b in zip(cs, cs[1:]):
            if a != b:
                edges[tuple(sorted((a, b)))].add(route)
    return stops, members, edges, node_routes

def km(stops, members, c):
    lat = sum(stops[m][1] for m in members[c]) / len(members[c])
    lon = sum(stops[m][2] for m in members[c]) / len(members[c])
    return ((lon + 73.95) * 111.32 * math.cos(math.radians(40.72)), (lat - 40.72) * 110.57)

def strip_express(nodes_pos, edges):
    adj = collections.defaultdict(set)
    for (a, b) in edges: adj[a].add(b); adj[b].add(a)
    order = sorted(edges, key=lambda e: -math.dist(nodes_pos[e[0]], nodes_pos[e[1]]))
    removed = []
    for (a, b) in order:
        pa, pb = nodes_pos[a], nodes_pos[b]
        L = math.dist(pa, pb)
        def near(n):
            p = nodes_pos[n]
            dx, dy = pb[0]-pa[0], pb[1]-pa[1]
            t = ((p[0]-pa[0])*dx + (p[1]-pa[1])*dy) / (L*L)
            if t <= 0.0 or t >= 1.0: return False
            q = (pa[0]+t*dx, pa[1]+t*dy)
            return math.dist(p, q) < max(0.35, 0.25 * L)
        # BFS from a to b through near nodes, not using edge a-b
        prev = {a: None}; stack = [a]; found = False
        while stack:
            u = stack.pop()
            for v in adj[u]:
                if (u == a and v == b) or (u == b and v == a): continue
                if v in prev: continue
                if v == b: prev[v] = u; found = True; break
                if near(v):
                    prev[v] = u; stack.append(v)
            if found: break
        if found:
            # path length check
            n = b; plen = 0
            while prev[n] is not None:
                plen += math.dist(nodes_pos[n], nodes_pos[prev[n]]); n = prev[n]
            if plen < 1.5 * L + 0.5:
                adj[a].discard(b); adj[b].discard(a)
                removed.append((a, b))
    return adj, removed

if __name__ == '__main__':
    stops, members, edges, node_routes = load(sys.argv[1])
    pos = {c: km(stops, members, c) for c in members}
    adj, removed = strip_express(pos, edges)
    name = lambda c: '/'.join(sorted(set(stops[m][0] for m in members[c])))
    print('edges', len(edges), 'removed', len(removed))
    for a, b in removed[:200]: print('  -', name(a), '|', name(b), sorted(edges[tuple(sorted((a,b)))]))
    deg = collections.Counter({c: len(adj[c]) for c in members})
    print('degree hist', collections.Counter(deg.values()))
    iso = [name(c) for c in members if deg[c] == 0]
    print('isolated', iso)
