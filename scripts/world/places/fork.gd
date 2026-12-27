extends "res://scripts/world/places/place.gd"
## A stretch where the path splits (MapGen._fork). Above: a run over the
## roofs, where light gates throw you across the gaps, the fastest way.
## Below: a tunnel with jets that cost a little life, and a walled-up room
## (objects/secret_wall.gd). All three ways meet again before the next wave,
## so in a co-op game nobody misses a fight, whoever takes which.

## Extra running speed a gate gives, and for how long: a single jump then
## carries to the middle of the next roof.
const RUSH := 210.0
const RUSH_TIME := 1.1
## Jets: one round, how long they blow, how long they announce it.
const CYCLE := 3.4
const BLOW := 0.8
const WARN := 0.7
const JET_W := 30.0
const STING := 0.05
const LIGHT := Color(1.0, 0.88, 0.5)
## Per region: what comes out of the floor.
const JETS := [Color(1.0, 0.5, 0.15), Color(0.55, 0.85, 1.0), Color(1.0, 0.85, 0.45), Color(0.6, 0.95, 0.4), Color(0.75, 0.45, 1.0)]
const LAMPS := [Color(1.0, 0.6, 0.25), Color(0.45, 0.85, 0.95), Color(1.0, 0.8, 0.4), Color(0.5, 1.0, 0.65), Color(0.75, 0.5, 1.0)]

var _region := 0
var _floor := 0.0
var _taken := {}
var _low_taken := {}
var _rush_t := 0.0
var _rush_dir := 1.0
var _sting_t := 0.0
var _things: Node2D


func _build() -> void:
	_region = MapGen.region(GameState.stage)
	_floor = y + MapGen.DEEP
	_layer(-2, _paint_tunnel)
	_layer(-1, _paint_signs)
	_things = _layer(3, _paint_things)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	_t += delta
	_sting_t = maxf(0.0, _sting_t - delta)
	_things.queue_redraw()
	var p := _me(200.0)
	if p == null:
		_rush_t = 0.0
		return
	var c: Vector2 = p.global_position + Vector2(0, -42)
	_rush_t = maxf(0.0, _rush_t - delta)
	for g: Vector2 in place.gates:
		if absf(c.x - g.x) < 34.0 and absf(c.y - g.y) < 70.0 and absf(p.velocity.x) > 60.0:
			if _rush_t < RUSH_TIME - 0.3:
				Sfx.play("dash", 1.3)
				GameFeel.hit_spark(g, signf(p.velocity.x), LIGHT, 1.4)
			_rush_t = RUSH_TIME
			_rush_dir = signf(p.velocity.x)
	if _rush_t > 0.0 and p.velocity.x * _rush_dir > 0.0:
		p.env_push = _rush_dir * RUSH
		p.env_push_t = maxf(p.env_push_t, 0.1)
	_collect(p, c, place.high, _taken)
	_collect(p, c, place.low, _low_taken)
	if _sting_t <= 0.0 and p.global_position.y > y + 60.0 and not p.invulnerable:
		for i in place.vents.size():
			if _jet(i) > 0.5 and absf(p.global_position.x - float(place.vents[i])) < JET_W + 12.0:
				_sting_t = 1.0
				_sting(p, STING)
				p.velocity = Vector2((-1.0 if p.global_position.x < float(place.vents[i]) else 1.0) * 320.0, -220.0)
				Sfx.play("hurt", 1.1)
				GameFeel.hit_spark(c, 0.0, JETS[_region], 1.4)


func _collect(p: Node, c: Vector2, motes: Array, taken: Dictionary) -> void:
	for i in motes.size():
		if taken.has(i) or c.distance_to(motes[i]) > 66.0:
			continue
		taken[i] = true
		p.add_energy(4.0)
		p.heal(p.stats.max_hp * 0.01)
		Sfx.play("orb", 1.0 + 0.03 * taken.size())
		if taken.size() == motes.size() and motes == place.high:
			GameFeel.text_popup(p.global_position + Vector2(0, -110), "Perfekter Lauf!", LIGHT)
			var main := get_tree().current_scene
			if main and main.has_method("_on_xp_collected"):
				main._on_xp_collected(int(round(10.0 * GameState.enemy_mult())))


## Jet number i: 0 = quiet, below 0.5 = it announces itself, above = it blows.
func _jet(i: int) -> float:
	var t := fmod(_t + i * CYCLE * 0.37, CYCLE)
	if t < BLOW:
		return 1.0
	return 0.3 if t > CYCLE - WARN else 0.0


