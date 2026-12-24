class_name CelebrationFx
extends Control
## Full-screen non-blocking particle overlay for route-claim and victory celebrations.

const PALETTE := [
	Color("ffd400"), Color("32cd32"), Color("00e5ff"), Color("ff4081"),
	Color("ffffff"), Color("ff9100"), Color("ea80fc"),
]

## Ten end-of-game celebrations. One is picked at random for each finished game; four are fireworks.
const VICTORY_STYLES := [
	"confetti", "fireworks", "parade", "pride_confetti", "pride_parade",
	"pride_fireworks", "gold_fireworks", "cannons", "finale", "sparkle",
]
const TRANS_PRIDE := [Color("5bcefa"), Color("f5a9b8"), Color("ffffff")]
const GOLD := [Color("ffd400"), Color("ffe680"), Color("ffffff"), Color("ffb300")]
const RAINBOW := [Color("e40303"), Color("ff8c00"), Color("ffed00"), Color("008026"), Color("24408e"), Color("732982")]

var _rng := RandomNumberGenerator.new()
var _palette: Array = PALETTE
var _particles: Array = []
var _rings: Array = []
var _badges: Array = []
var _victory_mode := ""  # "", "confetti", "fireworks", "parade", "cannons", "finale", "sparkle"
var _victory_color := Color("32cd32")
var _victory_timer := 0.0  # remaining duration when previewing (>0), or -1.0 when continuous on game over
var _firework_cd := 0.0
var _spawn_acc := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 50
	_rng.randomize()
	set_process(false)


func clear_all() -> void:
	_victory_mode = ""
	_victory_timer = 0.0
	_particles.clear()
	_rings.clear()
	_badges.clear()
	set_process(false)
	queue_redraw()


func stop_victory() -> void:
	_victory_mode = ""
	_victory_timer = 0.0
	if _particles.is_empty() and _rings.is_empty() and _badges.is_empty():
		set_process(false)
	queue_redraw()


## Plays a route-claim celebration along `segments` (Array of [Vector2, Vector2] in screen space).
func play_route(segments: Array, points: int, style: String, player_color: Color) -> void:
	if style == "off" or segments.is_empty():
		return
	var start: Vector2 = segments[0][0]
	var finish: Vector2 = segments[segments.size() - 1][1]
	var mid := (start + finish) * 0.5
	_badges.append({
		"pos": mid + Vector2(0.0, -8.0),
		"text": "+%d pts!" % points,
		"color": Color("ffd400"),
		"life": 0.0,
		"max_life": 1.35,
	})
	match style:
		"confetti":
			for seg in segments:
				var center: Vector2 = (seg[0] + seg[1]) * 0.5
				for _k in 22:
					var ang := _rng.randf_range(0.0, TAU)
					var spd := _rng.randf_range(90.0, 330.0)
					var col: Color = player_color if _rng.randf() < 0.28 else PALETTE[_rng.randi_range(0, PALETTE.size() - 1)]
					_particles.append({
						"kind": "confetti",
						"delay": 0.0,
						"pos": center + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-10.0, 10.0)),
						"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 95.0),
						"gravity": 340.0,
						"drag": 0.96,
						"w": _rng.randf_range(6.0, 12.0),
						"h": _rng.randf_range(4.0, 8.0),
						"rot": _rng.randf_range(0.0, TAU),
						"vrot": _rng.randf_range(-7.0, 7.0),
						"tilt": _rng.randf_range(0.0, TAU),
						"vtilt": _rng.randf_range(6.0, 14.0),
						"color": col,
						"life": 0.0,
						"max_life": _rng.randf_range(1.3, 1.95),
					})
			_rings.append({"pos": mid, "r0": 6.0, "r1": 76.0, "color": Color("ffd400"), "delay": 0.0, "life": 0.0, "max_life": 0.5})
		"sparks":
			var steps := 32
			for step in steps:
				var u := float(step) / float(steps - 1)
				var pt := start.lerp(finish, u)
				var d := step * 0.012
				for _s in 5:
					var ang := _rng.randf_range(0.0, TAU)
					var spd := _rng.randf_range(55.0, 210.0)
					_particles.append({
						"kind": "spark",
						"delay": d,
						"pos": pt,
						"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 30.0),
						"gravity": 220.0,
						"drag": 0.94,
						"size": _rng.randf_range(2.5, 5.0),
						"color": Color("ffd400") if _rng.randf() < 0.65 else Color.WHITE,
						"life": 0.0,
						"max_life": _rng.randf_range(0.5, 0.8),
					})
			_rings.append({"pos": start, "r0": 8.0, "r1": 50.0, "color": Color("ffd400"), "delay": 0.0, "life": 0.0, "max_life": 0.55})
			_rings.append({"pos": finish, "r0": 8.0, "r1": 64.0, "color": player_color, "delay": 0.36, "life": 0.0, "max_life": 0.65})
		"pulse":
			for pt in [start, mid, finish]:
				_rings.append({"pos": pt, "r0": 8.0, "r1": 90.0, "color": player_color, "delay": 0.0, "life": 0.0, "max_life": 0.85})
				_rings.append({"pos": pt, "r0": 4.0, "r1": 58.0, "color": Color("ffd400"), "delay": 0.14, "life": 0.0, "max_life": 0.85})
	_wake()


