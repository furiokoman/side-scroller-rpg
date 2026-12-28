extends Node2D
## What the versus maps do on their own (VersusMaps `extras`), and what the
## modes put on them: the watchfires and the rift of Letzte Wacht.
##
## Everything runs on the clock of the match, so all devices see the same
## without a message. Every device lets it act on its own figures only.

const V := preload("res://data/versus_data.gd")
const HudSign := preload("res://scripts/versus/versus_hud.gd")

const BREAKER_SPEED := 950.0
const BREAKER_WARN := 1.6
const DOOR_STAND := 0.45
const SHIP_EVERY := 32.0             # one of the three goes down
const SHIP_WARN := 5.0
const SHIP_DOWN := 9.0               # stays under
const SHIP_MOVE := 4.0
const SHIP_DEPTH := 520.0
const WATER := 150.0

var match_node

var _t := 0.0
var _extras: Array = []
var _front: Node2D                   # drawn over the figures
var _hit_wave := -1                  # breaker that is running
var _caught := {}                    # figure -> true, by the running breaker
var _stood := {}                     # figure -> seconds in a door
var _door_rest := {}                 # figure -> seconds until the next door
var _ships: Array = []               # [{body, piece, no}]
var _warned := -1


func _ready() -> void:
	z_index = 1
	_extras = MapGen.current.get("extras", [])
	_front = Node2D.new()
	_front.z_index = 40
	_front.draw.connect(_draw_front)
	add_child(_front)
	for e: Dictionary in _extras:
		if e.kind == "ship":
			_build_ship(e)


func _figures() -> Array:
	return match_node.figures.values().filter(func(p: Variant) -> bool: return is_instance_valid(p) and not p.puppet and p.is_alive())


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	for s: Dictionary in _ships:
		_move_ship(s)
	for id: int in _door_rest.keys():
		_door_rest[id] -= delta
	if match_node.phase == "fight":
		for e: Dictionary in _extras:
			match String(e.kind):
				"breakers":
					_breakers(e)
				"throne":
					_throne(e, delta)
				"doors":
					_doors(e, delta)
				"mushroom":
					_mushroom(e)
				"rifts":
					_edges()
	queue_redraw()
	_front.queue_redraw()


# -- Sturmdeck: breakers -------------------------------------------------------------

## [number of the wave, seconds since it was announced]
func _breaker(e: Dictionary) -> Array:
	return [int(match_node.clock / e.every), fmod(match_node.clock, e.every) - (e.every - BREAKER_WARN - MapGen.current.length / BREAKER_SPEED)]


func _breakers(e: Dictionary) -> void:
	var b := _breaker(e)
	if b[1] < 0.0:
		return
	if _hit_wave != b[0]:
		_hit_wave = b[0]
		_caught.clear()
		Sfx.play("warning", 0.7)
	if b[1] < BREAKER_WARN:
		return
	var dir := 1.0 if b[0] % 2 == 0 else -1.0
	var x := _breaker_x(b, dir)
	for r in match_node.own_figures():
		var p = r.figure
		if _caught.has(p) or p.global_position.y < e.top or absf(p.global_position.x - x) > 60.0:
			continue
		_caught[p] = true
		match_node.effect(r, "shove", 0.0, Vector2(dir * 760.0, -260.0), "map")
		r.take_hit(40, Vector2(dir * 300.0, -120.0))


func _breaker_x(b: Array, dir: float) -> float:
	var way: float = (b[1] - BREAKER_WARN) * BREAKER_SPEED
	return way if dir > 0.0 else MapGen.current.length - way


# -- Throntreppe, Tempel der Türen, Riesenbaum, Himmel ---------------------------------

func _throne(e: Dictionary, delta: float) -> void:
	for p in _figures():
		if p.global_position.x > e.x0 and p.global_position.x < e.x1 and absf(p.global_position.y - e.y) < 30.0:
			p.add_overdrive(7.0 * delta)
			p.add_energy(8.0 * delta)


