class_name ClaimArt
extends RefCounted
## Draws a claimed route in one of the selectable train styles. Shared by the map and the setup-screen previews.

const STYLES := ["Big cars", "Glow cars", "Subway cars", "Mega cars", "Mega subway"]
const INK := Color("111111")


static func _scale(style: int) -> float:
	return 2.5 if style >= 3 else 1.6


# One top-down train car from a to b, with wheels and a roof stripe.
static func _car(ci: CanvasItem, a: Vector2, b: Vector2, hw: float, col: Color) -> void:
	var dir := (b - a).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	var dark := col.darkened(0.6)
	var cut := minf(hw * 0.7, a.distance_to(b) / 3.0)
	var body := PackedVector2Array([
		a + dir * cut + nrm * hw, b - dir * cut + nrm * hw, b + nrm * (hw - cut),
		b - nrm * (hw - cut), b - dir * cut - nrm * hw, a + dir * cut - nrm * hw,
		a - nrm * (hw - cut), a + nrm * (hw - cut),
	])
	var shadow := PackedVector2Array()
	for pt in body:
		shadow.append(pt + Vector2(3, 4))
	ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.3))
	for t in [0.28, 0.72]:  # wheels peeking out of each side
		var p := a.lerp(b, t)
		ci.draw_line(p + nrm * (hw - 1.0), p + nrm * (hw + 3.5), dark, 4.5)
		ci.draw_line(p - nrm * (hw - 1.0), p - nrm * (hw + 3.5), dark, 4.5)
	ci.draw_colored_polygon(body, col)
	body.append(body[0])
	ci.draw_polyline(body, dark, 3.0)
	ci.draw_line(a + dir * (cut + 3.0), b - dir * (cut + 2.0), col.lightened(0.35), hw * 0.7)


## The track a train piece covers: [from, to], or the bent line stored with it.
static func piece(seg: Array) -> PackedVector2Array:
	return seg[2] if seg.size() > 2 else PackedVector2Array([seg[0], seg[1]])


# A car that rounds a bend: a capsule that follows the track.
static func _bent_car(ci: CanvasItem, pts: PackedVector2Array, hw: float, col: Color) -> void:
	var dark := col.darkened(0.6)
	var shadow := PackedVector2Array()
	for pt in pts:
		shadow.append(pt + Vector2(3, 4))
	ci.draw_polyline(shadow, Color(0, 0, 0, 0.3), hw * 2.0)
	ci.draw_polyline(pts, dark, hw * 2.0 + 3.0)
	ci.draw_polyline(pts, col, hw * 2.0 - 3.0)
	ci.draw_polyline(pts, col.lightened(0.35), hw * 0.7)


static func _bullet(ci: CanvasItem, center: Vector2, col: Color, initial: String, radius: float) -> void:
	var font := ThemeDB.fallback_font
	var size_px := int(radius * 1.2)
	var tw := font.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	ci.draw_circle(center, radius + 2.0, INK)
	ci.draw_circle(center, radius, Color.WHITE)
	ci.draw_circle(center, radius - 3.0, col)
	ci.draw_string(font, center + Vector2(-tw / 2.0, size_px * 0.35), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, INK)


static func _cars(ci: CanvasItem, segs: Array, w: float, col: Color) -> void:
	for k in segs.size():
		if segs[k].size() > 2:
			_bent_car(ci, segs[k][2], (w + 3.0) / 2.0, col)
		else:
			_car(ci, segs[k][0], segs[k][1], (w + 3.0) / 2.0, col)
		if k < segs.size() - 1:
			ci.draw_line(segs[k][1], segs[k + 1][0], col.darkened(0.6), 4.0)


# Block-style subway segments: a bordered capsule per train.
static func _blocks(ci: CanvasItem, segs: Array, w: float, col: Color) -> void:
	for layer in [[w + 10.0, INK], [w + 6.0, Color.WHITE], [w, col]]:
		for seg in segs:
			ci.draw_polyline(piece(seg), layer[1], layer[0])
			ci.draw_circle(seg[0], layer[0] / 2.0, layer[1])
			ci.draw_circle(seg[1], layer[0] / 2.0, layer[1])
	for seg in segs:
		ci.draw_polyline(piece(seg), col.lightened(0.35), w * 0.22)


## segs: one [from, to] pair per train. width: the unclaimed route's line width.
static func draw(ci: CanvasItem, style: int, col: Color, initial: String, segs: Array, width: float) -> void:
	var w := width * _scale(style)
	var n := segs.size()
	var mid: Vector2 = (segs[n / 2][0] + segs[n / 2][1]) * 0.5 if n % 2 == 1 else segs[n / 2][0].lerp(segs[n / 2 - 1][1], 0.5)
	var bed := PackedVector2Array()  # follows the cars, so bending routes keep their track bed under them
	for seg in segs:
		bed.append_array(piece(seg))
	match style:
		0:  # Big cars on a white track bed
			ci.draw_polyline(bed, Color(0, 0, 0, 0.5), w + 12.0)
			ci.draw_polyline(bed, Color(1, 1, 1, 0.92), w + 8.0)
			_cars(ci, segs, w, col)
		1:  # Glow cars: big cars inside a soft halo of the owner's color
			for k in 3:
				ci.draw_polyline(bed, Color(col, 0.16), w + 30.0 - k * 9.0)
			_cars(ci, segs, w, col)
		2:  # Subway cars: one bordered block per train, with a bullet
			_blocks(ci, segs, w, col)
			_bullet(ci, mid, col, initial, 14.0)
		3:  # Mega cars: huge cars with a glow and a white track bed
			for k in 3:
				ci.draw_polyline(bed, Color(col, 0.2), w + 40.0 - k * 10.0)
			ci.draw_polyline(bed, Color(0, 0, 0, 0.55), w + 14.0)
			ci.draw_polyline(bed, Color(1, 1, 1, 0.95), w + 10.0)
			_cars(ci, segs, w, col)
			_bullet(ci, mid, col, initial, 17.0)
		4:  # Mega subway: very thick bordered blocks, glow and a large bullet
			for k in 3:
				ci.draw_polyline(bed, Color(col, 0.2), w + 40.0 - k * 10.0)
			_blocks(ci, segs, w, col)
			_bullet(ci, mid, col, initial, 17.0)