## Starts continuous end-of-game celebration until `stop_victory()` is called.
func start_victory(style: String, player_color: Color) -> void:
	if style == "off":
		stop_victory()
		return
	_set_style(style)
	_victory_color = player_color
	_victory_timer = -1.0
	_firework_cd = 0.05
	_trigger_victory_burst(_victory_mode)
	_wake()


## Plays a 2.6-second preview of a victory celebration from the Settings dialog.
func preview_victory(style: String, player_color: Color) -> void:
	if style == "off":
		return
	_set_style(style)
	_victory_color = player_color
	_victory_timer = 2.6
	_firework_cd = 0.05
	_trigger_victory_burst(_victory_mode)
	_wake()


## One of the ten end-of-game celebrations, at random.
static func random_victory_style() -> String:
	return VICTORY_STYLES[randi() % VICTORY_STYLES.size()]


# A style name is a way of moving (the mode) plus a set of colors.
func _set_style(style: String) -> void:
	_palette = PALETTE
	match style:
		"pride_confetti":
			_victory_mode = "confetti"
			_palette = TRANS_PRIDE
		"pride_parade":
			_victory_mode = "parade"
			_palette = TRANS_PRIDE
		"pride_fireworks":
			_victory_mode = "fireworks"
			_palette = TRANS_PRIDE
		"gold_fireworks":
			_victory_mode = "fireworks"
			_palette = GOLD
		_:
			_victory_mode = style if style in ["confetti", "fireworks", "parade", "cannons", "finale", "sparkle"] else "confetti"


## Confetti from both sides plus a firework, in these colors. The hidden spot on the card backs sets
## these off: RAINBOW on the ticket, TRANS_PRIDE on score details.
func burst_colors(colors: Array) -> void:
	var saved := _palette
	_palette = colors
	_spawn_side_cannons()
	_spawn_firework_shell(0.0)
	_palette = saved
	_wake()


## Three firework shells at once, in the current colors. The win card's hidden spot sets these off.
func burst_fireworks() -> void:
	for k in 3:
		_spawn_firework_shell(k * 0.18)
	_wake()


func replay_victory_burst() -> void:
	if _victory_mode != "":
		_trigger_victory_burst(_victory_mode)
		_wake()


func _trigger_victory_burst(style: String) -> void:
	match style:
		"confetti", "parade", "cannons", "sparkle":
			_spawn_side_cannons()
		"fireworks", "finale":
			_spawn_firework_shell(0.0)
			_spawn_firework_shell(0.24)


func _spawn_side_cannons() -> void:
	var w := maxf(size.x, 640.0)
	var h := maxf(size.y, 360.0)
	for side_idx in 2:
		var sx := 12.0 if side_idx == 0 else w - 12.0
		var sy := h * 0.74
		var base_ang := -PI * 0.32 if side_idx == 0 else -PI * 0.68
		for _i in 44:
			var ang := base_ang + _rng.randf_range(-0.33, 0.33)
			var spd := _rng.randf_range(340.0, 760.0)
			var col: Color = _victory_color if _rng.randf() < 0.22 and _palette == PALETTE else _pick()
			_particles.append({
				"kind": "confetti",
				"delay": 0.0,
				"pos": Vector2(sx, sy),
				"vel": Vector2(cos(ang) * spd, sin(ang) * spd),
				"gravity": 260.0,
				"drag": 0.975,
				"w": _rng.randf_range(8.0, 14.0),
				"h": _rng.randf_range(5.0, 9.0),
				"rot": _rng.randf_range(0.0, TAU),
				"vrot": _rng.randf_range(-5.5, 5.5),
				"tilt": _rng.randf_range(0.0, TAU),
				"vtilt": _rng.randf_range(5.0, 11.0),
				"color": col,
				"life": 0.0,
				"max_life": _rng.randf_range(2.6, 4.0),
			})


