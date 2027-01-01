extends Node2D
## Player projectile. Styles:
##   shot        : small energy bullet (default K)
##   ki          : Lichtpfeil (tap Sonnenlanze)
##   getsuga     : big piercing rift in the air (any direction; grows with
##                 mastery, cross / final form by tier, embers in Schwarzglut)
##   bankai_wave : row of ember shards launched by sword swings in Schwarzglut
##   sword_wave  : pale wave of the Schwertkampf mastery
##   air_ball    : compressed air of the Faustkampf mastery
##   shadow      : shadow of a clone rushing at an enemy (Zwielicht)
##   tide_wave   : huge wave of the Flutform's last stage

## The base skill behind a style (Player.deal_damage). The others belong to
## swings and evolutions.
const USED := {"getsuga": ["getsuga"], "ki": ["kamehameha"], "shadow": ["clones"]}

const MapObject := preload("res://scripts/world/objects/map_object.gd")

var player            # owner, provides deal_damage()
var style := "shot"
var velocity := Vector2.ZERO
var damage := 10.0
var pierce := false
var lifetime := 1.0
var explode_damage := 0.0
var tick_rate := 0.0     # > 0: multi-hit on everything it touches
## Leerenschnitt only: size multiplier, form (MasteryData.getsuga_tier), Schwarzglut look.
var size_scale := 1.0
var power := 1.0         # how far it was charged (versus counts with it)
var tier := 0
var bankai := false
## Versus: color of the fighter it belongs to, alpha 0 = its own colors.
var owner_color := Color(0, 0, 0, 0)
## Mastery abilities (MasteryData): fly back once at the end, throw enemy
## projectiles back, break blocks, chase the nearest enemy.
var returns := false
var deflects := false
var breaks_guard := false
var homing := false
## Homing also turns around for enemies behind it.
var seeks_all_around := false
## Funkenflug: breaks into two smaller waves at the first hit.
var splits := false

var _t := 0.0
var _hit: Array[Node] = []
var _tick := 0.0


func _ready() -> void:
	z_index = 30
	if style == "getsuga" and get_tree().has_group("foto_fx"):
		# Photo test piece (foto/): a tear in the air instead of the drawn one.
		var rift: Node2D = load("res://foto/rift.gd").new()
		rift.shot = self
		add_child(rift)


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	_t += delta
	if homing and player:
		_steer(delta)
	position += velocity * delta
	if tick_rate > 0.0:
		_tick -= delta
		if _tick <= 0.0:
			_tick = tick_rate
			_hit.clear()       # allows hitting the same enemy again
	_check_hits()
	if is_queued_for_deletion():
		return   # or it would send back what was just made of it
	if deflects and player:
		for p in get_tree().get_nodes_in_group("enemy_projectiles"):
			if _getsuga_touches(Rect2(p.global_position - Vector2(10, 10), Vector2(20, 20))):
				p.reflect()
	if _t >= lifetime:
		if returns:
			returns = false
			velocity = -velocity
			_t = 0.0
			_hit.clear()
		else:
			_finish()
	if GameFeel.on_screen(global_position, 260.0 * maxf(1.0, size_scale)):
		queue_redraw()


## Homing light bolts bend toward the nearest enemy ahead of them.
func _steer(delta: float) -> void:
	var best := Vector2.ZERO
	var best_d := 700.0 if seeks_all_around else 420.0
	for e in player.foes():
		if not e.has_method("hurtbox_rect") or e.ai == e.AI.DEAD:
			continue
		var to: Vector2 = e.hurtbox_rect().get_center() - global_position
		if to.length() < best_d and (seeks_all_around or to.dot(velocity) > 0.0):
			best_d = to.length()
			best = to
	if best != Vector2.ZERO:
		var turn := (14.0 if seeks_all_around else 7.0) * delta
		velocity = velocity.rotated(clampf(velocity.angle_to(best), -turn, turn))


func _rect() -> Rect2:
	match style:
		"getsuga":
			return Rect2(global_position - Vector2(30, 60), Vector2(60, 120))
		"air_ball":
			return Rect2(global_position - Vector2(26, 26), Vector2(52, 52))
		"shadow":
			return Rect2(global_position - Vector2(22, 36), Vector2(44, 72))
		"tide_wave":
			return Rect2(global_position - Vector2(50, 130), Vector2(100, 200))
		"bankai_wave", "sword_wave":
			return Rect2(global_position - Vector2(24, 45), Vector2(48, 90))
	return Rect2(global_position - Vector2(12, 10), Vector2(24, 20))