# -- picture ---------------------------------------------------------------------

func _paint_tunnel(b: MeshBrush) -> void:
	var a: float = place.hole
	var e: float = float(place.out) + 230.0
	var dark := ground.darkened(0.72)
	b.grad(Rect2(a, y, e - a, MapGen.DEEP), dark.lightened(0.02), dark.lightened(0.1))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x0)
	var lamp: Color = LAMPS[_region]
	var top := y + MapGen.SLAB
	var x := a + 60.0
	while x < e - 60.0:
		match _region:
			0, 2:   # vaults: arches of brick
				var stone := ground.darkened(0.5)
				b.draw_rect(Rect2(x - 13, top, 26, _floor - top), stone)
				b.draw_rect(Rect2(x - 13, top, 5, _floor - top), stone.lightened(0.12))
				for k in 6:
					b.draw_rect(Rect2(x - 13, top + 14 + k * 34, 26, 2), stone.darkened(0.4))
				for k in 7:
					var u := k / 6.0
					b.draw_rect(Rect2(x + 14 + u * 150, top + 34.0 * absf(u * 2.0 - 1.0) ** 2.0, 26, 15), stone.darkened(0.12 * (k % 2)))
			1:   # the hold of the harbor: beams, wet stone
				b.draw_rect(Rect2(x - 10, top, 20, _floor - top), Color(0.17, 0.14, 0.13))
				b.draw_rect(Rect2(x - 10, top, 4, _floor - top), Color(0.27, 0.24, 0.22))
				b.draw_line(Vector2(x, top + 46), Vector2(x + 62, top + 4), Color(0.17, 0.14, 0.13), 11.0)
				b.draw_line(Vector2(x, top + 46), Vector2(x - 62, top + 4), Color(0.17, 0.14, 0.13), 11.0)
				b.draw_line(Vector2(x + 96, top), Vector2(x + 96, top + rng.randf_range(60, 150)), Color(0.35, 0.55, 0.6, 0.35), 3.0)
			3:   # between roots
				for r in 3:
					var p := Vector2(x + rng.randf_range(-40, 90), top - 4)
					var w := rng.randf_range(9, 17)
					for k in 5:
						var q := p + Vector2(rng.randf_range(-30, 30), rng.randf_range(26, 48))
						b.draw_line(p, q, Color(0.2, 0.14, 0.1).lightened(0.04 * r), w)
						p = q
						w *= 0.72
				var m := Vector2(x + rng.randf_range(20, 110), _floor)
				for k in 3:
					var s := rng.randf_range(0.6, 1.2)
					var at := m + Vector2(k * 17 - 17, 0)
					b.draw_rect(Rect2(at.x - 2, at.y - 18 * s, 4, 18 * s), Color(0.7, 0.85, 0.75))
					b.draw_colored_polygon(PackedVector2Array([at + Vector2(-11, -17) * s, at + Vector2(-6, -27) * s, at + Vector2(6, -27) * s, at + Vector2(11, -17) * s]), lamp.darkened(0.15))
			_:   # crystals of the rift
				for k in 3:
					var at := Vector2(x + rng.randf_range(-50, 100), _floor if k < 2 else top)
					var h := rng.randf_range(34, 96) * (-1.0 if k < 2 else 1.0)
					var lean := rng.randf_range(-16, 16)
					b.draw_colored_polygon(PackedVector2Array([at + Vector2(-10, 0), at + Vector2(10, 0), at + Vector2(lean + 4, h * 0.8), at + Vector2(lean, h)]), Color(0.45, 0.26, 0.72))
					b.draw_colored_polygon(PackedVector2Array([at + Vector2(-10, 0), at + Vector2(-2, 0), at + Vector2(lean, h)]), Color(0.66, 0.46, 0.95))
		# Every other bay has light.
		if int((x - a) / 190.0) % 2 == 0:
			var at := Vector2(x + 95.0, top + 62.0)
			b.glow(at, 170, 125, Color(lamp, 0.34))
			if _region < 3:
				b.draw_line(Vector2(at.x, top), at, Color(0.1, 0.08, 0.08), 3.0)
				b.draw_rect(Rect2(at.x - 7, at.y - 3, 14, 18), Color(0.12, 0.09, 0.08))
				b.draw_rect(Rect2(at.x - 4, at.y, 8, 12), lamp.lightened(0.4))
		x += 190.0
	# Grates over the jets.
	for v: float in place.vents:
		b.draw_rect(Rect2(v - JET_W - 6, _floor - 5, JET_W * 2 + 12, 6), ground.darkened(0.55))
	# Daylight falls through the hole.
	var hx: float = place.hole
	b.draw_polygon(PackedVector2Array([Vector2(hx + 8, y), Vector2(hx + 172, y), Vector2(hx + 210, _floor), Vector2(hx + 34, _floor)]),
		PackedColorArray([Color(1, 0.95, 0.8, 0.17), Color(1, 0.95, 0.8, 0.17), Color(1, 0.95, 0.8, 0.0), Color(1, 0.95, 0.8, 0.0)]))


