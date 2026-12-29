extends Node2D
## Mahlstrom: a spinning whirl with a dark eye that does NOT go through enemies.
##
## The first enemy it touches is pushed back and ground down: it takes
## `damage` every `tick`. Enemies standing behind it are pushed along
## (no damage). If the front one dies, the next one takes the damage, and
## so on. Heavy enemies slow the push down; bosses (and arena walls) stop
## the ball, which then keeps grinding on the spot until its flight is over.
## The flight ends after `range_px` of travel (or a time limit when stuck).
## explode_damage > 0 (mastery): explosion at the end.
##
## Elements (SkillData.RAS_ELEMENTS) change color, damage
## type and add effects. player == null: drawn only (partner's screen).

const MapObject := preload("res://scripts/world/objects/map_object.gd")

var player                  # owner (deal_damage, skills.explode); null = visual only
var dir := Vector2.RIGHT
var speed := 420.0
var range_px := 380.0
var radius := 24.0
var damage := 6.0           # per tick, on the front enemy
var tick := 0.1
var power := 1.0            # how far it was charged (versus counts with it)
var explode_damage := 0.0
var explode_radius := 95.0
var elements: Array = []
var stages := {}            # element -> 1..3 (GameState.ras_element_rank)
var tier := 0
## Mastery (MasteryData): Sog pulls enemies ahead onto the ball,
## Kettenexplosion adds a second, bigger explosion.
var pull := false
var explode_twice := false
## Bannstrudel (crossing) stuns, Fangwurzeln (Wurzelwacht) root what it lets go.
var stuns := false
var roots := false
const USED := ["rasengan"]
const PULL_RANGE := 190.0
const PULL_SPEED := 260.0

var _t := 0.0
var _travel := 0.0
var _tick_t := 0.0
var _caught: Array = []     # enemies pushed this frame (front first)
var _ever: Array = []       # everyone it pushed (for the end effects)
var _done := false
var _next_element := 0      # whose damage type the next tick uses
var _grind := 0.0           # > 0 while grinding a target (draw)
var _off := Vector2.ZERO    # flung off by an enemy: flies away, hits nothing
var _color := MasteryData.RAS_COLOR


func _ready() -> void:
	z_index = 30
	_color = SkillData.ras_color(elements)


func has_element(e: String) -> bool:
	return e in elements


func _rank(e: String) -> int:
	return int(stages.get(e, 1))


## Longest the ball may live: its range at full speed, plus grinding time
## when something blocks it.
func _max_time() -> float:
	return range_px / maxf(speed, 1.0) + 1.2


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or _done:
		return
	_t += delta
	_grind = maxf(0.0, _grind - delta)
	if _off != Vector2.ZERO:
		position += _off * delta
		queue_redraw()
		if _t >= _max_time():
			_finish()
		return
	var factor := _push_factor()
	var step := speed * factor * delta
	position += dir * step
	_travel += step
	_collect()
	_clamp_to_front()
	if dir.y > 0.0 and _touch_ground():
		return
	_push(factor)
	MapObject.strike(player, _touches_ball, dir.x, true)
	if pull and player:
		_pull_ahead()
	if player:
		_tick_t -= delta
		if _tick_t <= 0.0 and not _caught.is_empty():
			_tick_t = tick
			_hit_front()
	if _travel >= range_px or _t >= _max_time():
		_finish()
		return
	if GameFeel.on_screen(global_position, radius * 3.0):
		queue_redraw()


## Speed factor of the push: heavy enemies slow it, bosses stop it
## (earth still moves them a little, water ignores weight).
func _push_factor() -> float:
	if _caught.is_empty():
		return 1.0
	var e = _caught[0]
	if not is_instance_valid(e):
		return 1.0
	if _warded(e):
		return 0.0   # stands like a rock
	if _is_boss(e):
		if has_element("earth"):
			return minf(float(SkillData.RAS_ELEMENTS.earth.boss_push) + 0.1 * _rank("earth"), 0.8)
		return 0.0
	if has_element("water"):
		return 1.0
	return clampf(1.4 / float(e.data.get("weight", 1.0)), 0.35, 1.0)


static func _is_boss(e) -> bool:
	return String(e.data.get("ai", "")) == "boss"