func _check_hits() -> void:
	if player == null:
		return
	var used: Array = USED.get(style, [])
	if (Engine.get_physics_frames() + get_instance_id()) % 3 != 0:
		pass   # the scenery stands still: every third frame will do
	elif style == "getsuga":
		var h := (MasteryData.GETSUGA_BASE_HALF_HEIGHT + 15.0) * size_scale
		MapObject.strike(player, _getsuga_touches, velocity.x, true, Rect2(global_position - Vector2(h, h), Vector2(h, h) * 2.0))
	else:
		MapObject.strike_rect(player, _rect(), velocity.x, style in ["tide_wave", "air_ball"])
	var box := _rect()
	for e in player.foes():
		if not e.has_method("hurtbox_rect"):
			continue
		var touches := _getsuga_touches(e.hurtbox_rect()) if style == "getsuga" else box.intersects(e.hurtbox_rect())
		if touches and e.ai != e.AI.DEAD and not e in _hit:
			_hit.append(e)
			var kb := Vector2(signf(velocity.x) * (60.0 if tick_rate > 0.0 else 260.0), -100.0 if tick_rate > 0.0 else -140.0)
			if style == "getsuga":
				# Pushed only in the direction of the shot.
				kb = velocity.normalized() * 300.0 * (1.0 + 0.25 * tier)
			if breaks_guard and "guard_broken" in e and not e.wards_off(used, player.is_clone):
				e.guard_broken = maxf(e.guard_broken, 1.5)
				e.wear_ward(DefenseData.WEAR_BREAKER, false)
			player.skills.hit_tag = style
			player.skills.hit_power = power
			var done: int = player.deal_damage(e, damage, kb, "skill", false, _damage_kind(), used)
			player.skills.hit_tag = ""
			player.skills.hit_power = 1.0
			if done <= 0 and not used.is_empty() and not VersusData.on():
				_stopped(e.countered)
				return
			if style == "ki":
				player.skills.on_lance_hit(2.0)
			if splits:
				splits = false
				for a: float in [0.4, -0.4]:
					var part: Node2D = player.skills._projectile(style, global_position, velocity.rotated(a), damage * 0.5, true, 0.3)
					part._hit.append(e)
			if not pierce:
				_finish()
				return


## Leerenschnitt hitbox: the rift's length, a thick line across the flight
## direction (works for any angle, scales with size_scale).
func _getsuga_touches(hb: Rect2) -> bool:
	var half := MasteryData.GETSUGA_BASE_HALF_HEIGHT * size_scale
	var r := 15.0 * size_scale
	if not hb.grow(half + r).has_point(global_position):
		return false   # nearly always: too far away for the long look
	var dir := velocity.normalized() if velocity != Vector2.ZERO else Vector2.RIGHT
	var across := dir.orthogonal()
	var n := int(ceil(half * 2.0 / r)) + 1
	for i in n:
		var pt := global_position + across * lerpf(-half, half, float(i) / float(n - 1))
		var closest := Vector2(clampf(pt.x, hb.position.x, hb.end.x), clampf(pt.y, hb.position.y, hb.end.y))
		if closest.distance_to(pt) <= r:
			return true
	return false


## A ward stopped it: it shatters, unless the enemy flung it off or threw it
## back (then the enemy's own projectile takes over).
func _stopped(countered: String) -> void:
	if countered == "return":
		GameFeel.hit_spark(global_position, -signf(velocity.x), _color(), 1.4)
		queue_free()
	elif countered == "deflect":
		player = null   # harmless from now on
		returns = false
		explode_damage = 0.0
		velocity = Vector2(-signf(velocity.x) * 0.55, -1.0).normalized() * maxf(velocity.length(), 700.0)
		lifetime = _t + 0.5
	else:
		_finish()


func _finish() -> void:
	if explode_damage > 0.0 and player:
		player.skills.explode(global_position, 95.0, explode_damage, Color(1.0, 0.85, 0.5), 450.0, false, USED.get(style, []))
		explode_damage = 0.0
	else:
		GameFeel.hit_spark(global_position, signf(velocity.x), _color(), 0.8)
	queue_free()


