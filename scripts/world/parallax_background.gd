extends Node2D
## Moves the painted backdrop of the region (BackdropArt) with the camera.
## It sits in a CanvasLayer behind the world and works in screen space: each
## layer scrolls at its own speed, which gives the depth.
##
## A layer is drawn once per stage and only moved after that. It repeats
## every BackdropArt.PERIOD, so it never has to be drawn again while the
## camera travels (only when the screen size changes).

const Backdrop := preload("res://scripts/world/backdrop_art.gd")

var _sky: Node2D
var _layers: Array[Node2D] = []
var _defs: Array = []
var _beam: Node2D          # the light of the lighthouse (Nebelhafen)
var _size := Vector2.ZERO
var _rest := 0.0           # screen height of the ground
var _scale := 1.0
var _t := 0.0
var _skyline := "roofs"
var _warped := false
## Region this picture belongs to when a stage crosses several (`areas`),
## -1 = the stage's own, always there.
var only := -1
var _shown := 0.0
## Rendered strips of the photo look (FotoWorld), far to near.
var _photos: Array = []
var _strips: Array[Node2D] = []


func _ready() -> void:
	# Remembered regions keep their true colors, also in Act IV.
	_warped = StoryData.is_warped(GameState.stage) and only < 0 and not VersusData.on()
	_skyline = String(StageData.theme(GameState.stage).skyline) if only < 0 else String(StageData.THEMES[only].skyline)
	if not Backdrop.LAYERS.has(_skyline):
		_skyline = "roofs"
	if only < 0:
		_add_regions.call_deferred()
	_photos = FotoWorld.distance(_skyline)
	_sky = Node2D.new()
	_sky.draw.connect(_draw_sky)
	add_child(_sky)
	if not _photos.is_empty():
		for p: Dictionary in _photos:
			var strip := Node2D.new()
			strip.modulate = _mood()
			strip.draw.connect(_draw_strip.bind(strip, p))
			add_child(strip)
			_strips.append(strip)
		return
	_defs = Backdrop.LAYERS[_skyline]
	for d: Array in _defs:
		var layer := Node2D.new()
		layer.draw.connect(_draw_layer.bind(layer, String(d[0])))
		add_child(layer)
		_layers.append(layer)
		if d[0] == "coast" and not _warped:
			_beam = Node2D.new()
			_beam.position = Backdrop.LAMP
			_beam.draw.connect(_draw_beam)
			layer.add_child(_beam)


## What lies below the photos, seen past the edges of the map and in deep pits.
const DEEP := {"roofs": Color(0.17, 0.12, 0.105), "masts": Color(0.07, 0.11, 0.13), "towers": Color(0.33, 0.22, 0.13), "pines": Color(0.10, 0.13, 0.08), "ruins": Color(0.06, 0.025, 0.1)}


## More pictures on top for the other regions of the map.
func _add_regions() -> void:
	var found := []
	for a: Dictionary in MapGen.current.get("areas", []):
		if not found.has(a.region):
			found.append(a.region)
	for r: int in found:
		var other: Node2D = get_script().new()
		other.only = r
		other.modulate.a = 0.0
		get_parent().add_child(other)
		get_parent().move_child(other, get_index() + 1)


func _process(delta: float) -> void:
	_t += delta
	modulate = Color(0.4, 0.4, 0.4) if Settings.dim_background else Color.WHITE
	if only >= 0:
		var at := get_viewport().get_camera_2d()
		var here := at != null and MapGen.region_at(at.get_screen_center_position(), -1) == only
		_shown = move_toward(_shown, 1.0 if here else 0.0, delta * 2.0)
		modulate.a = _shown
		visible = _shown > 0.0
		if not visible:
			return
	var size := get_viewport_rect().size
	var cam := get_viewport().get_camera_2d()
	var center := cam.get_screen_center_position() if cam else Vector2.ZERO
	var rest: float = cam.rest_ground_y(size) if cam and cam.has_method("rest_ground_y") else size.y * 0.82
	if size != _size or absf(rest - _rest) > 2.0:
		_size = size
		_rest = rest
		# The whole picture above the ground fits on phones too, where the
		# ground lies much higher on the screen.
		_scale = clampf(rest / Backdrop.GROUND, 0.6, 2.0)
		_sky.queue_redraw()
	# Looking up (sky towers): the far layers sink slower than the near ones.
	# Counted from the ground here, so hills don't lift the horizon.
	var ground: float = cam.ground_height() if cam and cam.has_method("ground_height") else 0.0
	var rise := maxf(0.0, ground - center.y - 150.0) * (cam.zoom.x if cam else 1.0)
	# A world on its head, sky and all.
	scale.y = -1.0 if MapGen.upside != null else 1.0
	position.y = size.y if MapGen.upside != null else 0.0
	for i in _strips.size():
		var p: Dictionary = _photos[i]
		var w: float = float(p.width) * _scale
		_strips[i].scale = Vector2.ONE * _scale
		_strips[i].position = Vector2(-fposmod((center.x + MapGen.drift) * float(p.speed), w), _rest + rise * float(p.speed) * 0.8)
	for i in _layers.size():
		var factor: float = _defs[i][1]
		var period := Backdrop.PERIOD * _scale
		var off := fposmod((center.x + MapGen.drift) * factor + _t * float(_defs[i][2]), period)
		_layers[i].scale = Vector2.ONE * _scale
		_layers[i].position = Vector2(-off, _rest - Backdrop.GROUND * _scale + rise * factor * 0.8)
	if _beam:
		# The beam swings around the tower: long to the sides, short toward us.
		_beam.scale.x = sin(_t * 0.35)
		_beam.modulate.a = absf(_beam.scale.x)


