class_name MapData
extends RefCounted

const NYC := "nyc"
const MANHATTAN := "manhattan"
const STATE := "ny_state"
const BROOKLYN := "brooklyn"
const SUBWAY := "subway"
const SUBWAY_MINI := "subway_mini"
const BRONX := "bronx"
const QUEENS := "queens"
const CRITTER := "critter"
const PLANTS := "plants"
const OCEAN := "ocean"
const EXTRA_BOARDS := preload("res://core/extra_boards.gd")
const SUBWAY_BOARD := preload("res://core/subway_board.gd")
const SUBWAY_MINI_BOARD := preload("res://core/subway_mini_board.gd")
const BRONX_BOARD := preload("res://core/bronx_board.gd")
const QUEENS_BOARD := preload("res://core/queens_board.gd")
const CRITTER_BOARD := preload("res://core/critter_board.gd")
const PLANT_BOARD := preload("res://core/plant_board.gd")
const OCEAN_BOARD := preload("res://core/ocean_board.gd")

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
# The subway map's cards are the trunk-line colors: 1 2 3, 4 5 6, 7, A C E, B D F M and N Q R W.
# The G, J Z, L, shuttles, Staten Island Railway and the ferry are gray, so any one color builds them.
const SUBWAY_COLORS := ["red", "green", "purple", "blue", "orange", "yellow"]
const ROUTE_POINTS := {1: 1, 2: 2, 3: 4, 4: 7, 5: 10, 6: 15, 7: 20}  # 7 is only on the subway board

const NYC_SHORT_NAMES := {
	"Prospect Lefferts Gardens": "PLG", "Upper West Side": "UWS", "Financial District": "FIDI", "Long Island City": "LIC",
	"East New York": "ENY", "Sheepshead Bay": "Sheepshead", "Sunset Park": "Sunset Pk", "Washington Heights": "Wash. Hts.",
	"Jackson Heights": "Jackson Hts.", "Crown Heights": "Crown Hts.", "Williamsburg": "Williamsbg", "Hunts Point": "Hunts Pt", "Bushwick": "Bushwk",
}
const NYC_LABELS := {
	"MANHATTAN": Vector2(290, -30), "THE BRONX": Vector2(745, -30), "QUEENS": Vector2(1030, -30),
	"STATEN ISLAND": Vector2(175, 760), "BROOKLYN": Vector2(555, 760),
}

