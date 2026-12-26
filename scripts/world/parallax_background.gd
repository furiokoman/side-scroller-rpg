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
	[Color(0.03, 0.01, 0.08), Color(0.32, 0.12, 0.45), Color(0.16, 0.08, 0.26), Color(0.11, 0.05, 0.19), Color(0.07, 0.03, 0.12), Color(0.8, 0.6, 1.0)],
]


## Layers: [scroll factor, tile spacing]. Every layer is its own canvas item
## that is drawn ONCE and then only moved; it is redrawn only when the
## camera has scrolled a whole tile further (or the screen size changed).
## Redrawing all silhouettes every frame was the most expensive part of the
## frame on phones.
const SKYLINE_SPACING := {"masts": 360.0, "towers": 280.0, "pines": 120.0, "rooftops": 320.0, "ruins": 300.0}

var _layers: Array[Node2D] = []
var _factors := [0.0, 0.02, 0.1, 0.25, 0.5]
var _spacing := [0.0, 0.0, 260.0, 180.0, 320.0]
var _tile := [0, 0, 0, 0, 0]
var _size := Vector2.ZERO
var _pal: Array
var _skyline := "rooftops"
var _warped := false


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 64:
		_seed_peaks.append(rng.randf())
	_pal = PrologueData.PALETTE if StageData.prologue else PALETTES[(GameState.stage - 1) % PALETTES.size()]
	_warped = StoryData.is_warped(GameState.stage)
	if _warped:
		# Act IV: black sky, sick glow at the horizon, silhouettes lighter
		# than the sky (the wrong way round), a black sun with a bright rim.
		var p: Array = _pal
		_pal = [Color(0.01, 0.0, 0.03), Color(p[1]).lerp(Color(0.35, 0.05, 0.5), 0.7).darkened(0.35),
			Color(p[2]).lerp(Color(0.3, 0.12, 0.45), 0.6), Color(p[3]).lerp(Color(0.2, 0.07, 0.32), 0.6),
			Color(p[4]).lerp(Color(0.04, 0.0, 0.08), 0.7), Color(p[5])]
	_skyline = String(StageData.theme(GameState.stage).skyline)
	if not SKYLINE_SPACING.has(_skyline):
		_skyline = "rooftops"
	_spacing[4] = SKYLINE_SPACING[_skyline]
	for i in _factors.size():
		var layer := Node2D.new()
		layer.draw.connect(_draw_layer.bind(i))
		add_child(layer)
		_layers.append(layer)


func _process(_delta: float) -> void:
	modulate = Color(0.4, 0.4, 0.4) if Settings.dim_background else Color.WHITE
	var size := get_viewport_rect().size
	var cam := get_viewport().get_camera_2d()
	var center := cam.get_screen_center_position() if cam else Vector2.ZERO
	var cam_x := center.x
	# Looking up (sky towers): the far layers sink slower than the near ones.
	var rise := maxf(0.0, -center.y - 150.0) * (cam.zoom.y if cam else 1.0)
	var resized := size != _size
	_size = size
	for i in _layers.size():
		var scroll: float = cam_x * float(_factors[i])
		var sp: float = _spacing[i]
		if sp > 0.0:
			var tile := floori(scroll / sp)
			if resized or tile != _tile[i]:
				_tile[i] = tile
				_layers[i].queue_redraw()
			_layers[i].position.x = -(scroll - tile * sp)
			_layers[i].position.y = rise * float(_factors[i]) * 0.8
		else:
			if resized:
				_layers[i].queue_redraw()
			_layers[i].position.x = -scroll