func _color() -> Color:
	match style:
		"getsuga":
			return MasteryData.getsuga_colors(tier, bankai)[0]
		"bankai_wave":
			return Color(1.0, 0.45, 0.12)
		"sword_wave":
			return Color(0.7, 0.88, 1.0)
		"air_ball":
			return Color(1.0, 0.85, 0.6)
		"ki":
			return Color(1.0, 0.85, 0.3)
		"shadow":
			return Color(0.56, 0.52, 0.95)
		"tide_wave":
			return Color(0.3, 0.75, 1.0)
	return Color(0.6, 0.85, 1.0)


func _draw() -> void:
	var d := signf(velocity.x) if velocity.x != 0.0 else 1.0
	var c := _color()
	var fade := clampf((lifetime - _t) / 0.15, 0.0, 1.0)
	match style:
		"getsuga":
			if not get_tree().has_group("foto_fx"):
				_draw_getsuga(fade)
		"air_ball":
			Ink.disc(self, Vector2.ZERO, 26.0, Color(c, 0.25 * fade))
			for i in 3:
				draw_arc(Vector2.ZERO, 26.0 - i * 7.0, _t * 14.0 + i * 2.1, _t * 14.0 + i * 2.1 + 3.6, 14, Color(1, 1, 1, 0.8 * fade), 3.0)
		"bankai_wave":
			# A row of glowing shards, the middle one leads.
			for i in 5:
				var k := i - 2
				var at := Vector2(-d * (absf(k) * 13.0) + d * 8.0, k * 19.0 + sin(_t * 30.0 + i) * 2.0)
				var pts := PackedVector2Array([at + Vector2(d * 17.0, 0), at + Vector2(0, -7), at + Vector2(-d * 13.0, 0), at + Vector2(0, 7)])
				Ink.line(self, at, at - Vector2(d * 34.0, 0), Color(c, 0.3 * fade), 9.0)
				Ink.poly(self, pts, Color(0.16, 0.1, 0.1, 0.95 * fade))
				pts.append(pts[0])
				draw_polyline(pts, Color(c, fade), 2.5)
		"shadow":
			# A dark figure leaning into the rush
			for i in 3:
				var o := Vector2(-d * i * 16.0, 0)
				var a := (0.85 - i * 0.28) * fade
				Ink.poly(self, PackedVector2Array([o + Vector2(d * 14, -20), o + Vector2(d * 2, -22), o + Vector2(-d * 18, 24), o + Vector2(-d * 4, 26)]), Color(0.12, 0.1, 0.24, a))
				Ink.disc(self, o + Vector2(d * 13, -30), 10.0, Color(0.12, 0.1, 0.24, a))
			Ink.line(self, Vector2(d * 6, -8), Vector2(d * 46, -14), Color(c, fade), 4.0)
		"tide_wave":
			# A wall of water with a curling crest
			var pts := PackedVector2Array()
			for i in 9:
				var k := i / 8.0
				pts.append(Vector2(d * (-90.0 + 130.0 * k), 70.0 - 190.0 * pow(k, 1.6) + sin(_t * 12.0 + i) * 4.0 * k))
			for at: Vector2 in [Vector2(58, -112), Vector2(68, -92), Vector2(52, -99), Vector2(40, -80)]:
				pts.append(Vector2(d * at.x, at.y))
			pts.append(Vector2(d * 46, 70))
			Ink.poly(self, pts, Color(c, 0.5 * fade))
			draw_polyline(pts.slice(0, 12), Color(0.9, 0.98, 1.0, 0.95 * fade), 5.0)
			for i in 6:
				Ink.disc(self, Vector2(d * (30.0 + 9.0 * sin(i * 2.7 + _t * 9.0)), -110.0 + i * 30.0), 5.0, Color(1, 1, 1, 0.7 * fade))
		"sword_wave":
			# A gust: three thin lines bent like a drawn bow.
			for i in 3:
				var h := 42.0 - i * 9.0
				var x := d * (10.0 - i * 13.0)
				draw_polyline(PackedVector2Array([Vector2(x - d * 16.0, -h), Vector2(x, -h * 0.4), Vector2(x, h * 0.4), Vector2(x - d * 16.0, h)]), Color(c if i > 0 else Color.WHITE, (0.9 - 0.25 * i) * fade), 5.0 - i)
		"ki":
			# Bolt of light
			var dirv := velocity.normalized() if velocity != Vector2.ZERO else Vector2(d, 0)
			var side := dirv.orthogonal()
			Ink.line(self, -dirv * 34.0, Vector2.ZERO, Color(c, 0.4), 7.0)
			Ink.poly(self, PackedVector2Array([dirv * 18.0, side * 6.0, -dirv * 14.0, -side * 6.0]), Color(c, 0.95))
			Ink.poly(self, PackedVector2Array([dirv * 14.0, side * 2.5, -dirv * 8.0, -side * 2.5]), Color(1, 1, 1, 0.95))
		_:
			Ink.line(self, Vector2(-d * 30.0, 0), Vector2.ZERO, Color(c, 0.4), 10.0)
			Ink.disc(self, Vector2.ZERO, 11.0, Color(c, 0.5))
			Ink.disc(self, Vector2.ZERO, 6.0, Color(1, 1, 1, 0.95))