static var ROUTES: Array = _build_routes()
static var BOARDS := {
	SUBWAY: {
		"title": "NYC Subway", "short_title": "Subway", "description": "Every real subway station, on the real lines",
		"cities": SUBWAY_BOARD.SUBWAY_CITIES, "routes": _explicit_routes(SUBWAY_BOARD.SUBWAY_CITIES, SUBWAY_BOARD.SUBWAY_ROUTES),
		"tickets": SUBWAY_BOARD.SUBWAY_TICKETS, "short_names": SUBWAY_BOARD.SUBWAY_SHORT_NAMES,
		"major": SUBWAY_BOARD.SUBWAY_MAJOR, "colors": SUBWAY_COLORS, "max_zoom": 8.0,
		"starting_trains": {2: 54, 3: 44, 4: 39, 5: 34}, "max_ticket_cost": 16,
		"bounds": SUBWAY_BOARD.SUBWAY_BOUNDS, "labels": {}, "phone_unfriendly": true,
	},
	SUBWAY_MINI: {
		"title": "NYC Subway Mini", "short_title": "Subway Mini", "description": "29 big stops, sized for a phone",
		"cities": SUBWAY_MINI_BOARD.CITIES, "routes": _listed_routes(SUBWAY_MINI_BOARD.CITIES, SUBWAY_MINI_BOARD.ROUTES, 55.0),
		"tickets": SUBWAY_MINI_BOARD.TICKETS, "short_names": SUBWAY_MINI_BOARD.SHORT_NAMES, "colors": SUBWAY_COLORS,
		"starting_trains": {2: 46, 3: 35, 4: 30, 5: 27}, "max_ticket_cost": 14,
		"bounds": Rect2(0, 0, 1390, 720), "labels": {},
	},
	NYC: {
		"title": "New York City", "short_title": "NYC", "description": "29 neighborhoods across the five boroughs",
		"cities": CITIES, "routes": ROUTES, "tickets": TICKETS, "short_names": NYC_SHORT_NAMES,
		"bounds": Rect2(0, -90, 1230, 890), "labels": NYC_LABELS, "classic": true,
	},
	MANHATTAN: {
		"title": "Manhattan", "description": "Uptown, downtown, and crosstown connections",
		"cities": EXTRA_BOARDS.MANHATTAN_CITIES, "routes": _build_routes(EXTRA_BOARDS.MANHATTAN_CITIES, 300.0, 55.0),
		"tickets": EXTRA_BOARDS.MANHATTAN_TICKETS, "short_names": EXTRA_BOARDS.MANHATTAN_SHORT_NAMES,
		"starting_trains": {2: 46, 3: 35, 4: 30, 5: 27}, "max_ticket_cost": 12,
		"bounds": Rect2(0, -30, 1230, 760), "classic": true,
		"labels": {"DOWNTOWN": Vector2(220, 70), "MIDTOWN": Vector2(600, 70), "UPTOWN": Vector2(1000, 70)},
	},
	STATE: {
		"title": "New York State", "short_title": "NY State", "description": "Regional hubs and cross-state corridors",
		"cities": EXTRA_BOARDS.STATE_CITIES, "routes": _build_routes(EXTRA_BOARDS.STATE_CITIES, 235.0, 56.0),
		"tickets": EXTRA_BOARDS.STATE_TICKETS, "short_names": EXTRA_BOARDS.STATE_SHORT_NAMES,
		"starting_trains": {2: 48, 3: 39, 4: 33, 5: 28}, "max_ticket_cost": 18, "phone_unfriendly": true,
		"bounds": Rect2(0, -20, 1490, 820), "classic": true,
		"labels": {"WESTERN NY": Vector2(200, 135), "NORTH COUNTRY": Vector2(845, 40),
			"SOUTHERN TIER": Vector2(410, 718), "HUDSON VALLEY": Vector2(955, 772),
			"LONG ISLAND": Vector2(1320, 793)},
	},
	BROOKLYN: {
		"title": "Brooklyn", "description": "Longer track claims from the East River to the shore",
		"cities": EXTRA_BOARDS.BROOKLYN_CITIES,
		"routes": _build_routes(EXTRA_BOARDS.BROOKLYN_CITIES, 330.0, 46.0, 6),
		"tickets": EXTRA_BOARDS.BROOKLYN_TICKETS, "short_names": EXTRA_BOARDS.BROOKLYN_SHORT_NAMES,
		"starting_trains": {2: 50, 3: 44, 4: 41, 5: 37}, "max_ticket_cost": 16, "phone_unfriendly": true,
		"bounds": Rect2(0, -55, 1245, 935), "classic": true,
		"labels": {"EAST RIVER": Vector2(321, 45), "NORTH BROOKLYN": Vector2(1010, 60),
			"SOUTH SHORE": Vector2(765, 863)},
	},
	BRONX: {
		"title": "The Bronx", "description": "Subway stops from Van Cortlandt to Pelham Bay",
		"cities": BRONX_BOARD.CITIES, "routes": _listed_routes(BRONX_BOARD.CITIES, BRONX_BOARD.ROUTES, 55.0),
		"tickets": BRONX_BOARD.TICKETS, "short_names": BRONX_BOARD.SHORT_NAMES, "colors": SUBWAY_COLORS,
		"starting_trains": {2: 46, 3: 35, 4: 30, 5: 27}, "max_ticket_cost": 14,
		"bounds": Rect2(-20, -20, 1430, 820), "labels": {},
	},
	QUEENS: {
		"title": "Queens", "description": "From Court Square out to the Rockaways",
		"cities": QUEENS_BOARD.CITIES, "routes": _listed_routes(QUEENS_BOARD.CITIES, QUEENS_BOARD.ROUTES, 55.0),
		"tickets": QUEENS_BOARD.TICKETS, "short_names": QUEENS_BOARD.SHORT_NAMES, "colors": SUBWAY_COLORS,
		"starting_trains": {2: 46, 3: 35, 4: 30, 5: 27}, "max_ticket_cost": 14,
		"bounds": Rect2(-20, -20, 1430, 820), "labels": {},
	},
	CRITTER: {
		"title": "Bird Sanctuary", "description": "Fly the rails from Robin to Toucan",
		"cities": CRITTER_BOARD.CITIES, "routes": _listed_routes(CRITTER_BOARD.CITIES, CRITTER_BOARD.ROUTES, 55.0),
		"tickets": CRITTER_BOARD.TICKETS, "short_names": CRITTER_BOARD.SHORT_NAMES,
		"starting_trains": {2: 46, 3: 35, 4: 30, 5: 27}, "max_ticket_cost": 14,
		"bounds": Rect2(-20, -20, 1430, 820), "labels": {},
	},
	PLANTS: {
		"title": "Plant Garden", "description": "Three giant flowers, one tangled garden",
		"cities": PLANT_BOARD.CITIES, "routes": _listed_routes(PLANT_BOARD.CITIES, PLANT_BOARD.ROUTES, 55.0),
		"tickets": PLANT_BOARD.TICKETS, "short_names": PLANT_BOARD.SHORT_NAMES,
		"starting_trains": {2: 46, 3: 35, 4: 30, 5: 27}, "max_ticket_cost": 14,
		"bounds": Rect2(-20, -20, 1430, 820), "labels": {},
	},
	OCEAN: {
		"title": "Ocean", "description": "Sea stops on subway-style lines",
		"cities": OCEAN_BOARD.CITIES, "routes": _listed_routes(OCEAN_BOARD.CITIES, OCEAN_BOARD.ROUTES, 55.0),
		"tickets": OCEAN_BOARD.TICKETS, "short_names": OCEAN_BOARD.SHORT_NAMES,
		"starting_trains": {2: 46, 3: 35, 4: 30, 5: 27}, "max_ticket_cost": 14,
		"bounds": Rect2(-20, -20, 1430, 820), "labels": {},
	},
}


