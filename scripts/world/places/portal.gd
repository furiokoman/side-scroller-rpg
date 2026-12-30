extends "res://scripts/world/places/place.gd"
## A way to somewhere else on the map: a door between two rooms or a tear in
## the air between two stretches. Stand at it and press
## the "use" button to come out at `to`: walking past never takes you in.
## Opens once the group before number `after` is beaten, or the groups of `all`
## (or with open() when it has a `lock`).
##   look  "door" (default), "rift", "well"
##   until shut again once the group before this number is beaten

const COOL := 0.9

var _look := "door"
var _to := Vector2.ZERO
var _was_open := false
var _forced := false
var _art: Node2D
var _sign: Node2D
static var _last_use := -10.0


func _build() -> void:
	_look = String(place.get("look", "door"))
	_to = place.to
	_last_use = -10.0
	if place.has("lock"):
		add_to_group("gate_%s" % place.lock)
	_was_open = is_open()
	if _look != "rift" and _look != "turn":
		_layer(-1, _paint_frame)
	_art = _layer(-1, _paint_way)
	_sign = Node2D.new()
	_sign.position = Vector2((x0 + x1) * 0.5, y - 206.0)
	_sign.z_index = 50
	_sign.visible = false
	_sign.draw.connect(_draw_sign)
	add_child(_sign)


func is_open() -> bool:
	return _forced if place.has("lock") else MapGen.leads_on(place)


func open(_quiet := false) -> void:
	_forced = true


func _physics_process(delta: float) -> void:
	# (Time stands still for a moment at a hit: a press then must not get lost.)
	if is_instance_valid(_guest) and _guest.inp.is_action_just_pressed("use"):
		_wish = 0.2
	if delta <= 0.0:
		return
	var now := is_open()
	if now != _was_open:
		_was_open = now
		_art.queue_redraw()
		if now and _awake():
			Sfx.play("levelup", 0.7)
	_at_hand(_reached_by() if now and _awake() else null)
	if not now or not _awake():
		return
	_t += delta
	if _look == "rift":
		_art.queue_redraw()
	_wish -= delta
	if _guest == null or _wish <= 0.0:
		return
	if Engine.get_physics_frames() / 60.0 - _last_use < COOL:
		return
	_last_use = Engine.get_physics_frames() / 60.0
	_wish = 0.0
	var p := _guest
	_at_hand(null)
	_go(p)


var _guest: Node2D         # the player standing at it
var _wish := 0.0           # "use" was pressed: seconds left to go through

func _reached_by() -> Node2D:
	var p := _me()
	return null if p == null or p.global_position.y > y + 30.0 or p.global_position.y < y - 150.0 else p


## Shows the button to press, here and on the touch controls (`door`).
func _at_hand(p: Node2D) -> void:
	if is_instance_valid(_guest) and _guest != p and _guest.door == self:
		_guest.door = null
	_guest = p
	_sign.visible = p != null
	if p:
		p.door = self
		_sign.queue_redraw()


func _draw_sign() -> void:
	var font := ThemeDB.fallback_font
	var key := SkillData.key_label("use")
	var text := Lang.t("Eintreten") if _look in ["door", "well"] else Lang.t("Weitergehen")
	var kw := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 16.0
	var w := kw + font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 24.0
	var gold := Color(1.0, 0.85, 0.4)
	_sign.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, MapGen.text_y()) * Settings.ui_scale)
	var r := Rect2(-w * 0.5, -17, w, 34)
	_sign.draw_rect(r, Color(0.05, 0.05, 0.1, 0.85))
	var cap := Rect2(r.position + Vector2(6, 5), Vector2(kw, 24))
	_sign.draw_rect(cap, Color(gold, 0.25))
	_sign.draw_rect(cap, Color(gold, 0.95), false, 2.0)
	_sign.draw_string(font, r.position + Vector2(14, 23), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	_sign.draw_string(font, r.position + Vector2(kw + 14, 23), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.95, 0.85))


