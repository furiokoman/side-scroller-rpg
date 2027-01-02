extends RefCounted
## Draws enemies and bosses with the pictures of FotoBank. Called from
## Enemy._draw and Boss._draw instead of the drawn bodies; signs, bars,
## warnings and effects around the body stay where they were.

## Figure and size for everyone whose model is not simply a person of
## 84-92 pixels: [figure, size factor for the normal hurtbox].
const SIZES := {"brute": 1.24, "juggernaut": 1.38, "golem": 1.36, "knight": 1.36, "charger": 1.16, "glassbull": 1.16, "leaper": 1.08, "burrower": 1.2,
	"brood": 1.08, "broodling": 0.55, "flyer": 1.1, "wisp": 0.95, "grabber": 1.12, "thief": 0.9, "student": 0.92, "assassin": 0.93, "archer": 0.94, "spinner": 1.0, "shard": 1.0, "turret": 1.03}
## How much ground one walk cycle covers.
const STRIDES := {"charger": 105.0, "glassbull": 105.0, "leaper": 90.0, "brood": 60.0, "broodling": 34.0, "spinner": 60.0}
const WALKS := ["walk", "run"]


static func _tone(e: Enemy, a: float) -> Color:
	var g := 1.12
	var c := Color(g, g, g, a)
	if e.theme_tint.a > 0.0 and e.type_key != "boss":
		c = c.lerp(Color(e.theme_tint.lightened(0.45), a), 0.28)
	if e._flash > 0.0 and not Settings.reduce_flashes:
		c = Color(2.6, 2.4, 2.2, a)
	return c