## Signposts: one board up, one board down.
func _paint_signs(b: MeshBrush) -> void:
	var wood := Color(0.42, 0.3, 0.2)
	for s: Array in [[x0 + 22.0, -1.0], [float(place.hole) - 26.0, 1.0]]:
		var at := Vector2(s[0], y)
		b.draw_rect(Rect2(at.x - 4, at.y - 74, 8, 76), wood.darkened(0.4))
		b.grad(Rect2(at.x - 21, at.y - 92, 42, 38), wood.lightened(0.15), wood.darkened(0.15))
		var d: float = s[1]
		var m := at + Vector2(0, -73)
		b.draw_rect(Rect2(m.x - 3, m.y - 11, 6, 20), Color(1, 0.93, 0.72))
		b.draw_colored_polygon(PackedVector2Array([m + Vector2(-11, d * 2), m + Vector2(11, d * 2), m + Vector2(0, d * 14)]), Color(1, 0.93, 0.72))


func _paint_things(b: MeshBrush) -> void:
	var calm := Settings.reduce_flashes
	for g: Vector2 in place.gates:
		var pulse := 0.5 if calm else 0.5 + 0.5 * sin(_t * 4.0 + g.x)
		b.glow(g, 46, 88, Color(LIGHT, 0.22 + 0.1 * pulse))
		var last := Vector2.ZERO
		for k in 19:
			var a := TAU * k / 18.0
			var q := g + Vector2(cos(a) * 17.0, sin(a) * 60.0)
			if k > 0:
				b.draw_line(last, q, Color(LIGHT.lightened(0.35), 0.75 + 0.25 * pulse), 4.0)
			last = q
		for k in 3:
			var u := fmod(_t * 1.6 + k / 3.0, 1.0)
			var tip := g + Vector2(-26.0 + 70.0 * u, 0)
			var c := Color(1, 0.95, 0.7, sin(u * PI) * 0.8)
			b.draw_line(tip + Vector2(-12, -14), tip, c, 4.0)
			b.draw_line(tip + Vector2(-12, 14), tip, c, 4.0)
	_motes(b, place.high, _taken, LIGHT)
	_motes(b, place.low, _low_taken, LAMPS[_region].lightened(0.3))
	var col: Color = JETS[_region]
	for i in place.vents.size():
		var v := Vector2(place.vents[i], _floor)
		var j := _jet(i)
		if j <= 0.0:
			continue
		if j < 0.5:
			for k in 5:
				var u := fmod(_t * 2.0 + k * 0.2, 1.0)
				b.draw_circle(v + Vector2(sin(k * 5.0 + _t * 3.0) * 20.0, -8.0 - u * 46.0), 4.0 * (1.0 - u) + 1.0, Color(col, 0.7 * (1.0 - u)))
			continue
		var h := MapGen.DEEP - MapGen.SLAB - 10.0
		b.glow(v + Vector2(0, -h * 0.4), 90, h * 0.7, Color(col, 0.35))
		for k in 7:
			var sway := 0.0 if calm else sin(_t * 17.0 + k * 1.9) * 9.0
			_flame(b, v + Vector2(-24.0 + k * 8.0, 0), 13.0, h * (0.7 + 0.3 * absf(sin(k * 2.3 + _t * 9.0))), Color(col.lightened(0.12 * (k % 3)), 0.8), sway)
		_flame(b, v, 11.0, h * 0.8, Color(col.lightened(0.7), 0.9), 0.0)


func _motes(b: MeshBrush, motes: Array, taken: Dictionary, c: Color) -> void:
	for i in motes.size():
		if taken.has(i):
			continue
		var at: Vector2 = motes[i] + Vector2(0, sin(_t * 3.0 + i) * 4.0)
		b.glow(at, 26, 26, Color(c, 0.5))
		b.draw_circle(at, 6.0, c.lightened(0.5))