## Leerenschnitt look: a jagged rift in the air across the flight direction.
## One rift (tier 0), two crossed ones (Kreuzschnitt, tier 1), a huge one with
## echoes behind it (tier 2), a silent white one (tier 3). In Schwarzglut
## the rift glows like embers.
func _draw_getsuga(fade: float) -> void:
	var cols: Array = MasteryData.getsuga_colors(tier, bankai)
	var rim: Color = cols[0]
	var inside: Color = cols[1]
	if owner_color.a > 0.0:
		rim = owner_color
		inside = inside.lerp(owner_color, 0.25)
	var h := MasteryData.GETSUGA_BASE_HALF_HEIGHT * size_scale
	var w := 11.0 * size_scale
	var ang := velocity.angle() if velocity != Vector2.ZERO else 0.0
	var back := -Vector2.from_angle(ang)
	if tier >= 2:
		for i in 3:
			_rift(back * (30.0 + i * 28.0) * size_scale, h * (0.86 - 0.14 * i), w * 0.6, ang, Color(rim, 0.22 * fade * (1.0 - 0.28 * i)))
	for t: float in ([0.0] if tier != 1 else [-0.5, 0.5]):
		var a := ang + t
		_rift(Vector2.ZERO, h * 1.08, w * 2.3, a, Color(rim, 0.25 * fade))
		_rift(Vector2.ZERO, h, w * 1.35, a, Color(rim, 0.95 * fade))
		_rift(Vector2.ZERO, h * 0.88, w * 0.72, a, Color(inside, fade))
	# Splinters of air falling behind
	for i in 6:
		var k := fmod(_t * 3.0 + i * 0.29, 1.0)
		var at := (Vector2.from_angle(ang).orthogonal() * (i - 2.5) * h * 0.32) + back * k * 60.0 * size_scale
		Ink.disc(self, at, (1.0 - k) * 3.5 * size_scale, Color(rim.lightened(0.3), (1.0 - k) * fade))


static var _rift_shape: ArrayMesh


## One rift: a thin spindle with ragged edges, `h` half its length, `w` half
## its width, across direction `a`. The shape is built once and only stretched
## and turned: a new one for each of them every frame made big fights stutter.
func _rift(at: Vector2, h: float, w: float, a: float, col: Color) -> void:
	if _rift_shape == null:
		_rift_shape = _build_rift()
	var fwd := Vector2.from_angle(a)
	draw_mesh(_rift_shape, null, Transform2D(fwd * w, fwd.orthogonal() * h, at), col)


## x = along the flight in half widths, y = across it in half lengths.
static func _build_rift() -> ArrayMesh:
	const N := 10
	var prev_l := Vector2(-1.6, -1.0)
	var prev_r := prev_l
	var pts := PackedVector2Array()
	for i in range(1, N + 1):
		var k := float(i) / N
		var width := sin(k * PI)
		var jag := (0.35 if i % 2 == 0 else -0.2) * width
		# Bent a little against the flight, so it reads as moving
		var mid := Vector2(-(1.0 - sin(k * PI)) * 1.6, lerpf(-1.0, 1.0, k))
		if i == N:
			width = 0.0
			jag = 0.0
		var l := mid - Vector2(width - jag, 0)
		var rr := mid + Vector2(width + jag, 0)
		if i > 1:
			pts.append_array([prev_l, prev_r, rr])
		if i < N:
			pts.append_array([prev_l, rr, l])
		prev_l = l
		prev_r = rr
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh


## Damage type of this projectile: blades cut, light is energy.
func _damage_kind() -> String:
	if style in ["getsuga", "bankai_wave", "sword_wave"]:
		return "cut"
	if style == "ki":
		return "energy"
	if style == "shadow":
		return "cut"
	if style == "tide_wave":
		return "water"
	if style == "air_ball":
		return "blunt"
	return ""
