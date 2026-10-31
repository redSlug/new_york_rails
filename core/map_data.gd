class_name MapData
extends RefCounted

# A schematic map in the spirit of the subway diagram: neighborhoods sit on a loose grid inside a
# rectangle. Manhattan runs down the left edge, the Bronx along the top, Queens on the right,
# Brooklyn along the bottom, Staten Island bottom-left.
const CITIES := {
	"Upper West Side": Vector2(80, 70),
	"Washington Heights": Vector2(270, 70),
	"Riverdale": Vector2(460, 70),
	"Fordham": Vector2(650, 70),
	"Pelham Bay": Vector2(840, 70),
	"Flushing": Vector2(1150, 70),
	"Midtown": Vector2(80, 210),
	"Harlem": Vector2(270, 210),
	"Astoria": Vector2(460, 210),
	"Hunts Point": Vector2(650, 210),
	"Jackson Heights": Vector2(840, 210),
	"Forest Hills": Vector2(1020, 210),
	"Chelsea": Vector2(80, 350),
	"Long Island City": Vector2(270, 350),
	"Williamsburg": Vector2(460, 350),
	"Bushwick": Vector2(650, 350),
	"Jamaica": Vector2(1150, 350),
	"Financial District": Vector2(80, 490),
	"Sunset Park": Vector2(270, 490),
	"Park Slope": Vector2(460, 490),
	"Crown Heights": Vector2(650, 490),
	"East New York": Vector2(840, 490),
	"Canarsie": Vector2(1020, 490),
	"St. George": Vector2(80, 630),
	"New Dorp": Vector2(270, 630),
	"Coney Island": Vector2(460, 630),
	"Prospect Lefferts Gardens": Vector2(650, 630),
	"Sheepshead Bay": Vector2(840, 630),
	"Far Rockaway": Vector2(1150, 630),
}

const BOROUGH_OF := {
	"Upper West Side": "Manhattan", "Washington Heights": "Manhattan", "Midtown": "Manhattan",
	"Harlem": "Manhattan", "Chelsea": "Manhattan", "Financial District": "Manhattan",
	"Riverdale": "Bronx", "Fordham": "Bronx", "Pelham Bay": "Bronx", "Hunts Point": "Bronx",
	"Astoria": "Queens", "Long Island City": "Queens", "Jackson Heights": "Queens",
	"Forest Hills": "Queens", "Flushing": "Queens", "Jamaica": "Queens", "Far Rockaway": "Queens",
	"Williamsburg": "Brooklyn", "Bushwick": "Brooklyn", "Sunset Park": "Brooklyn",
	"Park Slope": "Brooklyn", "Crown Heights": "Brooklyn", "East New York": "Brooklyn",
	"Canarsie": "Brooklyn", "Prospect Lefferts Gardens": "Brooklyn", "Sheepshead Bay": "Brooklyn",
	"Coney Island": "Brooklyn", "St. George": "Staten Island", "New Dorp": "Staten Island",
}

# Routes are generated: neighbors are linked shortest-first, never crossing or
# running alongside another route, and fanning out from each city.
const MAX_EDGE := 300.0
const NEAR_CITY := 15.0  # a route may not pass this close to a third neighborhood
const MIN_GAP := 20.0  # minimum space between routes that don't share a city
const MIN_ANGLE := 0.6  # radians between routes leaving the same city
const ROUTE_COLORS := ["red", "blue", "gray", "green", "yellow", "black", "white"]  # gray = any color

# Point values come from the shortest path; tickets that are too short or too long are skipped.
const TICKETS := [
	["Riverdale", "Coney Island"], ["Riverdale", "Sunset Park"],
	["Pelham Bay", "Sheepshead Bay"], ["Pelham Bay", "Financial District"],
	["Washington Heights", "Far Rockaway"], ["Midtown", "Far Rockaway"],
	["Harlem", "Jamaica"], ["Astoria", "Prospect Lefferts Gardens"],
	["Fordham", "Williamsburg"], ["Hunts Point", "Park Slope"],
	["Flushing", "Park Slope"], ["Jackson Heights", "Coney Island"],
	["Riverdale", "Jamaica"], ["Financial District", "Jamaica"],
	["St. George", "Flushing"], ["New Dorp", "Midtown"], ["New Dorp", "Pelham Bay"],
	["Washington Heights", "Crown Heights"], ["Astoria", "Canarsie"],
	["Bushwick", "Pelham Bay"], ["Harlem", "East New York"],
	["Financial District", "Hunts Point"], ["St. George", "Astoria"],
	["Fordham", "Far Rockaway"], ["Upper West Side", "Canarsie"],
	["Chelsea", "Fordham"], ["Chelsea", "Far Rockaway"],
	["Long Island City", "Sunset Park"], ["Crown Heights", "Flushing"],
	["Prospect Lefferts Gardens", "Hunts Point"], ["Park Slope", "Riverdale"],
	["Chelsea", "Sheepshead Bay"], ["Coney Island", "Upper West Side"],
	["New Dorp", "Harlem"], ["Williamsburg", "Pelham Bay"],
]

