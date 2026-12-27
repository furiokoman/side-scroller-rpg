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


func _ready() -> void:
	_warped = StoryData.is_warped(GameState.stage)
	_skyline = String(StageData.theme(GameState.stage).skyline)
	if not Backdrop.LAYERS.has(_skyline):
		_skyline = "roofs"
	_sky = Node2D.new()
	_sky.draw.connect(_draw_sky)
	add_child(_sky)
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


func _process(delta: float) -> void:
	_t += delta
	modulate = Color(0.4, 0.4, 0.4) if Settings.dim_background else Color.WHITE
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
	var rise := maxf(0.0, ground - center.y - 150.0) * (cam.zoom.y if cam else 1.0)
	for i in _layers.size():
		var factor: float = _defs[i][1]
		var period := Backdrop.PERIOD * _scale
		var off := fposmod(center.x * factor + _t * float(_defs[i][2]), period)
		_layers[i].scale = Vector2.ONE * _scale
		_layers[i].position = Vector2(-off, _rest - Backdrop.GROUND * _scale + rise * factor * 0.8)
	if _beam:
		# The beam swings around the tower: long to the sides, short toward us.
		_beam.scale.x = sin(_t * 0.35)
		_beam.modulate.a = absf(_beam.scale.x)


func _draw_sky() -> void:
	var b := MeshBrush.new()
	Backdrop.draw_sky(b, _skyline, _size, _rest, _warped, StageData.prologue)
	b.tone(_tone.bind(true))
	b.commit(_sky)


func _draw_layer(layer: Node2D, which: String) -> void:
	var b := MeshBrush.new()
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