## true when it was drawn
static func enemy(e: Enemy) -> bool:
	var key: String = e.type_key
	var name := "brood" if key == "broodling" else key
	if not FotoBank.has(name):
		return false
	var fig := FotoBank.fig(name)
	var s: float = float(SIZES.get(key, 1.0)) * (1.15 if e.elite else 1.0)
	var flip := e.facing < 0.0
	var a := 1.0
	var an := "idle"
	var t: float = e._anim * 0.5
	var loop := true
	var off := Vector2.ZERO
	var turn := 0.0
	var vx := absf(e.velocity.x)
	match e.ai:
		Enemy.AI.DEAD:
			an = "die"
			t = e._death_t / 0.5
			loop = false
			a = clampf((0.6 - e._death_t) / 0.18, 0.0, 1.0)
		Enemy.AI.WINDUP:
			an = "windup"
			t = e._t / maxf(float(e.data.windup), 0.01)
			loop = false
		Enemy.AI.ATTACK:
			an = "attack"
			t = e._t / maxf(float(e.data.get("active", 0.15)) + float(e.data.get("recover", 0.5)), 0.01)
			loop = false
		Enemy.AI.RECOVER:
			an = "attack"
			t = (float(e.data.get("active", 0.0)) + e._t) / maxf(float(e.data.get("active", 0.15)) + float(e.data.get("recover", 0.5)), 0.01)
			loop = false
		Enemy.AI.HURT:
			an = "hurt"
			t = e._t / 0.3
			loop = false
		_:
			if vx > 12.0:
				an = "run" if vx > 115.0 and fig.anims.has("run") else "walk"
				# Runs along with the ground it covers.
				t = e.foto_step / (float(STRIDES.get(key, 150.0 if an == "run" else 78.0)) * s)
	if not fig.anims.has(an) and an == "die":
		a = clampf(1.0 - e._death_t / 0.6, 0.0, 1.0)
	match key:
		"charger", "glassbull":
			if e.ai == Enemy.AI.ATTACK:
				t = e._anim * 2.6
				loop = true
			elif e.ai == Enemy.AI.RECOVER:
				an = "idle"
				t = e._anim
				loop = true
		"spinner":
			if e.ai == Enemy.AI.ATTACK:
				t = e._anim * 4.0
				loop = true
			elif e.ai == Enemy.AI.RECOVER:
				an = "walk"
				t = e._anim * 1.2
				loop = true
		"leaper":
			if not e._floor() and e.ai != Enemy.AI.DEAD:
				an = "attack"
				t = clampf(0.5 + e.velocity.y / 1400.0, 0.0, 0.99)
				loop = false
			elif e.ai == Enemy.AI.RECOVER:
				an = "idle"
				loop = true
		"flyer", "shard":
			if an == "idle" or e.ai == Enemy.AI.RECOVER:
				an = "walk"
				loop = true
			if an == "walk":
				t = e._anim * (1.7 if key == "flyer" else 0.7)
			elif e.ai == Enemy.AI.ATTACK:
				t = e._t / maxf(float(e.data.active), 0.01) if key == "flyer" else e._anim * 2.0
				loop = key == "shard"
				turn = clampf(e.velocity.angle() if not flip else PI - e.velocity.angle(), -1.2, 1.2) * (-0.5 if flip else 0.5) if key == "flyer" and e.velocity.length() > 60.0 else 0.0
		"wisp", "sunorb":
			if an in ["walk", "run", "attack"]:
				an = "attack" if fig.anims.has("attack") else "idle"
				t = e._anim * 1.6
				loop = true
			Ink.disc(e, Vector2(0, -20), 34.0 + 5.0 * sin(e._anim * 7.0), Color(0.6, 0.4, 1.0, 0.16) if key == "wisp" else Color(1.0, 0.75, 0.3, 0.2))
			if key == "wisp":
				a *= 0.94
		"grabber":
			_grab_arm(e, s)
			if e.ai == Enemy.AI.ATTACK:
				t = e._anim * 1.2
				loop = true
			elif e.ai == Enemy.AI.RECOVER or an == "walk":
				an = "idle"
				t = e._anim * 0.5
				loop = true
		"burrower":
			if e.is_buried():
				an = "dig"
				t = e._anim * 2.2
				loop = true
				if e.ai == Enemy.AI.WINDUP:
					off.x = sin(e._anim * 50.0) * 3.0
					e.draw_line(Vector2(-46, -2), Vector2(46, -2), Color(1.0, 0.4, 0.2, 0.4 + 0.5 * _k(e)), 5.0)
			elif e.ai == Enemy.AI.ATTACK:
				t = e._t / 0.3
			else:
				an = "idle" if e.ai != Enemy.AI.DEAD and e.ai != Enemy.AI.HURT else an
				if an == "idle":
					t = e._anim * 1.4
					loop = true
		"turret":
			_ray(e, s)
			flip = cos(e._aim_ang) < 0.0
			if e.ai == Enemy.AI.ATTACK:
				t = e._t / maxf(float(e.data.active), 0.01)
			elif e.ai == Enemy.AI.RECOVER:
				an = "idle"
				loop = true
		"warlock":
			off.y = -4.0 + sin(e._anim * 2.4) * 4.0
			for i in 3:
				var q: float = e._anim * (1.8 + (5.0 * _k(e) if e.ai == Enemy.AI.WINDUP else 0.0)) + i * TAU / 3.0
				if sin(q) < 0.0:
					_stone(e, Vector2(cos(q) * 42.0, -54.0 + sin(q) * 13.0))
		"ghost":
			var solid := 0.34 + 0.06 * sin(e._anim * 3.0)
			if e.ai == Enemy.AI.WINDUP:
				solid = lerpf(0.34, 1.0, _k(e))
			elif e.ai in [Enemy.AI.ATTACK, Enemy.AI.RECOVER, Enemy.AI.HURT, Enemy.AI.DEAD] or e.stunned > 0.0:
				solid = 1.0
			a *= solid
			off.y = sin(e._anim * 2.0) * 3.0
		"banner":
			if e.ai != Enemy.AI.DEAD:
				var r: float = float(e.data.aura)
				var ac := Color(1.0, 0.8, 0.3)
				e.draw_line(Vector2(-r, -1), Vector2(r, -1), Color(ac, 0.22 + 0.1 * sin(e._anim * 4.0)), 4.0)
				for sx: float in [-1.0, 1.0]:
					e.draw_line(Vector2(sx * r, -1), Vector2(sx * r, -26), Color(ac, 0.4), 3.0)
		"student":
			if e._log_t > 0.0:
				var lp: Vector2 = e._log_pos - e.global_position
				var la := clampf(e._log_t * 1.6, 0.0, 1.0)
				fig.draw(e, "hurt", 0.5, flip, Color(0.75, 1.3, 1.1, 0.4 * la), false, s * (1.0 + 0.25 * (1.0 - la)), lp)
			a *= 0.9
		"juggernaut":
			if e.enraged():
				for i in 4:
					var ph := fmod(e._anim * 1.6 + i * 0.25, 1.0)
					Ink.disc(e, Vector2((i - 1.5) * 24.0, -116 - ph * 34.0), 9.0 * (1.0 - ph) + 3.0, Color(1.0, 0.35, 0.2, 0.4 * (1.0 - ph)))
		"thief":
			if e._carry > 0.0:
				Ink.disc(e, Vector2(-e.facing * 14.0, -56), 26.0 + sin(e._anim * 8.0) * 3.0, Color(1.0, 0.85, 0.35, 0.4))
	var col := _tone(e, a)
	if key == "juggernaut" and e.enraged():
		col = Color(col.r * 1.15, col.g * 0.78, col.b * 0.72, col.a)
	if key == "glitch" and e.ai != Enemy.AI.DEAD:
		# Slipped copies of itself in cyan and magenta.
		var amp := 3.0 + (11.0 * (1.0 - _k(e)) if e.ai == Enemy.AI.WINDUP else 0.0) + (9.0 if e.ai == Enemy.AI.HURT else 0.0)
		var tick := int(e._anim * 14.0)
		fig.draw(e, an, t, flip, Color(0.2, 1.6, 1.5, 0.45), loop, s, Vector2(sin(tick * 7.0) * amp - 2.0, 0))
		fig.draw(e, an, t, flip, Color(1.8, 0.2, 0.8, 0.45), loop, s, Vector2(sin(tick * 13.0) * amp + 2.0, 0))
	fig.draw(e, an, t, flip, col, loop, s, off, turn)
	if key == "warlock" and e.ai != Enemy.AI.DEAD:
		for i in 3:
			var q: float = e._anim * (1.8 + (5.0 * _k(e) if e.ai == Enemy.AI.WINDUP else 0.0)) + i * TAU / 3.0
			if sin(q) >= 0.0:
				_stone(e, Vector2(cos(q) * 42.0, -54.0 + sin(q) * 13.0))
	if e.ai == Enemy.AI.WINDUP and key in ["archer", "shaman", "warlock", "student"]:
		# What it is about to send gathers in the hand.
		var h := fig.spot("windup", _k(e), 1, flip, false, s)
		var c: Color = e._base_palette().accent
		Ink.disc(e, h, 8.0 + 12.0 * _k(e), Color(c, 0.25))
		Ink.disc(e, h, 3.0 + 5.0 * _k(e), Color(c.lightened(0.5), 0.8))
	return true


