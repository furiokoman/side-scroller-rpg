extends Node2D
## The player in the photo look: pictures of FotoBank ("hero" with the sword,
## "hero_f" with bare fists) below the effects of the forms. Hangs on every
## player (partner and shadow clones too); who.gd keeps drawing what lies behind
## the body, this node draws the body, its child the light in front of it.

const SHADER := preload("res://foto/hero.gdshader")
const STRIDE := 205.0       # ground covered by one run cycle
const STEPS := 14

var who: Node2D
var fig: FotoBank.Fig
var front := Node2D.new()
var _mat := ShaderMaterial.new()
var _run := 0.0
var _shot_t := 99.0
var _dead_t := 0.0
var _hurt_t := 0.0
var _was_charging := false
var _air := 0.0
var _l := ["idle", 0.0, true]


func _ready() -> void:
	_mat.shader = SHADER
	material = _mat
	front.name = "Front"
	add_child(front)
	front.draw.connect(_draw_front)


func _physics_process(delta: float) -> void:
	_run += absf(who.velocity.x) * delta / STRIDE
	_shot_t += delta
	_hurt_t = _hurt_t + delta if who.state == who.State.HURT else 0.0
	_dead_t = _dead_t + delta if who.state == who.State.DEAD else 0.0
	var busy: bool = _charging()
	if _was_charging and not busy and who.state == who.State.NORMAL:
		_shot_t = 0.0
	_was_charging = busy
	_air = 0.0 if who._floor() else _air + delta


func _charging() -> bool:
	return who.charging or (who.skills != null and who.skills.charge_t >= 0.0)


## Called by the player while it draws itself.
func show_body(hidden_now: bool) -> void:
	visible = not hidden_now
	if hidden_now:
		return
	fig = FotoBank.fig("hero_f" if who.is_fist() else "hero")
	_l = look()
	queue_redraw()
	front.queue_redraw()


## Which picture: [animation, 0..1, loops].
func look() -> Array:
	var s: Node = who.skills
	if who.state == who.State.DEAD:
		return ["die", _dead_t / 0.9, false]
	if who.state == who.State.HURT:
		return ["hurt", _hurt_t / 0.28, false]
	if who.state == who.State.DASH:
		return ["dash", 0.0, false]
	if who.state == who.State.ATTACK:
		var m: Dictionary = who._move()
		var n := 4 if who.is_fist() else 3
		return ["atk%d" % (mini(who._combo_index, n - 1) + 1), who._attack_time / (m.startup + m.active + m.recovery), false]
	if s and s.powering_up():
		return ["power", who._anim / 0.4, true]
	if s and s.beam_on:
		return ["cast", 0.45, false]
	if who.guard and who.guard.active:
		return ["block", 0.0, false]
	if _charging():
		return ["charge" if s.charge_skill == "getsuga" else "castc", who._anim / 0.6, true]
	if _shot_t < 0.26:
		return ["atk1", 0.2 + 0.8 * _shot_t / 0.26, false] if s and s.charge_skill == "getsuga" and not who.is_fist() else ["cast", 0.3 + 0.7 * _shot_t / 0.26, false]
	if _air > 0.03:
		return ["jump", clampf(0.5 + who.velocity.y / 1300.0, 0.0, 0.99), false]
	if absf(who.velocity.x) > 30.0:
		return ["run", _run, true]
	return ["idle", who._anim / 1.8, true]


func at(spot: int) -> Vector2:
	return fig.spot(_l[0], _l[1], spot, who.facing < 0.0, _l[2])


func _modes() -> Array:
	return who.skills.modes if who.skills else []