## Somebody who wards the Mahlstrom: not moved, not ground down.
func _warded(e) -> bool:
	return e.wards_off(USED, player != null and player.is_clone)


func _alive(e) -> bool:
	return is_instance_valid(e) and e.has_method("hurtbox_rect") and e.ai != e.AI.DEAD


func _touches_ball(r: Rect2) -> bool:
	var c := global_position
	var q := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
	return q.distance_to(c) <= radius


## Who is pushed this frame: everything touching the ball, plus everything
## touching those (a whole line of enemies moves together). Sorted from the
## ball outwards, so _caught[0] is the one that takes the damage.
func _collect() -> void:
	_caught.clear()
	var all: Array = player.foes() if player else get_tree().get_nodes_in_group("enemies")
	var rest: Array = []
	for e in all:
		if not _alive(e):
			continue
		var r: Rect2 = e.hurtbox_rect()
		# Only what lies ahead of the ball's center (or right on it).
		if (r.get_center() - global_position).dot(dir) < -radius:
			continue
		if _touches_ball(r):
			_caught.append(e)
		else:
			rest.append(e)
	var i := 0
	while i < _caught.size() and not rest.is_empty():
		var box: Rect2 = _caught[i].hurtbox_rect().grow(8.0)
		for j in range(rest.size() - 1, -1, -1):
			if box.intersects(rest[j].hurtbox_rect()):
				_caught.append(rest[j])
				rest.remove_at(j)
		i += 1
	_caught.sort_custom(func(a, b) -> bool: return _near_edge(a) < _near_edge(b))
	for e in _caught:
		if not e in _ever:
			_ever.append(e)


## Distance (along the flight direction) of the enemy's nearest edge.
func _near_edge(e) -> float:
	var r: Rect2 = e.hurtbox_rect()
	var best := INF
	for p: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		best = minf(best, (p - global_position).dot(dir))
	return best


## The ball can't pass the front enemy: it sits a little inside it. When
## that enemy is blocked (boss, arena wall, terrain) the ball grinds on the
## spot. On the guest's screen enemies lag behind the host, so there the
## ball is only held back by bosses.
func _clamp_to_front() -> void:
	if _caught.is_empty():
		return
	var e = _caught[0]
	if e.net_puppet and not _is_boss(e) and not _warded(e):
		return
	# Sunk in by 65 % of its radius at most.
	var over := radius * 0.35 - _near_edge(e)
	if over > 0.0:
		position -= dir * over
		_travel = maxf(0.0, _travel - over * 0.5)   # blocked: range runs out slower


## Aimed down it reaches the ground: a diagonal ball rolls on along it, one
## thrown straight down bursts there (unless it is grinding someone).
## Returns true if the flight ended.
func _touch_ground() -> bool:
	var ground := MapGen.ground_at(position.x, position.y - 40.0)
	var y := ground - minf(radius * 0.6, 40.0)
	if not is_finite(ground) or position.y < y or position.y > ground + 60.0:
		return false
	position.y = y
	if absf(dir.x) > 0.1:
		dir = Vector2(signf(dir.x), 0.0)
	elif _caught.is_empty():
		_finish()
		return true
	return false


func _push(factor: float) -> void:
	if player == null or factor <= 0.0:
		return
	var v := dir * speed * factor
	for e in _caught:
		if _warded(e) or (_is_boss(e) and not has_element("earth")):
			continue
		e.rasengan_push(v)


## Sog: enemies in front of the ball are dragged toward it.
func _pull_ahead() -> void:
	for e in player.foes():
		if e in _caught or not _alive(e) or _is_boss(e) or _warded(e):
			continue
		var to: Vector2 = global_position - e.hurtbox_rect().get_center()
		if to.length() < radius + PULL_RANGE and to.dot(dir) < 0.0:
			e.rasengan_push(to.normalized() * PULL_SPEED)