static func _k(e: Enemy) -> float:
	return clampf(e._t / maxf(float(e.data.get("windup", 0.5)), 0.01), 0.0, 1.0)


static func _stone(e: Enemy, p: Vector2) -> void:
	Ink.disc(e, p, 10.0, Color(0.8, 0.45, 1.0, 0.25))
	Ink.poly(e, PackedVector2Array([p + Vector2(0, -8), p + Vector2(4.5, 0), p + Vector2(0, 8), p + Vector2(-4.5, 0)]), Color(0.86, 0.6, 1.0))


static func _ray(e: Enemy, s: float) -> void:
	var c := Vector2(0, -73.0 * s)
	var d := Vector2.from_angle(e._aim_ang)
	if e.ai == Enemy.AI.WINDUP:
		var locked: bool = e._t >= float(e.data.windup) * 0.65
		e.draw_line(c, c + d * e.RAY_LENGTH, Color(1.0, 0.3, 0.15, 0.75) if locked else Color(1.0, 0.85, 0.35, 0.2 + 0.4 * _k(e)), 4.0 if locked else 2.0)
		Ink.disc(e, c, 30.0 + 22.0 * _k(e), Color(1.0, 0.85, 0.4, 0.3 * _k(e)))
	elif e.ai == Enemy.AI.ATTACK:
		var fade := clampf(1.0 - e._t / maxf(float(e.data.active), 0.01), 0.0, 1.0)
		for l: Array in [[58.0, 0.2], [34.0, 0.4], [14.0, 1.0]]:
			e.draw_line(c, c + d * e.RAY_LENGTH, Color(1.0, 0.85 + 0.13 * float(l[1]), 0.45 + 0.4 * float(l[1]), float(l[1]) * fade), float(l[0]) * fade)