func _colors() -> void:
	var modes := _modes()
	var path: String = who.puppet_path if who.puppet else GameState.dominant_path()
	var coat := Color(0, 0, 0, 0)
	var scarf := Color(0, 0, 0, 0)
	match path:
		"technique": scarf = Color(0.3, 0.62, 0.38)
		"shadow": scarf = Color(0.5, 0.38, 0.75)
		"power": scarf = Color(0.26, 0.45, 0.85)
	var ssj: int = who.skills.ssj_stage if who.skills and "super_saiyan" in modes else 0
	if ssj > 0:
		scarf = Color(0.95, 0.75, 0.28) if ssj < 4 else Color(0.9, 0.9, 1.0)
	if "sage" in modes:
		scarf = Color(0.35, 0.65, 0.25)
	if "gear" in modes:
		scarf = Color(0.2, 0.6, 0.95)
	if "bankai" in modes:
		coat = Color(0.27, 0.24, 0.25)
		scarf = Color(1.0, 0.45, 0.12)
	if "dusk" in modes:
		scarf = Color(0.56, 0.55, 0.95)
		if modes.size() == 1:
			coat = Color(0.19, 0.16, 0.36)
	if who.is_fist() and modes.is_empty():
		coat = Color(0.3, 0.22, 0.17, 0.75)
	var own: Color = who._own_color()
	var hair := Color(own, 0.0) if own.is_equal_approx(who.PLAYER_HAIR[0]) else Color(own.darkened(0.25), 0.9)
	var h := fig.spot(_l[0], _l[1], 0, false, _l[2])
	_mat.set_shader_parameter("coat", coat)
	_mat.set_shader_parameter("scarf", scarf)
	_mat.set_shader_parameter("hair", hair)
	_mat.set_shader_parameter("head", h)
	_mat.set_shader_parameter("night", Color(0.06, 0.05, 0.16, 0.72) if "dusk" in modes else Color(0, 0, 0, 0))


func _draw() -> void:
	if fig == null:
		return
	_colors()
	var col := Color(1.06, 1.06, 1.06)
	if who._iframes > 0.0 and who.state != who.State.HURT and who.state != who.State.DEAD and not Settings.reduce_flashes:
		col.a = 0.62 + 0.3 * sin(who._anim * 40.0)
	elif who.state == who.State.DASH:
		col = Color(1.03, 1.08, 1.38, 0.9)
	elif who.state == who.State.HURT:
		col = Color(1.55, 1.0, 0.95)
	elif who.skills and who.skills.powering_up():
		col = Color(1.5, 1.42, 1.25)
	fig.draw(self, _l[0], _l[1], who.facing < 0.0, col, _l[2])


# --- Light in front of the body ---------------------------------------------

func _draw_front() -> void:
	if fig == null or who.state == who.State.DEAD:
		return
	var modes := _modes()
	var f: float = who.facing
	var head := at(0)
	if "bankai" in modes:
		_ember_cracks(head, f, who._stage_of("bankai"))
	if "gear" in modes:
		_water(head, f, who._stage_of("gear"))
	if "sage" in modes:
		who.foto_on = front
		who._draw_antlers(head + Vector2(0, 3), f, who._stage_of("sage"))
		who.foto_on = null
	if who.skills and who.skills.powering_up():
		for i in 3:
			var d := Vector2.from_angle(deg_to_rad(-35.0 + i * 30.0))
			d.x *= f
			var r0 := 16.0 + fmod(who._anim * 120.0 + i * 7.0, 14.0)
			Ink.line(front, head + d * r0, head + d * (r0 + 9.0), Color(1, 1, 1, 0.8), 2.0)
	if who.is_fist():
		_fists(f, modes)
		return
	var guard_at := at(3)
	var tip := at(4)
	if tip.distance_to(guard_at) > 4.0:
		var dir := (tip - guard_at).normalized()
		var ln: float = guard_at.distance_to(tip)
		if "bankai" in modes:
			who.foto_on = front
			who._draw_ember_blade(guard_at, dir, ln * 1.06, who._stage_of("bankai"))
			who.foto_on = null
		else:
			var c := Color(0, 0, 0, 0)
			var forged: String = Economy.weapon("sword") if not who.puppet else ""
			if forged != "":
				c = EconomyData.WEAPONS[forged].color
			if "gear" in modes:
				c = Color(0.35, 0.75, 1.0)
			if c.a > 0.0:
				Ink.line(front, guard_at, tip, Color(c, 0.16), 11.0)
				Ink.line(front, guard_at, tip, Color(c, 0.3), 5.0)
				Ink.line(front, guard_at, tip, Color(c.lightened(0.5), 0.5), 1.6)
	if who.state == who.State.ATTACK:
		_smear(f, modes)


