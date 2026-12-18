extends Node2D
## Procedural parallax background, drawn in screen space (put it inside a
## CanvasLayer with a negative layer). Each layer scrolls at its own speed
## relative to the camera, which gives the depth effect.

var _seed_peaks: Array[float] = []

## One color set per stage (cycles): sky top, sky bottom, far, mid, near, moon.
const PALETTES := [
	[Color(0.08, 0.07, 0.2), Color(0.55, 0.25, 0.35), Color(0.2, 0.13, 0.28), Color(0.14, 0.09, 0.2), Color(0.09, 0.06, 0.13), Color(1.0, 0.95, 0.85)],
	[Color(0.02, 0.05, 0.12), Color(0.15, 0.3, 0.45), Color(0.1, 0.18, 0.28), Color(0.06, 0.12, 0.2), Color(0.04, 0.07, 0.12), Color(0.85, 0.95, 1.0)],
	[Color(0.3, 0.12, 0.1), Color(0.95, 0.55, 0.25), Color(0.45, 0.2, 0.18), Color(0.3, 0.12, 0.12), Color(0.16, 0.07, 0.07), Color(1.0, 0.85, 0.5)],
	[Color(0.05, 0.1, 0.08), Color(0.3, 0.45, 0.3), Color(0.12, 0.22, 0.15), Color(0.08, 0.15, 0.1), Color(0.04, 0.09, 0.06), Color(0.95, 1.0, 0.85)],
]


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 64:
		_seed_peaks.append(rng.randf())


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var size := get_viewport_rect().size
	var cam := get_viewport().get_camera_2d()
	var cam_x := cam.get_screen_center_position().x if cam else 0.0

	var pal: Array = PALETTES[(GameState.stage - 1) % PALETTES.size()]
	# Sky gradient
	var top: Color = pal[0]
	var bottom: Color = pal[1]
	var bands := 24
	for i in bands:
		var y0 := size.y * i / bands
		draw_rect(Rect2(0, y0, size.x, size.y / bands + 1), top.lerp(bottom, float(i) / bands))

	# Moon
	var moon: Color = pal[5]
	draw_circle(Vector2(size.x * 0.78 - cam_x * 0.02, size.y * 0.22), 46, Color(moon, 0.9))
	draw_circle(Vector2(size.x * 0.78 - cam_x * 0.02, size.y * 0.22), 70, Color(moon, 0.08))

	_mountains(size, cam_x * 0.1, size.y * 0.62, 260.0, 160.0, pal[2], 0)
	_mountains(size, cam_x * 0.25, size.y * 0.72, 180.0, 110.0, pal[3], 16)
	match String(EnemyData.theme(GameState.stage).skyline):
		"masts":
			_masts(size, cam_x * 0.5, size.y * 0.82, pal[4])
		"towers":
			_towers(size, cam_x * 0.5, size.y * 0.82, pal[4])
		"pines":
			_pines(size, cam_x * 0.5, size.y * 0.82, pal[4])
		_:
			_rooftops(size, cam_x * 0.5, size.y * 0.82, pal[4])


## Jagged mountain silhouette that repeats endlessly.
func _mountains(size: Vector2, scroll: float, base_y: float, spacing: float, height: float, color: Color, seed_off: int) -> void:
	var start := floori(scroll / spacing) - 1
	var count := int(size.x / spacing) + 3
	# Ridge line: peak, valley, peak, valley ...
	var ridge := PackedVector2Array()
	for i in count:
		var idx := start + i
		var x := idx * spacing - scroll
		var h := height * (0.5 + _seed_peaks[posmod(idx + seed_off, _seed_peaks.size())])
		ridge.append(Vector2(x, base_y - h))
		ridge.append(Vector2(x + spacing * 0.5, base_y - h * 0.35))
	# Fill each segment down to the bottom (always a simple quad, so the
	# triangulation can never fail).
	for i in ridge.size() - 1:
		var a := ridge[i]
		var b := ridge[i + 1]
		draw_colored_polygon(PackedVector2Array([a, b, Vector2(b.x, size.y), Vector2(a.x, size.y)]), color)