static func _grab_arm(e: Enemy, _s: float) -> void:
	var f: float = e.facing
	var reach := 0.0
	var target := Vector2(f * float(e.data.attack_range), -44)
	if e.ai == Enemy.AI.WINDUP:
		reach = 0.12 + 0.05 * sin(e._anim * 30.0)
		e.draw_line(Vector2(f * 30, -44), target, Color(1.0, 0.3, 0.3, 0.15 + 0.4 * _k(e)), 3.0)
	elif e.ai == Enemy.AI.ATTACK:
		reach = 1.0
		if (e._grab != null or (e.net_puppet and e._t > 0.35)) and is_instance_valid(e.player):
			target = e.player.global_position + Vector2(0, -46) - e.global_position
		else:
			reach = sin(clampf(e._t / 0.35, 0.0, 1.0) * PI)
	if reach <= 0.0:
		return
	var from := Vector2(f * 14, -40)
	var pts := PackedVector2Array()
	for i in 15:
		var k := i / 14.0
		pts.append(from.lerp(from.lerp(target, reach), k) + Vector2(0, sin(k * 9.0 + e._anim * 12.0) * 7.0 * sin(k * PI)))
	e.draw_polyline(pts, Color(0.03, 0.08, 0.12), 15.0)
	e.draw_polyline(pts, Color(0.16, 0.4, 0.5), 11.0)
	var hi := PackedVector2Array()
	for p in pts:
		hi.append(p + Vector2(0, -2.5))
	e.draw_polyline(hi, Color(0.45, 0.85, 0.88, 0.8), 3.0)
	Ink.disc(e, pts[14], 11.0, Color(0.03, 0.08, 0.12))
	Ink.disc(e, pts[14], 8.5, Color(0.45, 0.85, 0.88))


# ---------------------------------------------------------------------------
# Bosses
# ---------------------------------------------------------------------------

## kind -> [figure, height of the model in game pixels, middle of a floating one]
const BOSSES := {"vael": ["vael", 92.0], "korrag": ["korrag", 96.0], "sarukh": ["sarukh", 88.0], "ren": ["ren", 92.0], "nihil": ["nihil", 100.0], "namenlos": ["namenlos", 100.0],
	"mask": ["boss_mask", 66.0, 51.0], "shadow": ["schatten", 86.0], "throne": ["boss_throne", 108.0], "blades": ["boss_blades", 92.0], "flood": ["boss_flood", 92.0],
	"sun": ["boss_sun", 62.0, 56.0], "kraken": ["boss_kraken", 96.0], "moth": ["boss_moth", 66.0, 51.0], "rubble": ["truemmerkaiser", 100.0]}
const FIST_FORMS := ["korrag", "gloeckner", "gm_korrag"]


static func boss_fig(kind: String, id: String, form: String) -> String:
	var n: String = id if kind == "rig" else String(BOSSES.get(kind, [kind])[0])
	if id == "teacher":
		return "gm_vael"
	if kind == "nihil" and id == "kaisermaske":
		n = "kaisermaske"
	if kind == "sun" and form == "core":
		n = "boss_core"
	if form == "fists" and n in FIST_FORMS:
		n += "_f"
	return n


