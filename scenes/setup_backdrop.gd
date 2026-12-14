class_name SetupBackdrop
extends Control
## Behind the new-game screen: a soft yellow glow where the logo sits and five subway lines
## that leave it, bend and fade out, so the logo melts into the page instead of sitting in a box.

const LINE_COLORS := [Color("ee352e"), Color("0039a6"), Color("00933c"), Color("b933ad"), Color("fccc0a")]

var light := false
var logo_center := Vector2(60, 40)  # where the glow sits, in this control's space
var lines_from := 200.0  # the lines fade in just right of the logo


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)


func _draw() -> void:
	var glow_alpha := 0.30 if light else 0.22
	var radius := clampf(size.x * 0.32, 120.0, 300.0)
	for i in 24:  # a soft radial glow, drawn as rings from the outside in
		var t := float(i) / 24.0
		draw_circle(logo_center, radius * (1.0 - t), Color(1.0, 0.83, 0.0, glow_alpha * 0.06 * (0.4 + t)))
	var line_alpha := 0.42 if light else 0.34
	var width := 5.0 if size.x > 600.0 else 3.5
	var gap := width + 4.0
	var y0 := logo_center.y + 8.0
	for i in LINE_COLORS.size():
		var y := y0 + (i - 2) * gap
		var bend_x := maxf(size.x * 0.42, lines_from + 120.0) + i * gap * 0.7  # each line turns a little later, so they stay parallel
		var drop := size.y - y + 40.0
		var pts := PackedVector2Array([
			Vector2(lines_from, y),
			Vector2(bend_x, y),
			Vector2(bend_x + drop * 0.55, y + drop * 0.55),
			Vector2(bend_x + drop * 0.55 + size.x, y + drop * 0.55),
		])
		var col: Color = LINE_COLORS[i]
		var fade := PackedColorArray([
			Color(col, 0.0), Color(col, line_alpha), Color(col, line_alpha * 0.35), Color(col, 0.0),
		])
		draw_polyline_colors(pts, fade, width, true)