## Simple pagoda-ish rooftops in the near background.
func _rooftops(size: Vector2, scroll: float, base_y: float, color: Color) -> void:
	var spacing := 320.0
	var start := floori(scroll / spacing) - 1
	for i in int(size.x / spacing) + 3:
		var idx := start + i
		var r := _seed_peaks[posmod(idx * 3, _seed_peaks.size())]
		var x := idx * spacing - scroll
		var w := 140.0 + r * 80.0
		var h := 60.0 + r * 90.0
		draw_rect(Rect2(x, base_y - h, w, size.y), color)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 25, base_y - h), Vector2(x + w + 25, base_y - h), Vector2(x + w * 0.5, base_y - h - 40),
		]), color)
		# Lit windows
		if r > 0.4:
			draw_rect(Rect2(x + w * 0.3, base_y - h + 20, 12, 16), Color(1.0, 0.75, 0.4, 0.5))


## Harbor: ship hulls with masts and furled sails.
func _masts(size: Vector2, scroll: float, base_y: float, color: Color) -> void:
	var spacing := 360.0
	var start := floori(scroll / spacing) - 1
	for i in int(size.x / spacing) + 3:
		var idx := start + i
		var r := _seed_peaks[posmod(idx * 5, _seed_peaks.size())]
		var x := idx * spacing - scroll
		var w := 180.0 + r * 80.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, base_y - 40), Vector2(x + w, base_y - 40), Vector2(x + w - 30, base_y), Vector2(x + 30, base_y),
		]), color)
		draw_rect(Rect2(x, base_y, w, size.y), color)
		for m in [0.35, 0.7]:
			var mx: float = x + w * m
			var mh := 150.0 + r * 70.0
			draw_rect(Rect2(mx - 3, base_y - 40 - mh, 6, mh), color)
			draw_rect(Rect2(mx - 30, base_y - 40 - mh * 0.8, 60, 8), color)
			draw_rect(Rect2(mx - 22, base_y - 40 - mh * 0.5, 44, 7), color)
		if r > 0.5:
			draw_circle(Vector2(x + w * 0.85, base_y - 55), 6, Color(1.0, 0.8, 0.45, 0.5))


## Desert fortress: blocky towers with battlements.
func _towers(size: Vector2, scroll: float, base_y: float, color: Color) -> void:
	var spacing := 280.0
	var start := floori(scroll / spacing) - 1
	for i in int(size.x / spacing) + 3:
		var idx := start + i
		var r := _seed_peaks[posmod(idx * 7, _seed_peaks.size())]
		var x := idx * spacing - scroll
		var w := 90.0 + r * 70.0
		var h := 110.0 + r * 140.0
		draw_rect(Rect2(x, base_y - h, w, size.y), color)
		var bw := w / 5.0
		for k in 3:
			draw_rect(Rect2(x + k * bw * 2.0, base_y - h - 14, bw, 14), color)
		draw_rect(Rect2(x + w, base_y - 50, spacing - w, size.y), color)
		if r > 0.35:
			draw_rect(Rect2(x + w * 0.45, base_y - h + 30, 8, 18), Color(1.0, 0.7, 0.35, 0.45))


## Forest temple: layered pine trees with an occasional torii gate.
func _pines(size: Vector2, scroll: float, base_y: float, color: Color) -> void:
	var spacing := 120.0
	var start := floori(scroll / spacing) - 1
	for i in int(size.x / spacing) + 3:
		var idx := start + i
		var r := _seed_peaks[posmod(idx * 3 + 1, _seed_peaks.size())]
		var x := idx * spacing - scroll
		var h := 120.0 + r * 120.0
		var w := 50.0 + r * 30.0
		for k in 3:
			var ty: float = base_y - h + k * h * 0.28
			var tw: float = w * (0.55 + k * 0.3)
			draw_colored_polygon(PackedVector2Array([
				Vector2(x, ty), Vector2(x + tw, ty + h * 0.4), Vector2(x - tw, ty + h * 0.4),
			]), color)
		draw_rect(Rect2(x - 6, base_y - 20, 12, size.y), color)
		if posmod(idx, 9) == 4:   # torii gate
			var gx := x + 50.0
			draw_rect(Rect2(gx, base_y - 110, 10, size.y), Color(0.55, 0.15, 0.12))
			draw_rect(Rect2(gx + 90, base_y - 110, 10, size.y), Color(0.55, 0.15, 0.12))
			draw_rect(Rect2(gx - 20, base_y - 122, 140, 12), Color(0.6, 0.17, 0.13))
			draw_rect(Rect2(gx - 5, base_y - 95, 110, 7), Color(0.55, 0.15, 0.12))