# Straight routes written out as [from, to, color, lines]; length follows the distance, as on the generated boards.
static func _listed_routes(cities: Dictionary, listed: Array, train_unit: float) -> Array:
	var out := []
	for r: Array in listed:
		var d: float = cities[r[0]].distance_to(cities[r[1]])
		out.append({"a": r[0], "b": r[1], "length": clampi(roundi((d - 15.0) / train_unit), 1, 6), "color": r[2], "lines": r[3]})
	return out


# Card colors used on a board.
static func colors_of(board: Dictionary) -> Array:
	return board.get("colors", COLORS)


# Routes given one by one, each with the track points ("path") and stations ("stops") between its two ends.
static func _explicit_routes(cities: Dictionary, routes: Array) -> Array:
	var out := []
	for r in routes:
		var route: Dictionary = r.duplicate()
		var path: Array = [cities[r.a]]
		path.append_array(r.path)
		path.append(cities[r.b])
		route.path = path
		out.append(route)
	return out


static func _build_routes(cities: Dictionary = CITIES, max_edge: float = MAX_EDGE, train_unit: float = 65.0, max_length: int = 5) -> Array:
	var names: Array = cities.keys()
	var cand := []
	for i in names.size():
		for j in range(i + 1, names.size()):
			var d: float = cities[names[i]].distance_to(cities[names[j]])
			if d <= max_edge:
				cand.append([d, names[i], names[j]])
	cand.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] + x[2] < y[1] + y[2]))
	var edges := []
	for c in cand:
		if _edge_ok(c[1], c[2], edges, cities):
			edges.append([c[1], c[2]])
	_join_components(names, edges, cities)
	var out := []
	for i in edges.size():
		var e: Array = edges[i]
		var d: float = cities[e[0]].distance_to(cities[e[1]])
		out.append({
			"a": e[0], "b": e[1],
			"length": clampi(roundi((d - 15.0) / train_unit), 1, max_length),
			"color": ROUTE_COLORS[i % ROUTE_COLORS.size()],
		})
	return out


static func _edge_ok(a: String, b: String, edges: Array, cities: Dictionary) -> bool:
	var pa: Vector2 = cities[a]
	var pb: Vector2 = cities[b]
	for k in cities:
		if k == a or k == b:
			continue
		if Geometry2D.get_closest_point_to_segment(cities[k], pa, pb).distance_to(cities[k]) < NEAR_CITY:
			return false
	for e in edges:
		var qa: Vector2 = cities[e[0]]
		var qb: Vector2 = cities[e[1]]
		var shared := ""
		if e[0] == a or e[0] == b:
			shared = e[0]
		elif e[1] == a or e[1] == b:
			shared = e[1]
		if shared != "":
			var sp: Vector2 = cities[shared]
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
static func _join_components(names: Array, edges: Array, cities: Dictionary) -> void:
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
					var d: float = cities[a].distance_to(cities[b])
					if d < best:
						best = d
						pair = [a, b]
		edges.append(pair)