static func boss(b: Boss, a: float) -> bool:
	var id: String = b.def.get("id", "")
	var n := boss_fig(b.kind, id, b.form)
	if not FotoBank.has(n):
		return false
	var fig := FotoBank.fig(n)
	var info: Array = BOSSES.get(b.kind, [n, 94.0])
	var s: float = float(b.data.size.y) / float(info[1])
	var flip := b.facing < 0.0
	var off := Vector2.ZERO
	if info.size() > 2:
		off.y = float(info[2]) * s - b.data.size.y * 0.5
		if b.kind == "sun":
			s = float(b.data.size.x) / float(info[1])
			off.y = float(info[2]) * s - b.data.size.y * 0.5
	elif n in ["nihil", "kaisermaske", "namenlos"]:
		off.y = -8.0 + sin(b._anim * 2.4) * 6.0
	elif b._fly:
		off.y = sin(b._anim * 3.0) * 4.0
	var an := "idle"
	var t: float = b._anim * 0.5
	var loop := true
	var turn := 0.0
	var vx := absf(b.velocity.x)
	match b.ai:
		Enemy.AI.DEAD:
			an = "die"
			t = b._death_t / 0.55
			loop = false
			a = clampf((0.6 - b._death_t) / 0.15, 0.0, 1.0)
		Enemy.AI.WINDUP:
			an = "windup"
			t = b._t / maxf(b._windup_time(), 0.01)
			loop = false
		Enemy.AI.ATTACK:
			an = "attack"
			t = minf(b._t / 0.75, 0.6)
			loop = false
			if b._attack in ["triple_dash", "rush", "cleave", "barrage", "volley", "fan"]:
				t = fposmod(b._t, 0.36) / 0.36 * 0.65
			elif b._attack in ["beam", "kame", "vortex", "drink", "nova", "big_bang", "counter", "meteor", "rain", "skyfall"]:
				t = minf(b._t / 0.9, 0.3)
		Enemy.AI.RECOVER:
			an = "attack" if b._t < 0.25 else "idle"
			if an == "attack":
				t = 0.6 + 0.4 * b._t / 0.25
				loop = false
		Enemy.AI.HURT:
			an = "hurt"
			t = 0.5
			loop = false
		_:
			if vx > 20.0:
				an = "run" if vx > 190.0 and fig.anims.has("run") else "walk"
				t = b.foto_step / ((150.0 if an == "run" else 82.0) * s * 0.8)
	if b.stunned > 0.0 and b.ai != Enemy.AI.DEAD:
		an = "hurt"
		t = 0.6 + 0.1 * sin(b._anim * 4.0)
		loop = false
	if b.kind in ["blades"] and (an == "attack" or an == "walk"):
		t = b._anim * (2.0 if an == "attack" else 1.3)
		loop = true
	if b.kind == "moth":
		loop = an != "die"
		t = b._anim * (2.2 if b.stunned <= 0.0 else 0.6) if an != "die" else t
	var g := 1.12
	var col := Color(g, g, g, a)
	if b._flash > 0.0 and not Settings.reduce_flashes:
		col = Color(2.4, 2.2, 2.0, a)
	if not fig.anims.has(an) and an == "die":
		a = clampf(1.0 - b._death_t / 0.6, 0.0, 1.0)
		col.a = a
	_boss_back(b, n, s, off, a)
	fig.draw(b, an, t, flip, col, loop, s, off, turn)
	_boss_front(b, n, s, off, a, fig, an, t, loop, flip)
	return true


## Pale copies beside the body (the teacher shows his clones).
static func boss_ghost(b: Boss, at: Vector2, a: float) -> bool:
	var n := boss_fig(b.kind, b.def.get("id", ""), b.form)
	if not FotoBank.has(n):
		return false
	FotoBank.fig(n).draw(b, "idle", b._anim * 0.5, b.facing < 0.0, Color(1.0, 1.1, 1.5, a), true, float(b.data.size.y) / 92.0, at)
	return true


## The straw puppet of the prologue: wobbles, falls over.
static func puppet(p: Enemy) -> bool:
	if not FotoBank.has("puppet"):
		return false
	var fig := FotoBank.fig("puppet")
	var s: float = float(p.data.size.y) / 92.0
	p.draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.25))
	Ink.disc(p, Vector2.ZERO, p.data.size.x * 0.6, Color(0, 0, 0, 0.3))
	p.draw_set_transform(Vector2.ZERO)
	var fall: float = p._fall
	var col := Color(1.15, 1.15, 1.15)
	if p.kind == "heavy":
		col = Color(0.95, 0.98, 1.1)
	if p._flash > 0.0 and not Settings.reduce_flashes:
		col = Color(2.4, 2.2, 2.0)
	fig.draw(p, "idle", 0.0, p.facing < 0.0, col, true, s, Vector2(0, -12.0 * s * fall), deg_to_rad(clampf(p._wobble, -35.0, 35.0)) + p.facing * -1.45 * fall * fall)
	if p.rolls or (p.toppled and p._wheels()):
		for x: float in [-14.0, 14.0]:
			Ink.disc(p, Vector2(x, -7), 8.5, Color(0.13, 0.09, 0.07))
			Ink.disc(p, Vector2(x, -7), 6.0, Color(0.42, 0.29, 0.18))
			var d := Vector2.from_angle(p.global_position.x * 0.12) * 6.0
			Ink.line(p, Vector2(x, -7) - d, Vector2(x, -7) + d, Color(0.13, 0.09, 0.07), 2.0)
	if p.stunned > 0.0 and not p.toppled:
		for i in 3:
			var ang: float = p._anim * 6.0 + i * TAU / 3.0
			Ink.disc(p, Vector2(cos(ang) * 18.0, -p.data.size.y - 10 + sin(ang) * 5.0), 4.0, Color(1.0, 0.9, 0.3))
	return true