## Where the doors lead right now: number of a door -> number of the other end.
func door_pairs(e: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(V.running.seed) + int(match_node.clock / e.every) * 7919
	var order: Array = range(e.at.size())
	for i in range(order.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var keep: int = order[i]
		order[i] = order[k]
		order[k] = keep
	var out := {}
	for i in range(0, order.size() - 1, 2):
		out[order[i]] = order[i + 1]
		out[order[i + 1]] = order[i]
	return out


func _doors(e: Dictionary, delta: float) -> void:
	for p in _figures():
		var id: int = p.fighter
		var at := -1
		for i in e.at.size():
			if absf(p.global_position.x - e.at[i].x) < 26.0 and absf(p.global_position.y - e.at[i].y) < 8.0:
				at = i
		if at < 0 or absf(p.velocity.x) > 90.0 or _door_rest.get(id, 0.0) > 0.0 or p.state != p.State.NORMAL:
			_stood[id] = 0.0
			continue
		_stood[id] = _stood.get(id, 0.0) + delta
		if _stood[id] >= DOOR_STAND:
			_stood[id] = 0.0
			_door_rest[id] = 1.5
			_carry(p, e.at[door_pairs(e)[at]] + Vector2(0, -4))


func _mushroom(e: Dictionary) -> void:
	for p in _figures():
		var d: Vector2 = p.global_position - e.at
		if absf(d.x) < 46.0 and d.y > -44.0 and d.y < 12.0 and p.velocity.y >= 0.0 and p.state != p.State.DASH:
			p.throw_up(Vector2(p.velocity.x, -e.up))
			Sfx.play("jump", 0.6)


## Zerbrochener Himmel: out on the left, in on the right.
func _edges() -> void:
	for p in _figures():
		if _door_rest.get(p.fighter, 0.0) > 0.0:
			continue
		var x: float = p.global_position.x
		if x < 26.0 or x > MapGen.current.length - 26.0:
			_door_rest[p.fighter] = 1.2
			var to: float = MapGen.current.length - 60.0 if x < 26.0 else 60.0
			_carry(p, Vector2(to, minf(p.global_position.y, MapGen.floor_at(to) - 4.0)))


func _carry(p: Node, to: Vector2) -> void:
	for at: Vector2 in [p.global_position, to]:
		GameFeel.hit_spark(at + Vector2(0, -44), 0.0, Color(0.75, 0.55, 1.0), 2.0)
	p.global_position = to
	Sfx.play("dash", 0.6)
	if p == match_node.main.player:
		match_node.main.hud.blink()
		match_node.main.camera.snap()


# -- Sinkende Flotte -------------------------------------------------------------------

func _build_ship(e: Dictionary) -> void:
	var body := AnimatableBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.sync_to_physics = true
	_shape(body, Rect2(e.x0, e.y, e.x1 - e.x0, 60.0), false)
	var decks := []
	for m: Dictionary in _extras:
		if m.kind == "mast" and m.no == e.no:
			_shape(body, m.rect, true)
			decks.append(m.rect)
	body.z_index = -3
	body.draw.connect(_paint_ship.bind(body, e, decks))
	add_child(body)
	var piece := {}
	for g: Dictionary in MapGen.current.ground:
		if g.has("own") and is_equal_approx(g.x0, e.x0):
			piece = g
	_ships.append({"body": body, "piece": piece, "no": e.no})


func _shape(body: Node, r: Rect2, one_way: bool) -> void:
	var s := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = r.size
	s.shape = box
	s.position = r.get_center()
	s.one_way_collision = one_way
	body.add_child(s)


## Which ship is next and how far down it is: [number, 0 afloat .. 1 under, seconds until it goes].
func _sinking() -> Array:
	var c: float = match_node.clock
	var n := int(c / SHIP_EVERY)
	var k := fmod(c, SHIP_EVERY)
	var start := SHIP_EVERY - SHIP_DOWN - 2.0 * SHIP_MOVE
	var no := (n + int(V.running.seed)) % 3
	if k < start:
		return [no, 0.0, start - k]
	k -= start
	if k < SHIP_MOVE:
		return [no, smoothstep(0.0, 1.0, k / SHIP_MOVE), 0.0]
	return [no, 1.0 - smoothstep(0.0, 1.0, (k - SHIP_MOVE - SHIP_DOWN) / SHIP_MOVE), 0.0]


func ship_offset(no: int) -> float:
	var s := _sinking()
	return SHIP_DEPTH * s[1] if s[0] == no else 0.0


func _move_ship(s: Dictionary) -> void:
	var off := ship_offset(s.no)
	var sink := _sinking()
	if s.no == sink[0] and off == 0.0 and sink[2] < SHIP_WARN:
		off = sin(_t * 9.0) * 3.0
		var n := int(match_node.clock / SHIP_EVERY)
		if _warned != n and match_node.phase == "fight":
			_warned = n
			Sfx.play("warning", 0.6)
	else:
		off += sin(_t * 1.1 + s.no * 2.0) * 3.0
	s.body.position.y = off
	if s.piece.is_empty():
		return
	s.piece.y = off
	if off > 60.0:
		s.piece["gone"] = true
	else:
		s.piece.erase("gone")


func _paint_ship(ci: CanvasItem, e: Dictionary, decks: Array) -> void:
	var b := MeshBrush.new()
	var x0: float = e.x0
	var x1: float = e.x1
	var y: float = e.y
	var m := (x0 + x1) * 0.5
	var c: Color = [Color(0.34, 0.24, 0.18), Color(0.27, 0.22, 0.24), Color(0.24, 0.27, 0.28)][e.no]
	var d := c.darkened(0.45)
	b.draw_polygon(PackedVector2Array([Vector2(x0 - 50, y + 4), Vector2(x1 + 50, y + 4), Vector2(x1 - 40, y + 230), Vector2(x0 + 40, y + 230)]), PackedColorArray([c, c, d, d]))
	for k in 6:
		b.draw_line(Vector2(x0 - 38 + k * 14, y + 30 + k * 31), Vector2(x1 + 38 - k * 14, y + 30 + k * 31), d, 3.0)
	b.draw_rect(Rect2(x0 - 46, y + 14, x1 - x0 + 92, 9), Color(0.72, 0.5, 0.25))
	for k in int((x1 - x0) / 120.0):
		b.draw_circle(Vector2(x0 + 60 + k * 120, y + 70), 13, d.darkened(0.4))
		b.draw_circle(Vector2(x0 + 60 + k * 120, y + 70), 9, Color(1.0, 0.76, 0.4) if k % 3 else Color(0.1, 0.16, 0.2))
	b.grad(Rect2(x0, y, x1 - x0, 14), c.lightened(0.25), c)
	b.draw_rect(Rect2(x0, y, x1 - x0, 4), Color(0.76, 0.68, 0.54))
	for off: float in [-300.0, 300.0]:
		b.grad(Rect2(m + off - 9, y - 640, 18, 640), c.lightened(0.12), c)
		var sail := Color(0.62, 0.66, 0.66)
		b.draw_polygon(PackedVector2Array([Vector2(m + off - 130, y - 620), Vector2(m + off + 130, y - 620), Vector2(m + off + 150, y - 420), Vector2(m + off + 40, y - 390), Vector2(m + off - 60, y - 430), Vector2(m + off - 140, y - 400)]),
			PackedColorArray([sail.darkened(0.3), sail.darkened(0.3), sail.darkened(0.45), sail.darkened(0.5), sail.darkened(0.45), sail.darkened(0.45)]))
	for r: Rect2 in decks:
		b.draw_line(Vector2(r.position.x + 10, r.end.y), Vector2(r.position.x + 30, r.end.y + 46), d, 6.0)
		b.draw_line(Vector2(r.end.x - 10, r.end.y), Vector2(r.end.x - 30, r.end.y + 46), d, 6.0)
		b.grad(Rect2(r.position, Vector2(r.size.x, 14)), c.lightened(0.3), c)
		b.draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(0.76, 0.68, 0.54))
	b.commit(ci)


# -- the modes -----------------------------------------------------------------------

## A watchfire on a ship goes down with it.
func fire_at(i: int) -> Vector2:
	var at: Vector2 = MapGen.current.fires[i]
	for s: Dictionary in _ships:
		if not s.piece.is_empty() and at.x > s.piece.x0 and at.x < s.piece.x1:
			at.y += s.body.position.y
	return at


# -- drawing ---------------------------------------------------------------------------

func _draw() -> void:
	for e: Dictionary in _extras:
		match String(e.kind):
			"throne":
				var c := Color(1.0, 0.82, 0.35)
				for k in 5:
					var x := lerpf(e.x0 + 16.0, e.x1 - 16.0, k / 4.0)
					var h := 60.0 + 18.0 * sin(_t * 2.0 + k)
					draw_line(Vector2(x, e.y), Vector2(x, e.y - h), Color(c, 0.22), 12.0)
				draw_rect(Rect2(e.x0, e.y - 3, e.x1 - e.x0, 6), Color(c, 0.85))
				# The seat itself
				var m: float = (e.x0 + e.x1) * 0.5
				draw_rect(Rect2(m - 30, e.y - 34, 60, 34), Color(0.35, 0.26, 0.14))
				draw_rect(Rect2(m - 24, e.y - 104, 48, 74), Color(0.45, 0.34, 0.18))
				draw_colored_polygon(PackedVector2Array([Vector2(m - 30, e.y - 100), Vector2(m, e.y - 132), Vector2(m + 30, e.y - 100)]), c.darkened(0.2))
				draw_circle(Vector2(m, e.y - 106), 7.0, c)
			"doors":
				_draw_doors(e)
			"mushroom":
				var at: Vector2 = e.at
				draw_rect(Rect2(at.x - 10, at.y - 26, 20, 26), Color(0.86, 0.82, 0.72))
				var pts := PackedVector2Array()
				for k in 13:
					var a := PI + PI * k / 12.0
					pts.append(at + Vector2(cos(a) * 50.0, -22.0 + sin(a) * 26.0))
				draw_colored_polygon(pts, Color(0.8, 0.3, 0.42))
				for s: Vector2 in [Vector2(-24, -32), Vector2(4, -40), Vector2(27, -31)]:
					draw_circle(at + s, 5.0, Color(1.0, 0.9, 0.85))
				var up := fmod(_t * 60.0, 60.0)
				draw_polyline(PackedVector2Array([at + Vector2(-12, -58 - up), at + Vector2(0, -70 - up), at + Vector2(12, -58 - up)]), Color(1.0, 0.8, 0.85, 1.0 - up / 60.0), 4.0)
			"rifts":
				for x: float in [0.0, MapGen.current.length]:
					for k in 4:
						var w := 34.0 - k * 7.0 + sin(_t * 3.0 + k) * 4.0
						draw_rect(Rect2(x - w, -1400, w * 2.0, 2100), Color(0.62, 0.4, 1.0, 0.16 + 0.06 * k))
	if V.running.get("mode") == "fires":
		for i in match_node.fires.size():
			_draw_fire(i)


func _draw_doors(e: Dictionary) -> void:
	var pairs := door_pairs(e)
	var left: float = e.every - fmod(match_node.clock, e.every)
	for i in e.at.size():
		var at: Vector2 = e.at[i]
		var no := mini(i, pairs.get(i, i))
		var c: Color = V.COLORS[no % V.COLORS.size()]
		draw_rect(Rect2(at.x - 36, at.y - 106, 72, 106), Color(0.24, 0.2, 0.18))
		var a := 0.75 if left > 4.0 or Settings.reduce_flashes else 0.45 + 0.3 * sin(_t * 14.0)
		draw_rect(Rect2(at.x - 27, at.y - 96, 54, 96), Color(c.darkened(0.55), 0.95))
		for k in 3:
			var r := fmod(_t * 26.0 + k * 16.0, 48.0)
			draw_rect(Rect2(at.x - 27 + r * 0.5, at.y - 96 + r, 54 - r, 96 - r * 2.0), Color(c, a * 0.35 * (1.0 - r / 48.0)), false, 3.0)
		draw_rect(Rect2(at.x - 40, at.y - 114, 80, 10), c.darkened(0.2))
		# Doors that belong together carry the same number of dots.
		var dots := no % 4 + 1
		for k in dots:
			draw_circle(Vector2(at.x + (k - (dots - 1) * 0.5) * 13.0, at.y - 122.0), 4.5, c)


func _draw_fire(i: int) -> void:
	var f: Array = match_node.fires[i]
	var at := fire_at(i)
	var c: Color = V.TEAMS[f[0]].color if f[0] >= 0 else Color(0.65, 0.63, 0.7)
	draw_rect(Rect2(at.x - V.FIRE_REACH, at.y - 2, V.FIRE_REACH * 2.0, 4), Color(c, 0.6))
	var stone := Color(0.3, 0.27, 0.33)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-26, 0), at + Vector2(26, 0), at + Vector2(14, -18), at + Vector2(-14, -18)]), stone.darkened(0.4))
	draw_rect(Rect2(at.x - 9, at.y - 72, 18, 56), stone)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-32, -92), at + Vector2(32, -92), at + Vector2(18, -70), at + Vector2(-18, -70)]), stone.darkened(0.25))
	if f[0] >= 0:
		draw_circle(at + Vector2(0, -112), 46.0, Color(c, 0.12))
		for k in 5:
			var x := (k - 2) * 10.0
			var h := 44.0 + 14.0 * sin(_t * 9.0 + k * 1.9) - absf(x) * 0.8
			draw_colored_polygon(PackedVector2Array([at + Vector2(x - 9, -92), at + Vector2(x + 9, -92), at + Vector2(x + 3.0 * sin(_t * 7.0 + k), -92 - h)]), Color(c, 0.85) if k % 2 else Color(c.lightened(0.5), 0.8))
	# Ring: whose it becomes
	var ring := at + Vector2(0, -172)
	draw_arc(ring, 17.0, 0, TAU, 26, Color(0, 0, 0, 0.6), 7.0)
	if absf(f[1]) > 0.01:
		var pc: Color = V.TEAMS[0 if f[1] > 0.0 else 1].color
		draw_arc(ring, 17.0, -PI * 0.5, -PI * 0.5 + TAU * absf(f[1]), 26, pc, 5.0)
	if f[0] >= 0:
		HudSign.team_sign(self, f[0], ring, 9.0)