## One grinding tick on the front enemy (+ element effects).
func _hit_front() -> void:
	var front = _caught[0]
	if not _alive(front):
		return
	_grind = 0.15
	var kb := dir * 40.0
	# Several elements take turns: every tick hits with the next one's damage
	# type. (One hit per tick, so five elements don't mean five times the
	# damage numbers and sounds.)
	var kind := ""
	if not elements.is_empty():
		kind = String(SkillData.RAS_ELEMENTS[elements[_next_element % elements.size()]].kind)
		_next_element += 1
	player.skills.hit_tag = "mahlstrom"
	player.skills.hit_power = power
	var done: int = player.deal_damage(front, damage, kb, "skill", false, kind, USED)
	player.skills.hit_tag = ""
	player.skills.hit_power = 1.0
	if done <= 0 and not VersusData.on():
		if _alive(front) and front.countered in ["deflect", "return"]:
			_thrown(front.countered)
		return
	if not _alive(front):
		return
	if has_element("fire") and front.has_method("apply_burn"):
		var fire: Dictionary = SkillData.RAS_ELEMENTS.fire
		# (a tapped ball hits harder but less often, see SHOT_TAP_TICK)
		var dps: float = damage * minf(1.0, MasteryData.RAS_TICK / tick) * (float(fire.burn) + float(fire.burn_rank) * (_rank("fire") - 1)) * front.damage_type_mult("fire")
		front.apply_burn(dps * player.stat("damage_mult"), 3.0)
	if has_element("earth") and "guard_broken" in front:
		front.guard_broken = maxf(front.guard_broken, 0.5)
		front.wear_ward(DefenseData.WEAR_BREAKER)
	if has_element("lightning"):
		var li: Dictionary = SkillData.RAS_ELEMENTS.lightning
		var part := damage * (float(li.chain) + float(li.chain_rank) * (_rank("lightning") - 1))
		for i in range(1, _caught.size()):
			if _alive(_caught[i]):
				player.deal_damage(_caught[i], part, dir * 20.0, "skill", false, "lightning", USED)


## The enemy flung it off, or threw it back (then its own whirl takes over).
func _thrown(countered: String) -> void:
	if countered == "return":
		_done = true
		GameFeel.hit_spark(global_position, -signf(dir.x), _color, 1.6)
		queue_free()
	else:
		player = null   # harmless from now on
		_off = Vector2(-signf(dir.x) * 0.55, -1.0).normalized() * 900.0
		_caught.clear()
		_grind = 0.0
		_t = _max_time() - 0.5


func _finish() -> void:
	if _done:
		return
	_done = true
	if player:
		for e in _ever:
			if not _alive(e) or _warded(e):
				continue
			if has_element("lightning"):
				e.stunned = maxf(e.stunned, float(SkillData.RAS_ELEMENTS.lightning.stun) + 0.25 * (_rank("lightning") - 1))
			if stuns:
				e.stunned = maxf(e.stunned, 0.4 if _is_boss(e) else 1.0)
			if roots:
				player.skills.root(e, 1.5)
			if has_element("water"):
				e.slowed = maxf(e.slowed, float(SkillData.RAS_ELEMENTS.water.slow) + 1.0 * (_rank("water") - 1))
		if explode_damage > 0.0:
			player.skills.explode(global_position, explode_radius, explode_damage, _color, 450.0, false, USED)
			if explode_twice:
				player.skills.explode_later(0.25, global_position, explode_radius * 1.4, explode_damage * 0.6, _color, USED)
		else:
			GameFeel.hit_spark(global_position, signf(dir.x), _color, 1.0)
	queue_free()


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _draw() -> void:
	var r := radius
	var c := _color
	var spin := _t * (30.0 if _grind <= 0.0 else 42.0)
	var fade := clampf((_max_time() - _t) / 0.15, 0.0, 1.0)
	# A whirl seen from above: long arms winding out of a dark eye.
	Ink.disc(self, Vector2.ZERO, r * 1.2, Color(c, 0.14 * fade))
	Ink.disc(self, Vector2.ZERO, r * 0.95, Color(c.darkened(0.55), 0.75 * fade))
	const ARMS := 5
	for i in ARMS:
		# With several elements every arm shows one element's color.
		var sc := c.lightened(0.15 if i % 2 == 0 else 0.5)
		if elements.size() >= 2:
			sc = SkillData.RAS_ELEMENTS[elements[i % elements.size()]].color
		var pts := PackedVector2Array()
		for k in 9:
			var q := k / 8.0
			pts.append(Vector2.from_angle(spin * 0.5 + i * TAU / ARMS - q * 2.3) * r * lerpf(0.28, 1.22, q))
		draw_polyline(pts.slice(4), Color(sc, 0.55 * fade), maxf(2.0, r * 0.1))
		draw_polyline(pts.slice(0, 6), Color(sc, 0.95 * fade), maxf(3.0, r * 0.2))
	draw_arc(Vector2.ZERO, r * 0.32, 0, TAU, 20, Color(c.lightened(0.7), fade), maxf(2.0, r * 0.08))
	Ink.disc(self, Vector2.ZERO, r * 0.28, Color(0.02, 0.07, 0.1, fade))
	for el: String in elements:
		draw_element(self, Vector2.ZERO, el, _rank(el), r, dir, spin, _t, fade)
	# Grinding: sparks flying off the front
	if _grind > 0.0:
		for i in 4:
			var a := atan2(dir.y, dir.x) + PI + randf_range(-1.2, 1.2)
			var p := dir * r * 0.9
			Ink.line(self, p, p + Vector2(cos(a), sin(a)) * randf_range(r * 0.4, r * 1.0), Color(c.lightened(0.6), 0.9), 2.0)