const VILLAGERS := {"oda": ["v_hanna", 0.97], "tilo": ["v_kid", 0.68], "ilka": ["v_herb", 0.98], "jorun": ["v_tink", 0.98], "pim": ["v_appr", 0.9], "brann": ["v_smith", 1.08], "sefa": ["v_scribe", 0.97],
	"korrag": ["korrag", 1.12], "sarukh": ["sarukh", 1.08], "ren": ["ren", 1.0], "lihin": ["v_light", 1.0]}


static func villager(v: Node2D) -> bool:
	var id: String = v.def.get("id", "")
	if not VILLAGERS.has(id) or not FotoBank.has(VILLAGERS[id][0]):
		return false
	var fig := FotoBank.fig(VILLAGERS[id][0])
	var s: float = VILLAGERS[id][1]
	if v.def.look.has("glow"):
		Ink.disc(v, Vector2(0, -48), 62.0 + sin(v._t * 1.5) * 3.0, Color(v.def.look.glow, 0.22))
	var walking: bool = v._step > 0.05
	fig.draw(v, "walk" if walking else "idle", v.position.x * v._facing / (78.0 * s) if walking else v._t * 0.4, v._facing < 0.0, Color(1.15, 1.15, 1.15), true, s)
	return true


## Mira: sits (fly 0) or beats her wings.
static func owl(ci: CanvasItem, at: Vector2, dir: float, fly: float, t: float, k: float) -> bool:
	if not FotoBank.has("owl"):
		return false
	FotoBank.fig("owl").draw(ci, "walk" if fly > 0.5 else "idle", t * (2.4 if fly > 0.5 else 0.4), dir < 0.0, Color(1.15, 1.15, 1.15), true, k * 1.25, at + Vector2(0, 34.0 * k))
	return true


static func _boss_back(b: Boss, n: String, s: float, off: Vector2, a: float) -> void:
	var h: float = b.data.size.y
	var extras: Array = b.def.get("look", {}).get("extras", [])
	if "aura" in extras or b.form == "super" or n == "gm_sarukh":
		var c := Color(1.0, 0.85, 0.35) if b.form != "super" else Color(0.65, 0.95, 1.0)
		for i in 3:
			Ink.disc(b, Vector2(0, -h * 0.5), h * (0.55 + 0.14 * i) + sin(b._anim * 6.0 + i) * 5.0, Color(c, 0.12 * a / (i + 1)))
	if n == "glutecho":
		for i in 9:
			var k := fmod(b._anim * 0.9 + i * 0.137, 1.0)
			Ink.disc(b, Vector2(sin(i * 2.6 + b._anim) * b.data.size.x * 0.55, -h * 1.15 * k), (13.0 - 11.0 * k), Color(1.0, 0.55 - 0.25 * k, 0.12, 0.32 * (1.0 - k) * a))
	if n in ["nihil", "namenlos", "kaisermaske"]:
		for i in (2 if n == "nihil" else 4):
			var q: float = b._anim * 1.2 + i * TAU / (2 if n == "nihil" else 4)
			if sin(q) < 0.0:
				_shard(b, Vector2(cos(q) * 74.0, -h * 0.6 + sin(q) * 30.0) + off, q, a)
	if b.kind in ["shadow", "flood", "kraken"] and b.ai != Enemy.AI.DEAD:
		b.draw_set_transform(Vector2(0, -3), 0.0, Vector2(1.0, 0.2))
		Ink.disc(b, Vector2.ZERO, b.data.size.x * 0.95, Color(0.03, 0.02, 0.09, 0.75 * a))
		b.draw_set_transform(Vector2.ZERO)
	if b.kind == "sun":
		for i in 3:
			Ink.disc(b, Vector2(0, -h * 0.5), b.data.size.x * (0.7 + 0.18 * i), Color(Color(1.0, 0.6, 0.2) if b.form != "core" else Color(0.6, 0.4, 1.0), 0.14 * a / (i + 1)))