func _draw_front() -> void:
	if match_node.mode() == "last":
		var r: Vector2 = match_node.rift(match_node.clock)
		var wide: float = MapGen.current.length
		for side in 2:
			var x: float = r.x if side == 0 else r.y
			var s := -1.0 if side == 0 else 1.0
			if (side == 0 and x <= -40.0) or (side == 1 and x >= wide + 40.0):
				continue
			var far := x + s * 3000.0
			_front.draw_rect(Rect2(minf(x, far), -3000, 3000, 5000), Color(0.2, 0.05, 0.32, 0.55))
			for k in 5:
				var w := 10.0 + k * 12.0 + 5.0 * sin(_t * 4.0 + k)
				_front.draw_rect(Rect2(x if s > 0.0 else x - w, -3000, w, 5000), Color(0.72, 0.45, 1.0, 0.22))
	for e: Dictionary in _extras:
		if e.kind == "breakers" and match_node.phase == "fight":
			_draw_breaker(e)
	if not _ships.is_empty():
		_draw_sea()


func _draw_breaker(e: Dictionary) -> void:
	var b := _breaker(e)
	if b[1] < 0.0:
		return
	var dir := 1.0 if b[0] % 2 == 0 else -1.0
	if b[1] < BREAKER_WARN:
		var x: float = 40.0 if dir > 0.0 else MapGen.current.length - 40.0
		var a := 0.8 if Settings.reduce_flashes else 0.5 + 0.4 * sin(_t * 12.0)
		for k in 3:
			var p := Vector2(x + dir * k * 26.0, e.top + 34.0)
			_front.draw_polyline(PackedVector2Array([p + Vector2(-dir * 8, -16), p + Vector2(dir * 8, 0), p + Vector2(-dir * 8, 16)]), Color(0.7, 0.92, 1.0, a), 6.0)
		return
	var x := _breaker_x(b, dir)
	var pts := PackedVector2Array([Vector2(x - dir * 190.0, 30), Vector2(x - dir * 120.0, e.top * 0.7), Vector2(x - dir * 20.0, e.top - 18.0),
		Vector2(x + dir * 46.0, e.top + 6.0), Vector2(x + dir * 20.0, e.top * 0.5), Vector2(x + dir * 62.0, 30)])
	_front.draw_colored_polygon(pts, Color(0.16, 0.42, 0.52, 0.85))
	_front.draw_polyline(pts.slice(1, 5), Color(0.86, 0.97, 1.0, 0.95), 6.0)
	for k in 6:
		_front.draw_circle(Vector2(x + dir * (20.0 + 14.0 * sin(_t * 11.0 + k)), e.top + 8.0 + k * 13.0), 6.0, Color(0.9, 0.98, 1.0, 0.7))


func _draw_sea() -> void:
	var cam: Vector2 = match_node.main.camera.get_screen_center_position()
	var x := floorf((cam.x - 1300.0) / 50.0) * 50.0
	var end: float = cam.x + 1300.0
	while x < end:
		var a := WATER - 40.0 + sin(_t * 1.6 + x * 0.02) * 5.0
		var b := WATER - 40.0 + sin(_t * 1.6 + (x + 50.0) * 0.02) * 5.0
		_front.draw_colored_polygon(PackedVector2Array([Vector2(x, a), Vector2(x + 50, b), Vector2(x + 50, 760), Vector2(x, 760)]), Color(0.08, 0.25, 0.33, 0.85))
		_front.draw_line(Vector2(x, a), Vector2(x + 50, b), Color(0.75, 0.93, 0.98, 0.7), 3.0)
		x += 50.0