## One element around a whirl at `at`, stronger with every stage (1..3). Also
## used while the player still charges it (player.gd).
static func draw_element(ci: CanvasItem, at: Vector2, el: String, stage: int, r: float, dir: Vector2, spin: float, t: float, fade: float) -> void:
	var ec: Color = SkillData.RAS_ELEMENTS[el].color
	match el:
		"wind":
			# Loose gusts drawn past the ball: more, longer and in more rings.
			var n := 2 + 2 * stage
			for i in n:
				var a := spin * 0.35 + i * TAU / n
				var far := r * (1.3 + 0.12 * (i % 4))
				ci.draw_arc(at, far, a, a + 0.7 + 0.2 * stage, 8, Color(ec, 0.75 * fade), maxf(2.0, r * 0.07))
			if stage >= 2:
				for i in 3 * (stage - 1):
					var a := -spin * 0.22 + i * TAU / (3 * (stage - 1))
					ci.draw_arc(at, r * 1.75, a, a + 0.9, 8, Color(1, 1, 1, 0.7 * fade), maxf(2.0, r * 0.08))
			if stage >= 3:
				# Blades of air flying off the rim
				for i in 5:
					var out := Vector2.from_angle(spin * 0.35 + i * TAU / 5.0)
					var p := at + out * r * 1.55
					Ink.poly(ci, PackedVector2Array([p - out.orthogonal() * r * 0.85, p + out * r * 0.42, p + out.orthogonal() * r * 0.3]), Color(ec.lightened(0.5), 0.8 * fade))
		"fire":
			# Flickering flame tongues trailing behind; stage 3 burns all around.
			var back := atan2(-dir.y, -dir.x)
			var n: int = [6, 9, 16][stage - 1]
			var gap: float = [0.35, 0.33, TAU / 16.0][stage - 1]
			for i in n:
				var a := back + (i - (n - 1) * 0.5) * gap
				var behind := 0.5 + 0.5 * cos(a - back)
				var l := r * (0.9 + 0.5 * absf(sin(t * 18.0 + i * 1.7))) * (1.0 + 0.3 * (stage - 1)) * (lerpf(0.35, 1.0, behind) if stage == 3 else 1.0)
				var out := Vector2.from_angle(a)
				_flame(ci, at + out * r * 0.6, at + out * (r + l), maxf(2.5, r * 0.2), Color(ec, 0.75 * fade))
				if stage >= 2:   # hotter inside
					_flame(ci, at + out * r * 0.7, at + out * (r + l * 0.6), maxf(1.5, r * 0.11), Color(1.0, 0.85, 0.35, 0.85 * fade))
			Ink.disc(ci, at, r * (0.4 + 0.1 * stage), Color(1.0, 0.8, 0.3, 0.5 * fade))
			if stage >= 2:
				# Embers left behind
				for i in 5 * (stage - 1):
					var k := fmod(t * 2.2 + i * 0.37, 1.0)
					var p := at + Vector2.from_angle(back + sin(i * 2.4) * 0.8) * r * (1.4 + 2.0 * k)
					Ink.disc(ci, p, maxf(1.5, r * 0.1 * (1.0 - k)), Color(1.0, 0.75, 0.25, (1.0 - k) * fade))
		"lightning":
			# Zigzag arcs jumping off the surface: more, longer, then forked.
			for i in 1 + 2 * stage:
				var a := randf() * TAU
				var p := at + Vector2.from_angle(a) * r * 0.8
				var pts := PackedVector2Array([p])
				for k in 2 + stage:
					p += Vector2.from_angle(a) * r * 0.25 + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * r * 0.2
					pts.append(p)
				if stage >= 2:
					ci.draw_polyline(pts, Color(ec, 0.35 * fade), 3.0 + 1.5 * stage)
				ci.draw_polyline(pts, Color(ec.lightened(0.25 * (stage - 1)), 0.95 * fade), 1.5 + 0.5 * stage)
				if stage >= 3:
					var from := pts[2]
					ci.draw_polyline(PackedVector2Array([from, from + Vector2.from_angle(a + 0.7) * r * 0.35, from + Vector2.from_angle(a + 0.4) * r * 0.75]), Color(ec, 0.9 * fade), 2.0)
			if stage >= 3:
				ci.draw_arc(at, r * 1.35, 0.0, TAU, 28, Color(ec, 0.45 * fade), maxf(2.0, r * 0.06))
		"water":
			# Rings of water and orbiting drops, at last crests of foam.
			for k in stage:
				ci.draw_arc(at, r * (1.15 + 0.2 * k), 0.0, TAU, 28, Color(ec.lightened(0.15 * k), (0.5 - 0.08 * k) * fade), maxf(2.0, r * 0.12))
			var n := 3 + 2 * stage
			for i in n:
				var a := -spin * 0.6 + i * TAU / n
				Ink.disc(ci, at + Vector2.from_angle(a) * r * (1.15 + 0.17 * stage), maxf(2.5, r * (0.1 + 0.025 * stage)), Color(ec.lightened(0.3), 0.8 * fade))
			if stage >= 3:
				for i in 4:
					var a := -spin * 0.3 + i * TAU / 4.0
					var out := Vector2.from_angle(a)
					var p := at + out * r * 1.5
					Ink.poly(ci, PackedVector2Array([p - out.orthogonal() * r * 0.55, p + out * r * 0.42, p + out.orthogonal() * r * 0.3]), Color(ec.lightened(0.2), 0.75 * fade))
					ci.draw_line(p - out.orthogonal() * r * 0.5, p + out * r * 0.42, Color(0.9, 0.98, 1.0, 0.9 * fade), maxf(2.0, r * 0.07))
		"earth":
			# Rock chunks orbiting the ball: bigger, with glowing cracks, and a
			# second ring of them.
			var n := 3 + stage
			var s := maxf(4.0, r * (0.18 + 0.05 * stage))
			for i in n:
				_rock(ci, at + Vector2.from_angle(spin * 0.5 + i * TAU / n) * r * 1.2, s, ec, stage >= 2, fade)
			if stage >= 3:
				for i in 7:
					_rock(ci, at + Vector2.from_angle(-spin * 0.3 + i * TAU / 7.0) * r * 1.75, s * 0.55, ec.lightened(0.15), false, fade)


## A tongue of fire: thick near its root, pointed at the end.
static func _flame(ci: CanvasItem, from: Vector2, to: Vector2, w: float, c: Color) -> void:
	var side := (to - from).normalized().orthogonal() * w
	var belly := from.lerp(to, 0.3)
	Ink.poly(ci, PackedVector2Array([from, belly + side, to, belly - side]), c)


static func _rock(ci: CanvasItem, p: Vector2, s: float, c: Color, cracked: bool, fade: float) -> void:
	Ink.poly(ci, PackedVector2Array([p + Vector2(-s, -s * 0.6), p + Vector2(s * 0.8, -s), p + Vector2(s, s * 0.7), p + Vector2(-s * 0.7, s)]), Color(c, 0.9 * fade))
	if cracked:
		ci.draw_polyline(PackedVector2Array([p + Vector2(-s * 0.7, -s * 0.2), p + Vector2(0, s * 0.1), p + Vector2(s * 0.2, -s * 0.5), p + Vector2(s * 0.75, 0)]), Color(1.0, 0.75, 0.3, 0.95 * fade), maxf(1.5, s * 0.16))
