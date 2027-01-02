extends Node2D
## Ambient particles around the camera, one look per region: embers
## (Ascheheim), drizzle (Nebelhafen), dust (Sonnenfeste), leaves
## (Waldtempel), void motes (Himmelsriss). Cheap: a fixed set of dots that
## wrap around the visible area, drawn in front of the level.

const COUNT := 42

var style := "roofs"
var _p: Array[Vector3] = []   # x, y (0..1 of the view), phase
var _t := 0.0


func _ready() -> void:
	z_index = 30
	for i in COUNT:
		_p.append(Vector3(randf(), randf(), randf() * TAU))


func _process(delta: float) -> void:
	visible = not GameFeel.light
	if not visible:
		return
	_t += delta
	var drift := _drift()
	for i in _p.size():
		var v := _p[i]
		v.x = fposmod(v.x + (drift.x + sin(_t * 0.8 + v.z) * 0.02) * delta, 1.0)
		v.y = fposmod(v.y + drift.y * delta * (0.7 + 0.6 * fmod(v.z, 1.0)), 1.0)
		_p[i] = v
	queue_redraw()


func _drift() -> Vector2:
	match style:
		"masts":
			return Vector2(-0.12, 0.9)
		"towers":
			return Vector2(0.09, 0.01)
		"pines":
			return Vector2(0.04, 0.08)
		"ruins":
			return Vector2(0.0, -0.05)
	return Vector2(0.01, -0.07)


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var view := get_viewport_rect().size / cam.zoom
	var origin := cam.get_screen_center_position() - view * 0.5 - global_position
	for v in _p:
		var pos := origin + Vector2(v.x * view.x, v.y * view.y)
		var tw := 0.5 + 0.5 * sin(_t * 3.0 + v.z * 5.0)
		# Only rects: they batch into a single draw call (circles and lines
		# each cost their own).
		match style:
			"masts":
				Ink.rect(self, Rect2(pos, Vector2(1.2, 13)), Color(0.7, 0.8, 0.9, 0.25))
			"towers":
				Ink.disc(self, pos, 2.6, Color(1.0, 0.85, 0.55, 0.3 * tw))
			"pines":
				Ink.poly(self, PackedVector2Array([pos, pos + Vector2(5, -2 - 2 * tw), pos + Vector2(9, 0), pos + Vector2(4, 2 + tw)]), Color(0.36, 0.5, 0.2, 0.75))
			"ruins":
				var r := 3.0 + tw * 2.0
				Ink.disc(self, pos, r, Color(0.7, 0.45, 1.0, 0.2 + 0.34 * tw))
			_:
				Ink.disc(self, pos, 2.2 + tw * 1.4, Color(1.0, 0.5 + 0.3 * tw, 0.2, 0.2 + 0.34 * tw))