func _draw_strip(ci: Node2D, p: Dictionary) -> void:
	var tex := FotoWorld.picture(p.file)
	var h: float = p.height
	if p == _photos[-1]:
		# The land of the nearest one ends a little above the edge of its picture.
		ci.draw_rect(Rect2(0, float(p.top) + h * 0.9, float(p.width) * 4.0, h * 0.11), DEEP.get(_skyline, DEEP.ruins))
	# (2 pixels on each side continue the other end.)
	var src := Rect2(2, 0, tex.get_width() - 4, tex.get_height())
	for i in 4:
		ci.draw_texture_rect_region(tex, Rect2(i * float(p.width), p.top, float(p.width) + 0.5, h), src)
	# What lies below the picture: seen in deep pits only.
	ci.draw_rect(Rect2(0, float(p.top) + h - 1.0, float(p.width) * 4.0, 1400), DEEP.get(_skyline, DEEP.ruins))


## The same region feels different in every act (as _tone does for the painted one).
func _mood() -> Color:
	if StageData.prologue:
		return Color(1.3, 1.3, 1.2)
	if _warped:
		return Color(0.62, 0.34, 0.9)
	match StoryData.act(GameState.stage):
		2:
			return Color(0.92, 0.72, 0.7)
		3:
			return Color(1.02, 1.06, 1.16)
	return Color.WHITE


func _draw_photo_sky(tex: Texture2D) -> void:
	var h := maxf(_rest, _size.y * 0.5) + 30.0
	var w := maxf(_size.x, h * tex.get_width() / tex.get_height())
	_sky.draw_texture_rect(tex, Rect2((_size.x - w) * 0.5, 0, w, h), false, _mood())
	var b := MeshBrush.new()
	b.smooth = true
	b.draw_rect(Rect2(0, h - 1.0, _size.x, _size.y), DEEP.get(_skyline, DEEP.ruins))
	var m := Vector2(_size.x * 0.75, h * 0.24)
	if _warped:
		b.glow(m, 210, 210, Color(0.8, 0.35, 1.0, 0.6))
		b.draw_circle(m, 54, Color(0.95, 0.7, 1.0))
		b.draw_circle(m, 50, Color(0, 0, 0.01))
	elif _skyline == "roofs":
		b.glow(m, 200, 200, Color(1.0, 0.75, 0.6, 0.3))
	elif _skyline == "masts":
		b.glow(m, 260, 260, Color(0.6, 0.82, 0.95, 0.5))
	elif _skyline == "towers":
		b.glow(Vector2(_size.x * 0.7, h * 0.4), 460, 460, Color(1.0, 0.9, 0.6, 0.6))
		b.glow(Vector2(_size.x * 0.7, h * 0.4), 90, 90, Color(1.0, 0.97, 0.85, 1.0))
	elif _skyline == "pines":
		b.glow(Vector2(_size.x * 0.62, h * 0.42), 560, 380, Color(0.95, 1.0, 0.75, 0.45))
	if _skyline == "ruins":
		_photo_rift(b, h)
	b.commit(_sky)
	if _skyline in ["roofs", "masts"] and not _warped and FotoWorld.picture("moon"):
		var r := 44.0
		_sky.draw_texture_rect(FotoWorld.picture("moon"), Rect2(m - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.75, 1.5, 1.25) if _skyline == "roofs" else Color(1.45, 1.65, 1.8))