func _spawn_firework_shell(delay_sec: float) -> void:
	var w := maxf(size.x, 640.0)
	var h := maxf(size.y, 360.0)
	var zone := _rng.randi_range(0, 2)
	var bx: float
	var by: float
	if zone == 0:
		bx = w * _rng.randf_range(0.10, 0.30)
		by = h * _rng.randf_range(0.15, 0.50)
	elif zone == 1:
		bx = w * _rng.randf_range(0.70, 0.90)
		by = h * _rng.randf_range(0.15, 0.50)
	else:
		bx = w * _rng.randf_range(0.30, 0.70)
		by = h * _rng.randf_range(0.10, 0.24)
	var col: Color = _pick()
	_rings.append({"pos": Vector2(bx, by), "r0": 4.0, "r1": 72.0, "color": col, "delay": delay_sec, "life": 0.0, "max_life": 0.55})
	var count := 44
	for i in count:
		var ang := (float(i) / float(count)) * TAU + _rng.randf_range(-0.06, 0.06)
		var spd := _rng.randf_range(80.0, 260.0)
		_particles.append({
			"kind": "spark",
			"delay": delay_sec,
			"pos": Vector2(bx, by),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd),
			"gravity": 120.0,
			"drag": 0.96,
			"size": _rng.randf_range(2.6, 4.8),
			"color": Color.WHITE if _rng.randf() < 0.25 else col,
			"life": 0.0,
			"max_life": _rng.randf_range(0.85, 1.35),
		})


func _pick() -> Color:
	return _palette[_rng.randi_range(0, _palette.size() - 1)]


func _rain_confetti(rate: float, dt: float, w: float) -> void:
	_spawn_acc += dt * rate
	while _spawn_acc >= 1.0:
		_spawn_acc -= 1.0
		_particles.append({
			"kind": "confetti",
			"delay": 0.0,
			"pos": Vector2(_rng.randf_range(0.0, w), -14.0),
			"vel": Vector2(_rng.randf_range(-35.0, 35.0), _rng.randf_range(85.0, 180.0)),
			"gravity": 30.0,
			"drag": 0.995,
			"w": _rng.randf_range(8.0, 14.0),
			"h": _rng.randf_range(5.0, 9.0),
			"rot": _rng.randf_range(0.0, TAU),
			"vrot": _rng.randf_range(-3.0, 3.0),
			"tilt": _rng.randf_range(0.0, TAU),
			"vtilt": _rng.randf_range(4.0, 9.0),
			"color": _pick(),
			"life": 0.0,
			"max_life": 5.0,
		})