func _go(p: Node2D) -> void:
	Sfx.play("dash", 0.8)
	p.global_position = _to + Vector2(0, -4)
	p.velocity = Vector2.ZERO
	p._safe_pos = _to
	p._has_safe = true
	var cam := get_viewport().get_camera_2d()
	if cam and cam.has_method("snap"):
		cam.snap()
	GameFeel.hit_spark(_to + Vector2(0, -50), 0.0, Color(0.75, 0.55, 1.0) if _look == "rift" else Color(1.0, 0.85, 0.55), 1.8)
	var main := get_tree().current_scene
	if main and main.get("hud") and main.hud.has_method("blink"):
		main.hud.blink()


func _paint_frame(b: MeshBrush) -> void:
	var c := ground.lightened(0.22)
	var m := (x0 + x1) * 0.5
	b.grad(Rect2(m - 62, y - 168, 124, 168), c, c.darkened(0.3))
	b.draw_rect(Rect2(m - 70, y - 176, 140, 14), edge.darkened(0.1))
	b.draw_rect(Rect2(m - 70, y - 176, 140, 4), edge.lightened(0.25))
	b.draw_circle(Vector2(m, y - 169), 8, Color(1.0, 0.83, 0.4))


func _paint_way(b: MeshBrush) -> void:
	var m := (x0 + x1) * 0.5
	if _look == "rift":
		if not is_open():
			b.draw_line(Vector2(m, y - 150), Vector2(m + 6, y - 40), Color(0.7, 0.45, 1.0, 0.5), 3.0)
			return
		var s := 1.0 + 0.06 * sin(_t * 2.6)
		b.glow(Vector2(m, y - 92), 150 * s, 150 * s, Color(0.62, 0.35, 1.0, 0.45))
		var pts := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in 18:
			var a := TAU * i / 18.0
			var j := 1.0 + 0.16 * sin(i * 2.7 + _t * 3.0)
			pts.append(Vector2(m, y - 92) + Vector2(cos(a) * 44.0, sin(a) * 90.0) * j)
			inner.append(Vector2(m, y - 92) + Vector2(cos(a) * 32.0, sin(a) * 76.0) * j)
		b.draw_colored_polygon(pts, Color(0.88, 0.68, 1.0, 0.95))
		b.draw_colored_polygon(inner, Color(0.1, 0.03, 0.2))
		for i in 5:
			var k := fmod(_t * 0.5 + i * 0.2, 1.0)
			b.draw_circle(Vector2(m + sin(i * 2.1) * 26.0 * (1.0 - k), y - 92 + cos(i * 1.7) * 60.0 * (1.0 - k)), 3.0, Color(0.9, 0.75, 1.0, k))
		return
	if _look == "turn":
		# The stair goes on behind the tower.
		if is_open():
			b.grad(Rect2(m - 40, y - 190, 120, 190), Color(1.0, 0.9, 0.6, 0.0), Color(1.0, 0.86, 0.5, 0.45))
			for i in 3:
				b.draw_polyline(PackedVector2Array([Vector2(m - 26 + i * 22, y - 96), Vector2(m - 12 + i * 22, y - 80), Vector2(m - 26 + i * 22, y - 64)]), Color(1.0, 0.95, 0.75, 0.9), 5.0)
		return
	var open_now := is_open()
	var hole := Color(0.05, 0.03, 0.06)
	b.draw_rect(Rect2(m - 44, y - 146, 88, 146), hole)
	if open_now:
		b.glow(Vector2(m, y - 60), 90, 100, Color(1.0, 0.8, 0.45, 0.4))
		b.grad(Rect2(m - 40, y - 142, 80, 142), Color(0.55, 0.42, 0.25, 0.3), Color(1.0, 0.82, 0.5, 0.85))
	else:
		var wood := Color(0.3, 0.2, 0.15)
		for i in 4:
			b.grad(Rect2(m - 42 + i * 21, y - 144, 20, 144), wood.lightened(0.05 * (i % 2)), wood.darkened(0.3))
		for py: float in [y - 116, y - 40]:
			b.draw_rect(Rect2(m - 42, py, 84, 8), Color(0.4, 0.4, 0.45))
		b.draw_circle(Vector2(m + 26, y - 76), 5, Color(0.9, 0.7, 0.35))