## The rift for the rendered sky: frayed, and its light fades out softly.
func _photo_rift(b: MeshBrush, h: float) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 1.0
	const N := 90
	# How far out [share of the half width, color]; from the middle to nothing.
	const RINGS := [[0.0, Color(1, 0.97, 1, 1)], [0.35, Color(1.0, 0.9, 1.0, 1)], [0.7, Color(0.9, 0.55, 1.0, 1)], [1.0, Color(0.5, 0.16, 0.85, 0.9)], [1.5, Color(0.4, 0.12, 0.8, 0.34)], [4.2, Color(0.35, 0.1, 0.8, 0.0)]]
	for side: float in [-1.0, 1.0]:
		var last: Array[Vector2] = []
		for k in N + 1:
			var t := k / float(N)
			var at := Vector2(_size.x * lerpf(0.26, 1.04, t), h * (0.1 + 0.36 * t) + noise.get_noise_1d(t * 7.0) * 46.0 + noise.get_noise_1d(t * 31.0 + 50.0) * 12.0)
			var w := (sin(t * PI) * 25.0 + 1.0) * (1.0 + 0.55 * noise.get_noise_1d(t * 46.0 + 200.0 * side) + 0.3 * noise.get_noise_1d(t * 120.0 + 90.0 * side))
			var now: Array[Vector2] = []
			for r: Array in RINGS:
				now.append(at + Vector2(0, side * w * float(r[0])))
			if k > 0:
				for j in RINGS.size() - 1:
					b.draw_polygon(PackedVector2Array([last[j], now[j], now[j + 1], last[j + 1]]), PackedColorArray([RINGS[j][1], RINGS[j][1], RINGS[j + 1][1], RINGS[j + 1][1]]))
			last = now
			if k % 9 == 4:
				b.glow(at, 230, 150, Color(0.6, 0.25, 1.0, 0.16))
				var e := at + Vector2(0, side * w)
				for j in 6:
					var n := e + Vector2(noise.get_noise_1d(k * 3.0 + j * 1.7 + side) * 60.0, side * (12.0 + 10.0 * absf(noise.get_noise_1d(k + j * 2.3))))
					b.draw_line(e, n, Color(0.85, 0.6, 1.0, 0.75 - j * 0.12), 3.2 - j * 0.45)
					e = n


func _draw_sky() -> void:
	var photo := FotoWorld.picture(_skyline + "_sky") if not StageData.prologue else FotoWorld.picture("day_sky")
	if photo and not _photos.is_empty():
		_sky.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
		_draw_photo_sky(photo)
		return
	var b := MeshBrush.new()
	b.smooth = true
	Backdrop.draw_sky(b, _skyline, _size, _rest, _warped, StageData.prologue)
	b.tone(_tone.bind(true))
	b.commit(_sky)


func _draw_layer(layer: Node2D, which: String) -> void:
	var b := MeshBrush.new()
	b.smooth = true
	Backdrop.draw_layer(b, which)
	b.tone(_tone.bind(false))
	b.commit(layer, [Vector2(-Backdrop.PERIOD, 0), Vector2.ZERO, Vector2(Backdrop.PERIOD, 0)])


## The same region feels different in every act: II burns under a storm, III is
## clear, IV is the void's bad copy. The prologue lies in the morning sun.
func _tone(c: Color, sky: bool) -> Color:
	if StageData.prologue:
		if sky:
			return c
		return Color(c.lerp(Color(0.72, 0.84, 0.7), 0.34).lightened(0.05), c.a)
	if _warped:
		# Black sky, and shapes that are lighter than it: the wrong way round.
		var v := c.get_luminance()
		if sky:
			return Color(v * 0.42, v * 0.1, v * 0.55, c.a) if v < 0.75 else c
		return Color(0.1 + v * 0.75, 0.03 + v * 0.34, 0.17 + v * 0.95, c.a)
	match StoryData.act(GameState.stage):
		2:
			return Color(c.lerp(Color(c.get_luminance(), c.get_luminance() * 0.72, c.get_luminance() * 0.72), 0.4).darkened(0.14), c.a)
		3:
			return Color(c.lerp(Color(0.62, 0.72, 0.95), 0.14).lightened(0.05), c.a)
	return c


func _draw_beam() -> void:
	var a := Color(1.0, 0.93, 0.68, 0.42)
	var z := Color(a, 0.0)
	for side: float in [1.0]:
		_beam.draw_polygon(PackedVector2Array([Vector2(0, -7), Vector2(1100.0 * side, -120), Vector2(1100.0 * side, 90), Vector2(0, 7)]), PackedColorArray([a, z, z, a]))