func _wake() -> void:
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var w := maxf(size.x, 640.0)
	var h := maxf(size.y, 360.0)

	if _victory_timer > 0.0:
		_victory_timer -= dt
		if _victory_timer <= 0.0:
			_victory_mode = ""
			_victory_timer = 0.0

	if _victory_mode == "confetti":
		_rain_confetti(34.0, dt, w)
	elif _victory_mode == "fireworks":
		_firework_cd -= dt
		if _firework_cd <= 0.0:
			_spawn_firework_shell(0.0)
			_firework_cd = _rng.randf_range(0.45, 0.88)
	elif _victory_mode == "parade":
		_spawn_acc += dt * 38.0
		while _spawn_acc >= 1.0:
			_spawn_acc -= 1.0
			var left_side := _rng.randf() < 0.5
			var bx := _rng.randf_range(8.0, w * 0.28) if left_side else _rng.randf_range(w * 0.72, w - 8.0)
			var r_pick := _rng.randf()
			var col := Color("ffd400") if r_pick < 0.52 else (Color.WHITE if r_pick < 0.82 else _victory_color)
			if _palette != PALETTE:
				col = _pick()
			_particles.append({
				"kind": "ribbon",
				"delay": 0.0,
				"pos": Vector2(bx, -24.0),
				"vel": Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(95.0, 175.0)),
				"phase": _rng.randf_range(0.0, TAU),
				"len": _rng.randf_range(20.0, 36.0),
				"color": col,
				"life": 0.0,
				"max_life": 5.2,
			})

	elif _victory_mode == "cannons":
		_firework_cd -= dt
		if _firework_cd <= 0.0:
			_spawn_side_cannons()
			_firework_cd = _rng.randf_range(1.5, 2.2)
	elif _victory_mode == "finale":
		_rain_confetti(14.0, dt, w)
		_firework_cd -= dt
		if _firework_cd <= 0.0:
			_spawn_firework_shell(0.0)
			_firework_cd = _rng.randf_range(0.35, 0.7)
	elif _victory_mode == "sparkle":
		_spawn_acc += dt * 26.0
		while _spawn_acc >= 1.0:
			_spawn_acc -= 1.0
			_particles.append({
				"kind": "spark",
				"delay": 0.0,
				"pos": Vector2(_rng.randf_range(0.0, w), h + 10.0),
				"vel": Vector2(_rng.randf_range(-20.0, 20.0), -_rng.randf_range(120.0, 260.0)),
				"gravity": 20.0,
				"drag": 0.99,
				"size": _rng.randf_range(2.2, 4.2),
				"color": Color("ffd400") if _rng.randf() < 0.6 else Color.WHITE,
				"life": 0.0,
				"max_life": _rng.randf_range(2.0, 3.4),
			})

	for i in range(_rings.size() - 1, -1, -1):
		var sw: Dictionary = _rings[i]
		if sw.delay > 0.0:
			sw.delay -= dt
			continue
		sw.life += dt
		if sw.life >= sw.max_life:
			_rings.remove_at(i)

	var frame_scale := dt * 60.0
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		if p.delay > 0.0:
			p.delay -= dt
			continue
		p.life += dt
		if p.life >= p.max_life or p.pos.y > h + 48.0:
			_particles.remove_at(i)
			continue
		match p.kind:
			"confetti":
				var d_pow := pow(p.drag, frame_scale)
				p.vel.x *= d_pow
				p.vel.y = p.vel.y * d_pow + p.gravity * dt
				p.pos.x += p.vel.x * dt + sin(p.life * 5.0 + p.tilt) * 30.0 * dt
				p.pos.y += p.vel.y * dt
				p.rot += p.vrot * dt
				p.tilt += p.vtilt * dt
			"spark":
				var d_pow := pow(p.drag, frame_scale)
				p.vel.x *= d_pow
				p.vel.y = p.vel.y * d_pow + p.gravity * dt
				p.pos += p.vel * dt
			"ribbon":
				p.pos.x += p.vel.x * dt + sin(p.life * 3.5 + p.phase) * 52.0 * dt
				p.pos.y += p.vel.y * dt

	for i in range(_badges.size() - 1, -1, -1):
		var b: Dictionary = _badges[i]
		b.life += dt
		if b.life >= b.max_life:
			_badges.remove_at(i)

	if _victory_mode == "" and _particles.is_empty() and _rings.is_empty() and _badges.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	for sw in _rings:
		if sw.delay > 0.0:
			continue
		var t: float = clampf(sw.life / sw.max_life, 0.0, 1.0)
		var r: float = lerpf(sw.r0, sw.r1, 1.0 - pow(1.0 - t, 3.0))
		var col: Color = sw.color
		col.a = (1.0 - t) * 0.85
		draw_arc(sw.pos, r, 0.0, TAU, 40, col, 4.0 * (1.0 - t) + 1.2, true)

	var used_xform := false
	for p in _particles:
		if p.delay > 0.0:
			continue
		var rem: float = p.max_life - p.life
		var alpha := clampf(rem / 0.45, 0.0, 1.0) if rem < 0.45 else 1.0
		var col: Color = p.color
		col.a *= alpha
		match p.kind:
			"confetti":
				var sy := cos(p.tilt)
				if absf(sy) < 0.12:
					sy = 0.12 if sy >= 0.0 else -0.12
				draw_set_transform(p.pos, p.rot, Vector2(1.0, sy))
				used_xform = true
				draw_rect(Rect2(-p.w * 0.5, -p.h * 0.5, p.w, p.h), col)
			"spark":
				if used_xform:
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					used_xform = false
				var tail: Vector2 = p.pos - p.vel * 0.032
				draw_line(tail, p.pos, col, p.size, true)
			"ribbon":
				if used_xform:
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					used_xform = false
				var pts := PackedVector2Array()
				for s in 7:
					var sy: float = p.pos.y - (float(s) / 6.0) * p.len
					var sx: float = p.pos.x + sin(p.life * 6.0 + float(s) * 0.8 + p.phase) * 6.0
					pts.append(Vector2(sx, sy))
				col.a *= 0.92
				draw_polyline(pts, col, 4.5, true)
	if used_xform:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var font := ThemeDB.fallback_font
	if font == null:
		return
	for b in _badges:
		var t: float = clampf(b.life / b.max_life, 0.0, 1.0)
		var alpha := 1.0 if t < 0.7 else clampf((1.0 - t) / 0.3, 0.0, 1.0)
		var fs := 24
		var tw := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var draw_pos: Vector2 = b.pos + Vector2(-tw * 0.5, -t * 44.0)
		draw_string_outline(font, draw_pos, b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0.07, 0.09, 0.13, alpha * 0.94))
		var fg: Color = b.color
		fg.a = alpha
		draw_string(font, draw_pos, b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fg)