## Light caught along the way of the blade.
func _smear(f: float, modes: Array) -> void:
	var list: Array = fig.at.get(_l[0], [])
	var n := list.size()
	if n < 3:
		return
	var c := Color(1.0, 0.88, 0.76)
	if who._combo_index == who._combo().size() - 1:
		c = Color(1.0, 0.8, 0.5)
	var aura: Color = who._aura()
	if "bankai" in modes:
		c = Color(1.0, 0.42, 0.1)
	elif aura.a > 0.0:
		c = c.lerp(aura, 0.45)
	var u := float(clampi(int(float(_l[1]) * n), 0, n - 1))
	var m: Dictionary = who._move()
	var fade := 1.0 - clampf((who._attack_time - m.startup - m.active) / 0.09, 0.0, 1.0)
	var from := maxf(u - 2.4, 0.0)
	if fade <= 0.0 or u - from < 0.1:
		return
	var far: float = maxf(1.0, who.stat("reach_mult"))
	var old: Array = []
	for i in STEPS + 1:
		var q := float(i) / STEPS
		var b := _blade(list, lerpf(from, u, q), f, far)
		if not old.is_empty():
			for band: Array in [[0.3, 0.8, 0.0, 0.16], [0.8, 0.96, 0.16, 0.6], [0.96, 1.03, 0.6, 0.0]]:
				var c0 := Color(c, q * q * fade * float(band[2]))
				var c1 := Color(c.lightened(0.3), q * q * fade * float(band[3]))
				var g0: Vector2 = old[0]
				var g1: Vector2 = b[0]
				front.draw_primitive(PackedVector2Array([g0.lerp(old[1], band[0]), g0.lerp(old[1], band[1]), g1.lerp(b[1], band[1]), g1.lerp(b[1], band[0])]),
					PackedColorArray([c0, c1, c1, c0]), Ink.FULL_UV, Ink.picture())
		old = b


## Guard and tip between two pictures, turned around the hand, not straight.
func _blade(list: Array, x: float, f: float, far: float) -> Array:
	var i := mini(int(x), list.size() - 2)
	var k := x - i
	var a: Array = list[i]
	var b: Array = list[i + 1]
	var g := Vector2(a[3][0], a[3][1]).lerp(Vector2(b[3][0], b[3][1]), k)
	var da := Vector2(a[4][0] - a[3][0], a[4][1] - a[3][1])
	var db := Vector2(b[4][0] - b[3][0], b[4][1] - b[3][1])
	var ang := lerp_angle(da.angle(), db.angle(), k)
	var t := g + Vector2.from_angle(ang) * lerpf(da.length(), db.length(), k) * far
	return [g * Vector2(f, 1), t * Vector2(f, 1)]


func _fists(f: float, modes: Array) -> void:
	var iron: bool = (GameState.has_perk("fist", "armament") and not who.puppet) or "gear" in modes
	if iron:
		for h in 2:
			var p := at(1 + h)
			Ink.disc(front, p, 9.0, Color(0.5, 0.65, 0.8, 0.4))
			front.draw_arc(p, 7.0, -2.4, 0.4, 8, Color(0.85, 0.93, 1.0, 0.85), 2.0)
	if who.state != who.State.ATTACK or who._combo_index >= 3:
		if who.state == who.State.ATTACK:
			var fm: Dictionary = who._move()
			var fk := clampf((who._attack_time - fm.startup) / float(fm.active), 0.0, 1.0)
			if fk > 0.0 and fk < 1.0:
				Ink.disc(front, Vector2(f * 42.0, -70.0), 34.0, Color(1.0, 0.85, 0.5, 0.4 * (1.0 - fk)))
		return
	# The fist flies on, hanging on a chain.
	var m: Dictionary = who._move()
	var k := clampf((who._attack_time - m.startup) / float(m.active), 0.0, 1.0)
	k = 1.0 - pow(1.0 - k, 3.0)
	var back := clampf((who._attack_time - m.startup - m.active) / float(m.recovery), 0.0, 1.0)
	var hand := at(2 if who._combo_index % 2 == 1 else 1)
	var reach: float = 40.0 * who.stat("reach_mult") * who.fist_reach() - 34.0
	var c: Color = who._aura() if who._aura().a > 0.0 else Color(1.0, 0.85, 0.5)
	var p := hand
	if reach > 8.0 and k > 0.0:
		p = hand + Vector2(f * reach * k * (1.0 - back * back), -float(m.get("punch", 0.0)) * 12.0 * k)
		var gap := hand.distance_to(p)
		var along := (p - hand).normalized()
		for i in int(gap / 7.0):
			var link := hand + along * (i * 7.0 + 3.0)
			Ink.line(front, link - along * 4.4, link + along * 4.4, Color(0.2, 0.22, 0.27), 5.5 if i % 2 == 0 else 3.2)
			Ink.line(front, link - along * 3.6, link + along * 3.6, Color(0.68, 0.72, 0.8), 3.2 if i % 2 == 0 else 1.4)
		var big := 8.0 * (1.5 if "gear" in modes else 1.0)
		Ink.disc(front, p, big + 1.3, Color(0.12, 0.1, 0.12))
		Ink.disc(front, p, big, Color(0.5, 0.56, 0.64) if iron else Color(0.34, 0.24, 0.2))
		Ink.disc(front, p + Vector2(f * 1.5, -2.5), big * 0.55, Color(0.8, 0.86, 0.92) if iron else Color(0.55, 0.4, 0.32))
	if k > 0.15 and k < 1.0:
		for i in 3:
			Ink.line(front, p - Vector2(f * (14 + i * 8), -6 + i * 6), p - Vector2(f * (34 + i * 12), -6 + i * 6), Color(c, 0.55 * (1.0 - k)), 2.5)
		Ink.disc(front, p + Vector2(f * 8.0, 0), 26.0, Color(c, 0.45 * (1.0 - k)))


