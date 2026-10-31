class_name StylePreview
extends Control
## A small three-car sample of one train style, in the color currently picked on the setup screen.

var style := 0
var owner_main: Control  # the main scene, read for the picked color


func _draw() -> void:
	var col: Color = MapView.PLAYER_COLORS[owner_main.setup_color]
	var y := size.y / 2.0
	var x0 := 14.0
	var x1 := size.x - 14.0
	var segs := []
	for k in 3:
		segs.append([Vector2(lerpf(x0, x1, k / 3.0) + 2.0, y), Vector2(lerpf(x0, x1, (k + 1) / 3.0) - 2.0, y)])
	ClaimArt.draw(self, style, col, "Y", segs, 6.0)