static func _shard(b: Boss, c: Vector2, q: float, a: float) -> void:
	var d := Vector2.from_angle(q * 1.3) * 10.0
	Ink.poly(b, PackedVector2Array([c - d, c + d.orthogonal() * 0.7, c + d, c - d.orthogonal() * 0.5]), Color(0.05, 0.02, 0.1, a))
	Ink.poly(b, PackedVector2Array([c - d * 0.8, c + d.orthogonal() * 0.55, c + d * 0.8, c - d.orthogonal() * 0.38]), Color(0.95, 0.94, 1.0, a))


static func _boss_front(b: Boss, n: String, s: float, off: Vector2, a: float, fig: FotoBank.Fig, an: String, t: float, loop: bool, flip: bool) -> void:
	var h: float = b.data.size.y
	match n:
		"nihil", "namenlos", "kaisermaske":
			var m := 2 if n == "nihil" else 4
			for i in m:
				var q: float = b._anim * 1.2 + i * TAU / m
				if sin(q) >= 0.0:
					_shard(b, Vector2(cos(q) * 74.0, -h * 0.6 + sin(q) * 30.0) + off, q, a)
			if n == "namenlos" and b.phase >= 2:
				var signs := [Color(0.9, 0.2, 0.35), Color(0.4, 0.7, 1.0), Color(1.0, 0.8, 0.3), Color(0.4, 0.9, 0.5)]
				for i in 2:
					var hd := fig.spot(an, t, 1 + i, flip, loop, s) + off
					var c: Color = signs[(int(b._anim * 0.5) * 2 + i) % 4]
					Ink.disc(b, hd, 20.0 + 3.0 * sin(b._anim * 8.0), Color(c, 0.3 * a))
					Ink.disc(b, hd, 7.0, Color(c.lightened(0.4), 0.9 * a))
			if n == "kaisermaske":
				Ink.disc(b, fig.spot(an, t, 0, flip, loop, s) + off + Vector2(0, 30.0 * s), 24.0 + 4.0 * sin(b._anim * 4.0), Color(1.0, 0.9, 0.55, (0.2 if b.phase == 1 else 0.4) * a))
		"koloss":
			# Every broken tablet opens a glowing crack.
			for i in b.bar_i:
				var p := Vector2([-0.2, 0.2, 0.0, -0.12][i % 4] * b.data.size.x, -h * [0.66, 0.62, 0.5, 0.4][i % 4])
				Ink.disc(b, p, 20.0 + 3.0 * sin(b._anim * 6.0 + i), Color(1.0, 0.8, 0.35, 0.28 * a))
				Ink.line(b, p + Vector2(-9, -15), p + Vector2(3, 0), Color(1.0, 0.95, 0.7, 0.95 * a), 3.0)
				Ink.line(b, p + Vector2(3, 0), p + Vector2(-5, 14), Color(1.0, 0.95, 0.7, 0.95 * a), 3.0)
		"boss_throne":
			for i in 4:
				var p := Vector2((-11.5 if i % 2 == 0 else 11.5) * (-1.0 if flip else 1.0), -80.5 if i < 2 else -57.5) * s + off
				if i < b.bar_i:
					Ink.disc(b, p, 13.0 * s, Color(0.06, 0.04, 0.1, 0.82 * a))
				elif i == b.bar_i:
					var c: Color = [Color(0.95, 0.3, 0.45), Color(0.45, 0.75, 1.0), Color(1.0, 0.82, 0.4), Color(0.45, 1.0, 0.55)][i]
					Ink.disc(b, p, (17.0 + 2.0 * sin(b._anim * 6.0)) * s, Color(c, 0.35 * a))
		"gloeckner", "gloeckner_f":
			for i in 5:
				var ph := fmod(b._anim * 0.9 + i * 0.23, 1.0)
				Ink.rect(b, Rect2(Vector2((i - 2) * b.data.size.x * 0.2, -h * 0.8 + h * 0.6 * ph), Vector2(2.5, 8)), Color(0.6, 0.9, 1.0, 0.6 * (1.0 - ph) * a))