## Schwarzglut: glowing cracks in the ash coat.
func _ember_cracks(head: Vector2, f: float, heat: int) -> void:
	var glow := Color(1.0, 0.5 + 0.12 * sin(who._anim * 5.0), 0.12).lerp(Color(1.0, 0.95, 0.75), 0.22 * (heat - 1))
	var base := Vector2(head.x * 0.55, head.y + 18.0)
	for crack: Array in [[Vector2(-5, 0), Vector2(-1, 7), Vector2(-5, 14), Vector2(-2, 21)], [Vector2(7, 2), Vector2(3, 10), Vector2(7, 17)], [Vector2(-7, 27), Vector2(-4, 35), Vector2(-8, 42)], [Vector2(5, 27), Vector2(8, 36)]]:
		var pts := PackedVector2Array()
		for p: Vector2 in crack:
			pts.append(base + Vector2(p.x * f, p.y))
		front.draw_polyline(pts, Color(glow, 0.3), 4.0 + heat)
		front.draw_polyline(pts, Color(glow, 0.95), 1.3 + 0.2 * heat)
	Ink.disc(front, head + Vector2(6 * f, 0), 3.5, Color(1.0, 0.5, 0.1, 0.5))


## Flutform: clear water around chest and shoulders.
func _water(head: Vector2, f: float, stage: int) -> void:
	var wob := sin(who._anim * 6.0) * 1.5
	var c := Vector2(head.x * 0.6, head.y + 26.0)
	Ink.disc(front, c, 24.0, Color(0.25, 0.65, 1.0, 0.45))
	for side: float in [-1.0, 1.0]:
		var p := c + Vector2(side * 12.0, -9.0)
		var r := 7.5 + stage + wob * 0.5
		Ink.disc(front, p, r, Color(0.2, 0.55, 0.95, 0.56))
		front.draw_arc(p, r, PI * 1.05, PI * 1.8, 10, Color(0.9, 0.98, 1.0, 0.95), 2.0)
		front.draw_arc(p, r - 2.5, 0.2, 1.4, 6, Color(0.6, 0.9, 1.0, 0.5), 1.5)
	front.draw_polyline(PackedVector2Array([c + Vector2(-13, 2 + wob), c + Vector2(-5, 8 - wob), c + Vector2(4, 6 + wob), c + Vector2(13, 2 - wob)]), Color(0.9, 0.98, 1.0, 0.85), 2.0)
	if stage >= 4:
		for i in 5:
			var x := head.x + (i - 2) * 5.0
			Ink.poly(front, PackedVector2Array([Vector2(x - 3.0, head.y - 11), Vector2(x, head.y - 20 - absf(sin(who._anim * 5.0 + i)) * 5.0), Vector2(x + 3.0, head.y - 11)]), Color(0.85, 0.97, 1.0, 0.9))


## A fading copy of the picture shown now (dash, swapped shadow).
func ghost(c: Color, seconds: float, pos: Vector2, flip: bool) -> Node2D:
	var g := Ghost.new()
	g.fig = fig if fig else FotoBank.fig("hero")
	g.l = look() if fig else ["idle", 0.0, true]
	g.flip = flip
	g.color = c
	g.seconds = seconds
	g.position = pos
	return g


class Ghost extends Node2D:
	var fig: FotoBank.Fig
	var l: Array
	var flip := false
	var color: Color
	var seconds := 0.25
	var _t := 0.0

	func _ready() -> void:
		z_index = -1

	func _process(delta: float) -> void:
		_t += delta
		if _t > seconds:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		fig.draw(self, l[0], l[1], flip, Color(color.r * 1.4, color.g * 1.4, color.b * 1.4, 0.5 * (1.0 - _t / seconds)), l[2])