const COLORS := ["red", "blue", "green", "yellow", "black", "white"]
const ROUTE_POINTS := {1: 1, 2: 2, 3: 4, 4: 7, 5: 10, 6: 15}

static var ROUTES: Array = _build_routes()


static func _build_routes() -> Array:
	var names: Array = CITIES.keys()
	var cand := []
	for i in names.size():
		for j in range(i + 1, names.size()):
			var d: float = CITIES[names[i]].distance_to(CITIES[names[j]])
			if d <= MAX_EDGE:
				cand.append([d, names[i], names[j]])
	cand.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] + x[2] < y[1] + y[2]))
	var edges := []
	for c in cand:
		if _edge_ok(c[1], c[2], edges):
			edges.append([c[1], c[2]])
	_join_components(names, edges)
	var out := []
	for i in edges.size():
		var e: Array = edges[i]
		var d: float = CITIES[e[0]].distance_to(CITIES[e[1]])
		out.append({
			"a": e[0], "b": e[1],
			"length": clampi(roundi((d - 15.0) / 65.0), 1, 5),
			"color": ROUTE_COLORS[i % ROUTE_COLORS.size()],
		})
	return out


static func _edge_ok(a: String, b: String, edges: Array) -> bool:
	var pa: Vector2 = CITIES[a]
	var pb: Vector2 = CITIES[b]
	for k in CITIES:
		if k == a or k == b:
			continue
		if Geometry2D.get_closest_point_to_segment(CITIES[k], pa, pb).distance_to(CITIES[k]) < NEAR_CITY:
			return false
	for e in edges:
		var qa: Vector2 = CITIES[e[0]]
		var qb: Vector2 = CITIES[e[1]]
		var shared := ""
		if e[0] == a or e[0] == b:
			shared = e[0]
		elif e[1] == a or e[1] == b:
			shared = e[1]
		if shared != "":
			var sp: Vector2 = CITIES[shared]
			var d1: Vector2 = (pb if shared == a else pa) - sp
			var d2: Vector2 = (qb if shared == e[0] else qa) - sp
			if absf(d1.angle_to(d2)) < MIN_ANGLE:
				return false
			continue
		if Geometry2D.segment_intersects_segment(pa, pb, qa, qb) != null:
			return false
		if segment_gap(pa, pb, qa, qb) < MIN_GAP:
			return false
	return true


# Smallest distance between two non-crossing segments.
static func segment_gap(p1: Vector2, p2: Vector2, q1: Vector2, q2: Vector2) -> float:
	return minf(
		minf(Geometry2D.get_closest_point_to_segment(p1, q1, q2).distance_to(p1),
			Geometry2D.get_closest_point_to_segment(p2, q1, q2).distance_to(p2)),
		minf(Geometry2D.get_closest_point_to_segment(q1, p1, p2).distance_to(q1),
			Geometry2D.get_closest_point_to_segment(q2, p1, p2).distance_to(q2)))


# Links any isolated groups (e.g. Staten Island) with their shortest connection.
static func _join_components(names: Array, edges: Array) -> void:
	while true:
		var comp := {}
		var n := 0
		for s in names:
			if comp.has(s):
				continue
			comp[s] = n
			var stack := [s]
			while not stack.is_empty():
				var u = stack.pop_back()
				for e in edges:
					var v = ""
					if e[0] == u:
						v = e[1]
					elif e[1] == u:
						v = e[0]
					else:
						continue
					if not comp.has(v):
						comp[v] = n
						stack.append(v)
			n += 1
		if n == 1:
			return
		var best := INF
		var pair := []
		for a in names:
			for b in names:
				if comp[a] < comp[b]:
					var d: float = CITIES[a].distance_to(CITIES[b])
					if d < best:
						best = d
						pair = [a, b]
		edges.append(pair)
