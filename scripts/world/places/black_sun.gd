extends "res://scripts/world/places/place.gd"
## The black sun over a whole stretch. Every CYCLE seconds it opens its eye:
## whoever stands in the open loses life, friend and foe alike. Anything
## overhead gives shade: a roof, a cloth, a platform. Never kills the player.

const CYCLE := 13.0
const WARN := 2.4
const OPEN := 4.2
const BURN := 0.03           # share of the player's life per second
const FOES := 0.05
const REACH := 900.0
const STEP := 24.0

var _tick := 0.0
var _all: Array = []         # boxes that throw shade
var _covers: Array = []      # those around the camera
var _light: Node2D
var _sun: Node2D
var _warned := false


func _build() -> void:
	for r: Rect2 in MapGen.current.platforms + MapGen.current.get("solids", []):
		if r.end.x > x0 and r.position.x < x1:
			_all.append(r)
	_sun = _layer(-60, _paint_sun)
	_light = _layer(6, _paint_light)


## Seconds into the open eye, negative before.
func _phase() -> float:
	return fposmod(MapClock.now(), CYCLE) - (CYCLE - OPEN)


func _shade_over(at: Vector2) -> float:
	var low := -INF
	for r: Rect2 in _covers:
		if at.x > r.position.x - 6.0 and at.x < r.end.x + 6.0 and r.end.y < at.y - 20.0 and r.end.y > at.y - REACH:
			low = maxf(low, r.end.y)
	for m in get_tree().get_nodes_in_group("movers"):
		var b: Rect2 = m.box()
		if at.x > b.position.x - 6.0 and at.x < b.end.x + 6.0 and b.end.y < at.y - 20.0 and b.end.y > at.y - REACH:
			low = maxf(low, b.end.y)
	return low


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	MapClock.tick(delta)
	_t += delta
	var cam := get_viewport().get_camera_2d()
	if cam:
		var mid := cam.get_screen_center_position().x
		_covers = _all.filter(func(r: Rect2) -> bool: return r.end.x > mid - 1300.0 and r.position.x < mid + 1300.0)
	var p := _me()
	var k := _phase()
	_sun.queue_redraw()
	if k < -WARN:
		_warned = false
		if _light.visible:
			_light.visible = false
		return
	_light.visible = p != null
	_light.queue_redraw()
	if p == null:
		return
	if not _warned:
		_warned = true
		_tell("DIE SCHWARZE SONNE", "Such Schatten, wenn sie ihr Auge öffnet")
		Sfx.play("warning", 0.5)
	if k < 0.0:
		return
	_tick += delta
	if _tick < 0.25:
		return
	_tick = 0.0
	if not p.invulnerable and _shade_over(p.global_position) == -INF:
		_sting(p, BURN * 0.25)
		GameFeel.hit_spark(p.global_position + Vector2(0, -60), 0.0, Color(0.7, 0.3, 1.0), 0.8)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("hurtbox_rect") and e.ai != e.AI.DEAD and not e.type_key == "boss" and absf(e.global_position.x - p.global_position.x) < 1100.0 and _shade_over(e.global_position) == -INF:
			MapObject.hurt(e, FOES * 0.25, Vector2.ZERO)


func _paint_sun(b: MeshBrush) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var c := cam.get_screen_center_position() + Vector2(0.25, -0.305) * get_viewport_rect().size / cam.zoom.x
	var k := _phase()
	var open := clampf(1.0 + k / WARN, 0.0, 1.0) if k < 0.0 else 1.0
	b.glow(c, 330, 330, Color(0.75, 0.3, 1.0, 0.25 + 0.3 * open))
	for i in 20:
		var a := TAU * i / 20.0 + _t * 0.06
		var r := 104.0 + 14.0 * sin(_t * 1.7 + i * 2.1) + 34.0 * open
		b.draw_colored_polygon(PackedVector2Array([c + Vector2.from_angle(a - 0.13) * 78.0, c + Vector2.from_angle(a) * r, c + Vector2.from_angle(a + 0.13) * 78.0]), Color(0.95, 0.6, 0.4, 0.8))
	b.draw_circle(c, 84, Color(0.95, 0.62, 0.45))
	b.draw_circle(c, 78, Color(0.05, 0.01, 0.09))
	if open > 0.02:
		var h := 40.0 * open
		var pts := PackedVector2Array()
		for i in 13:
			pts.append(c + Vector2(-58.0 + 116.0 * i / 12.0, -h * sin(PI * i / 12.0)))
		for i in range(11, 0, -1):
			pts.append(c + Vector2(-58.0 + 116.0 * i / 12.0, h * sin(PI * i / 12.0)))
		b.draw_colored_polygon(pts, Color(0.85, 0.5, 1.0))
		b.draw_circle(c, minf(26.0, h * 0.8), Color(0.08, 0.0, 0.12))


## The light column by column down to whatever stops it.
func _paint_light(b: MeshBrush) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var k := _phase()
	var a := 0.12 + 0.05 * sin(_t * 14.0) if k < 0.0 else 0.34 * minf(1.0, k * 4.0) * minf(1.0, (OPEN - k) * 3.0)
	if Settings.reduce_flashes and k < 0.0:
		a = 0.12
	var half := get_viewport_rect().size.x / cam.zoom.x * 0.5 + 40.0
	var mid := cam.get_screen_center_position()
	var x := maxf(x0, floorf((mid.x - half) / STEP) * STEP)
	var c := Color(0.72, 0.34, 1.0)
	while x < minf(x1, mid.x + half):
		var fy := MapGen.floor_at(x + STEP * 0.5, mid.y)
		var shade := _shade_over(Vector2(x + STEP * 0.5, fy))
		var top := mid.y - 520.0
		var end := fy
		if shade > -INF:
			end = shade - 20.0
			# The highest roof stops it, not the lowest
			for r: Rect2 in _covers:
				if x + STEP * 0.5 > r.position.x and x + STEP * 0.5 < r.end.x and r.position.y < end and r.position.y > fy - REACH:
					end = r.position.y
		if end > top:
			b.grad(Rect2(x, top, STEP, end - top), Color(c, a * 0.4), Color(c, a))
			b.draw_rect(Rect2(x, end - 5, STEP, 5), Color(1.0, 0.8, 1.0, minf(1.0, a * 2.4)))
		x += STEP