func _draw_layer(i: int) -> void:
	var size := _size
	var layer := _layers[i]
	var pal := _pal
	var scroll: float = float(_tile[i]) * float(_spacing[i])
	match i:
		0:   # sky gradient: one quad with vertex colors
			layer.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
				PackedColorArray([pal[0], pal[0], pal[1], pal[1]]))
		1:   # moon (or the rift itself in the sky)
			var moon: Color = pal[5]
			if _skyline == "ruins":
				_rift(layer, size, moon)
				return
			var mc := Vector2(size.x * 0.78, size.y * 0.22)
			if _warped:
				layer.draw_circle(mc, 78, Color(moon, 0.1))
				layer.draw_circle(mc, 52, Color(moon, 0.85))
				layer.draw_circle(mc, 46, Color(0, 0, 0))
				return
			layer.draw_circle(mc, 46, Color(moon, 0.9))
			layer.draw_circle(mc, 70, Color(moon, 0.08))
		2:
			_mountains(layer, size, scroll, size.y * 0.62, 260.0, 160.0, pal[2], 0)
		3:
			_mountains(layer, size, scroll, size.y * 0.72, 180.0, 110.0, pal[3], 16)
		4:
			match _skyline:
				"masts":
					_masts(layer, size, scroll, size.y * 0.82, pal[4])
				"towers":
					_towers(layer, size, scroll, size.y * 0.82, pal[4])
				"pines":
					_pines(layer, size, scroll, size.y * 0.82, pal[4])
				"ruins":
					_ruins(layer, size, scroll, size.y * 0.82, pal[4])
				_:
					_rooftops(layer, size, scroll, size.y * 0.82, pal[4])


## Jagged mountain silhouette that repeats endlessly.
func _mountains(ci: CanvasItem, size: Vector2, scroll: float, base_y: float, spacing: float, height: float, color: Color, seed_off: int) -> void:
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
		ci.draw_colored_polygon(PackedVector2Array([a, b, Vector2(b.x, size.y), Vector2(a.x, size.y)]), color)


## Simple pagoda-ish rooftops in the near background.
func _rooftops(ci: CanvasItem, size: Vector2, scroll: float, base_y: float, color: Color) -> void:
	var spacing := 320.0
	var start := floori(scroll / spacing) - 1
	for i in int(size.x / spacing) + 3:
		var idx := start + i
		var r := _seed_peaks[posmod(idx * 3, _seed_peaks.size())]
		var x := idx * spacing - scroll
		var w := 140.0 + r * 80.0
		var h := 60.0 + r * 90.0
		ci.draw_rect(Rect2(x, base_y - h, w, size.y), color)
		ci.draw_colored_polygon(PackedVector2Array([
			Vector2(x - 25, base_y - h), Vector2(x + w + 25, base_y - h), Vector2(x + w * 0.5, base_y - h - 40),
		]), color)
		# Lit windows
		if r > 0.4:
			ci.draw_rect(Rect2(x + w * 0.3, base_y - h + 20, 12, 16), Color(1.0, 0.75, 0.4, 0.5))


## Harbor: ship hulls with masts and furled sails.
func _masts(ci: CanvasItem, size: Vector2, scroll: float, base_y: float, color: Color) -> void:
	var spacing := 360.0
	var start := floori(scroll / spacing) - 1
	for i in int(size.x / spacing) + 3:
		var idx := start + i
		var r := _seed_peaks[posmod(idx * 5, _seed_peaks.size())]
		var x := idx * spacing - scroll
		var w := 180.0 + r * 80.0
		ci.draw_colored_polygon(PackedVector2Array([
			Vector2(x, base_y - 40), Vector2(x + w, base_y - 40), Vector2(x + w - 30, base_y), Vector2(x + 30, base_y),
		]), color)
		ci.draw_rect(Rect2(x, base_y, w, size.y), color)
		for m in [0.35, 0.7]:
			var mx: float = x + w * m
			var mh := 150.0 + r * 70.0
			ci.draw_rect(Rect2(mx - 3, base_y - 40 - mh, 6, mh), color)
			ci.draw_rect(Rect2(mx - 30, base_y - 40 - mh * 0.8, 60, 8), color)
			ci.draw_rect(Rect2(mx - 22, base_y - 40 - mh * 0.5, 44, 7), color)
		if r > 0.5:
			ci.draw_circle(Vector2(x + w * 0.85, base_y - 55), 6, Color(1.0, 0.8, 0.45, 0.5))


## Desert fortress: blocky towers with battlements.
func _towers(ci: CanvasItem, size: Vector2, scroll: float, base_y: float, color: Color) -> void:
	var spacing := 280.0
	var start := floori(scroll / spacing) - 1
	for i in int(size.x / spacing) + 3:
		var idx := start + i
		var r := _seed_peaks[posmod(idx * 7, _seed_peaks.size())]
		var x := idx * spacing - scroll
		var w := 90.0 + r * 70.0
		var h := 110.0 + r * 140.0
		ci.draw_rect(Rect2(x, base_y - h, w, size.y), color)
		var bw := w / 5.0
		for k in 3:
			ci.draw_rect(Rect2(x + k * bw * 2.0, base_y - h - 14, bw, 14), color)
		ci.draw_rect(Rect2(x + w, base_y - 50, spacing - w, size.y), color)
		if r > 0.35:
			ci.draw_rect(Rect2(x + w * 0.45, base_y - h + 30, 8, 18), Color(1.0, 0.7, 0.35, 0.45))


## Forest temple: layered pine trees with an occasional torii gate.
func _pines(ci: CanvasItem, size: Vector2, scroll: float, base_y: float, color: Color) -> void:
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
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(x, ty), Vector2(x + tw, ty + h * 0.4), Vector2(x - tw, ty + h * 0.4),
			]), color)
		ci.draw_rect(Rect2(x - 6, base_y - 20, 12, size.y), color)
		if posmod(idx, 9) == 4:   # torii gate
			var gx := x + 50.0
			ci.draw_rect(Rect2(gx, base_y - 110, 10, size.y), Color(0.55, 0.15, 0.12))
			ci.draw_rect(Rect2(gx + 90, base_y - 110, 10, size.y), Color(0.55, 0.15, 0.12))
			ci.draw_rect(Rect2(gx - 20, base_y - 122, 140, 12), Color(0.6, 0.17, 0.13))
			ci.draw_rect(Rect2(gx - 5, base_y - 95, 110, 7), Color(0.55, 0.15, 0.12))


## The sky rift: a jagged glowing tear across the sky.
func _rift(ci: CanvasItem, size: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	var cx := size.x * 0.62
	for k in 9:
		var t := k / 8.0
		pts.append(Vector2(cx - 220.0 + t * 440.0, size.y * (0.08 + 0.22 * t) + (18.0 if k % 2 == 0 else -18.0)))
	for w in [26.0, 14.0, 5.0]:
		var c := Color(col, 0.12) if w > 20.0 else (Color(col, 0.35) if w > 10.0 else Color(1, 1, 1, 0.9))
		ci.draw_polyline(pts, c, w)


## Sky rift: broken columns on floating rocks.
func _ruins(ci: CanvasItem, size: Vector2, scroll: float, base_y: float, color: Color) -> void:
	var spacing := 300.0
	var start := floori(scroll / spacing) - 1
	for i in int(size.x / spacing) + 3:
		var idx := start + i
		var r := _seed_peaks[posmod(idx * 3 + 2, _seed_peaks.size())]
		var x := idx * spacing - scroll
		var w := 150.0 + r * 90.0
		var y := base_y - 40.0 - r * 90.0
		# Floating rock (flat top, pointed underside)
		ci.draw_colored_polygon(PackedVector2Array([
			Vector2(x, y), Vector2(x + w, y), Vector2(x + w * 0.7, y + 50), Vector2(x + w * 0.45, y + 95), Vector2(x + w * 0.25, y + 45),
		]), color)
		# Columns, some broken
		for c in 3:
			var cx := x + 20.0 + c * (w - 40.0) * 0.5
			var ch := 60.0 + _seed_peaks[posmod(idx + c, _seed_peaks.size())] * 80.0
			ci.draw_rect(Rect2(cx - 7, y - ch, 14, ch), color)
			if c != 1:
				ci.draw_rect(Rect2(cx - 12, y - ch - 6, 24, 6), color)
		if r > 0.5:
			ci.draw_circle(Vector2(x + w * 0.5, y + 30), 5, Color(0.8, 0.6, 1.0, 0.5))
	ci.draw_rect(Rect2(0, base_y + 40, size.x, size.y), color)
