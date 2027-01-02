extends "res://scripts/player/player_body.gd"
## The player (also the co-op partner's copy and every shadow clone).
## This file is the look: body, sword or fists, auras, charge effects, all
## drawn by code, no image files needed. What the player does (movement,
## combo, damage, co-op) is in player_body.gd.


const VersusHud := preload("res://scripts/versus/versus_hud.gd")
const RasenganBall := preload("res://scripts/player/rasengan_ball.gd")
const FotoHero := preload("res://foto/hero_look.gd")

var foto: Node2D              # the body in the photo look
var foto_on: CanvasItem       # where the shared form drawings go (null = here)


func _ready() -> void:
	super()
	if FotoBank.has("hero"):
		foto = FotoHero.new()
		foto.name = "Foto"
		foto.who = self
		add_child(foto)
		move_child(foto, 0)


## Current sword angle in radians (0 = pointing forward).
func _sword_angle() -> float:
	if state != State.ATTACK:
		return deg_to_rad(-120.0) if _floor() else deg_to_rad(-60.0)
	var move: Dictionary = _move()
	var arc: Vector2 = move.arc
	var t := _attack_time
	var k: float
	if t < move.startup:
		k = 0.0
	else:
		k = clampf((t - move.startup) / float(move.active), 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 3.0)  # ease out = snappy
	return deg_to_rad(lerpf(arc.x, arc.y, k))


## Aura color: evolution mode first, then the most-used path.
func _aura() -> Color:
	if skills and skills.mode != "":
		return SkillData.MODES[skills.mode].color
	var p := puppet_path if puppet else GameState.dominant_path()
	if p == "":
		return Color(0, 0, 0, 0)
	return SkillData.PATHS[p].color


func _player_hair(id: int) -> Color:
	return PLAYER_HAIR[clampi(id - 1, 0, PLAYER_HAIR.size() - 1)]


## What tells the players apart: hair and name.
func _own_color() -> Color:
	if VersusData.on() and guard:
		return Versus.match_node.color_of(fighter)
	return _player_hair(net_owner if puppet else (Net.spieler if Net.in_room() else 1))


func _draw() -> void:
	if is_clone:
		# Small HP bar over every clone (yours and the partner's).
		var cw := 32.0 * clampf(hp / maxf(1.0, float(stats.get("max_hp", 100.0))), 0.0, 1.0)
		Ink.rect(self, Rect2(-16, -104, 32, 3), Color(0, 0, 0, 0.5))
		Ink.rect(self, Rect2(-16, -104, cw, 3), Color(0.85, 0.9, 1.0))
		if burns_out():
			# Below it the energy it lives on.
			var left := clampf(energy / maxf(1.0, float(stats.get("max_energy", 100.0))), 0.0, 1.0)
			Ink.rect(self, Rect2(-16, -100, 32, 3), Color(0, 0, 0, 0.5))
			Ink.rect(self, Rect2(-16, -100, 32.0 * left, 3), Color(0.3, 0.6, 1.0))
	elif puppet or (VersusData.on() and guard and self != Versus.match_node.main.player):
		# Name tag over the partner (versus: over everyone else).
		var font := ThemeDB.fallback_font
		var tag: String = Versus.match_node.name_of(fighter) if VersusData.on() else Lang.t("Spieler %d  %s") % [net_owner, puppet_name]
		var w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_set_transform(Vector2(-w * 0.5, -112), 0.0, Vector2(1.0, MapGen.text_y()))
		draw_string_outline(font, Vector2.ZERO, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2.ZERO, tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _own_color().lightened(0.3))
		draw_set_transform(Vector2.ZERO)
		var hpw := 40.0 * clampf(hp / maxf(1.0, float(stats.get("max_hp", 100.0))), 0.0, 1.0)
		Ink.rect(self, Rect2(-20, -106, 40, 4), Color(0, 0, 0, 0.6))
		Ink.rect(self, Rect2(-20, -106, hpw, 4), Color(0.4, 1.0, 0.5))
		if VersusData.teams():
			VersusHud.team_sign(self, Versus.match_node.fighters[fighter].team, Vector2(-w * 0.5 - 14.0, -117), 9.0)
	var f := facing
	# Blink while invulnerable after a hit.
	var blinking: bool = _iframes > 0.0 and state != State.HURT and not (guard and guard.steady())
	self_modulate.a = 0.55 if blinking and Settings.reduce_flashes else 1.0
	if foto:
		foto.self_modulate.a = self_modulate.a
	if foto == null and blinking and not Settings.reduce_flashes and int(_iframes * 20.0) % 2 == 0:
		return

	var path := puppet_path if puppet else GameState.dominant_path()
	var mode: String = skills.mode if skills else ""

	# --- Sonnenform: stage shown (flickers while transforming) ---
	var modes: Array = skills.modes if skills else []
	var powering: bool = skills != null and skills.powering_up()
	var ssj: int = skills.ssj_stage if (skills and "super_saiyan" in modes) else 0
	if powering and (Settings.reduce_flashes or int(_anim * 14.0) % 2 == 0):
		ssj = skills.powerup_target
	var ssj_lvl := puppet_ssj_lvl if puppet else GameState.prof_level("super_saiyan")

	# --- Aura (behind the body) ---
	var aura := _aura()
	if ssj > 0 or powering:
		_draw_sun_aura(ssj, ssj_lvl, powering)
	elif aura.a > 0.0:
		var strength := 0.25 if mode != "" else clampf((puppet_path_lvl if puppet else GameState.path_level(path)) * 0.01, 0.0, 0.18)
		for i in 3:
			var r := 46.0 + i * 12.0 + sin(_anim * 9.0 + i * 1.7) * 5.0
			Ink.disc(self, Vector2(0, -44), r, Color(aura, strength / (i + 1)))
		if mode != "":
			# Motes rising from the aura
			for i in 7:
				var h := fmod(_anim * 70.0 + i * 31.0, 110.0)
				var x := sin(_anim * 2.0 + i * 2.3) * (30.0 - h * 0.12)
				var k := 1.0 - h / 110.0
				_diamond(Vector2(x, -h), 2.0 + 3.0 * k, Color(aura.lightened(0.25), 0.7 * k))
	if "dusk" in modes:
		_draw_shadows(puppet_shadows if puppet else skills.shadow_count(), f, _stage_of("dusk"))
	if ssj > 0:
		_draw_sun_halo(ssj, f)
		_draw_sun_motes(ssj, ssj_lvl)
	if "sage" in modes:
		_draw_root_circle(_stage_of("sage"))
	if "gear" in modes:
		_draw_tide_swirl(_stage_of("gear"))
	if shield > 0.0:
		draw_arc(Vector2(0, -44), 52.0, 0, TAU, 32, Color(0.5, 0.8, 1.0, 0.6), 3.0)
	if "bankai" in modes:
		_draw_embers(_stage_of("bankai"), f)
	if flying:
		# Light trail under the feet while flying.
		for i in 3:
			var y := 6.0 + i * 14.0 + fmod(_anim * 120.0, 14.0)
			Ink.disc(self, Vector2(sin(_anim * 20.0 + i) * 4.0, y), 10.0 - i * 3.0, Color(0.7, 0.95, 1.0, 0.35 - i * 0.1))

	if state == State.DEAD:
		draw_set_transform(Vector2(0, -10), PI * 0.5 * -f, Vector2.ONE)
	else:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(_squash.x, _squash.y))

	if foto:
		draw_set_transform(Vector2.ZERO)
		foto.scale = _squash if state != State.DEAD else Vector2.ONE
		foto.show_body(false)
		_draw_charge(f)
		return

	var flash := invulnerable and state == State.DASH
	var coat := Color(0.13, 0.22, 0.29) if not flash else Color(0.6, 0.9, 1.0)
	if state == State.HURT:
		coat = Color(0.9, 0.3, 0.3)
	var trim := Color(0.80, 0.66, 0.36)
	var skin := Color(1.0, 0.82, 0.66)
	var hair := _own_color()
	var scarf := Color(0.9, 0.2, 0.25)
	if path == "technique":
		scarf = Color(0.35, 0.75, 0.45)
	elif path == "shadow":
		scarf = Color(0.56, 0.42, 0.85)
	elif path == "power":
		scarf = Color(0.3, 0.5, 0.95)
	# (The hair keeps the player's own color in every form.)
	if ssj > 0:
		trim = Color(1.0, 0.9, 0.5)
		scarf = Color(1.0, 0.8, 0.3) if ssj < 4 else Color(0.95, 0.95, 1.0)
	if "sage" in modes:
		trim = Color(0.65, 0.9, 0.35)
		scarf = Color(0.35, 0.65, 0.25)
	if "gear" in modes:
		trim = Color(0.7, 0.95, 1.0)
		scarf = Color(0.2, 0.6, 0.95)
	if "bankai" in modes:
		coat = Color(0.33, 0.31, 0.33) if state != State.HURT else coat
		scarf = Color(1.0, 0.45, 0.12)
	if "dusk" in modes:
		scarf = Color(0.56, 0.55, 0.95)
		if modes.size() == 1:
			coat = Color(0.17, 0.15, 0.32) if state != State.HURT else coat
			trim = Color(0.75, 0.74, 1.0)
	if is_fist() and modes.is_empty():
		# Brawler look: open vest, red sash
		coat = coat.lerp(Color(0.35, 0.2, 0.12), 0.6) if state != State.HURT else coat

	# Legs (simple run cycle)
	var moving := absf(velocity.x) > 30.0 and _floor() and state == State.NORMAL
	var swing := sin(_run_cycle) * 10.0 if moving else 0.0
	var air := not _floor()
	var leg_l := Vector2(-6 + swing, 0) if not air else Vector2(-10, -8)
	var leg_r := Vector2(6 - swing, 0) if not air else Vector2(8, -14)
	Ink.line(self, Vector2(-5, -30), leg_l, coat, 8.0)
	Ink.line(self, Vector2(5, -30), leg_r, coat, 8.0)

	# Torso / coat
	var lean := 4.0 * f if (moving or state != State.NORMAL) else 0.0
	var torso := PackedVector2Array([
		Vector2(-13 + lean, -64), Vector2(13 + lean, -64),
		Vector2(16, -26), Vector2(-16, -26),
	])
	Ink.poly(self, torso, coat)
	Ink.line(self, Vector2(-15, -36), Vector2(15, -36), trim, 3.0)  # belt
	if "bankai" in modes:
		# Schwarzglut: an ash-gray coat with glowing cracks.
		var glow := Color(1.0, 0.5 + 0.12 * sin(_anim * 5.0), 0.12)
		var heat := _stage_of("bankai")   # brighter and wider with every stage
		glow = glow.lerp(Color(1.0, 0.95, 0.75), 0.22 * (heat - 1))
		for crack: Array in [
			[Vector2(-8, -61), Vector2(-3, -53), Vector2(-9, -46), Vector2(-4, -39)],
			[Vector2(9, -60), Vector2(4, -50), Vector2(10, -43)],
			[Vector2(-3, -53), Vector2(4, -50)],
			[Vector2(-10, -33), Vector2(-6, -27)], [Vector2(8, -33), Vector2(11, -27)]]:
			var pts := PackedVector2Array(crack)
			for i in pts.size():
				pts[i].x += lean * clampf((-pts[i].y - 26.0) / 38.0, 0.0, 1.0)
			draw_polyline(pts, Color(glow, 0.35), 4.0 + heat)
			draw_polyline(pts, glow, 1.7 + 0.3 * heat)
	if "gear" in modes:
		_draw_water_armor(lean, _stage_of("gear"))
	if "dusk" in modes:
		# Zwielicht: the half that faces away is night.
		Ink.poly(self, PackedVector2Array([Vector2(-13 * f + lean, -64), Vector2(lean, -64), Vector2(3 * f, -45), Vector2(-2 * f, -26), Vector2(-16 * f, -26)]), Color(0.05, 0.04, 0.12, 0.85))
	# Scarf flowing behind
	var flow := -f * (14.0 + absf(velocity.x) * 0.03)
	Ink.poly(self, PackedVector2Array([
		Vector2(-8 + lean, -66), Vector2(8 + lean, -66),
		Vector2(flow + lean, -58 + sin(_run_cycle * 0.7) * 3.0),
	]), scarf)

	# Head + hair combed back into a short tail
	var head := Vector2(lean, -76)
	Ink.disc(self, head, 11.0, skin)
	var sway := sin(_run_cycle * 0.7 + _anim * 2.0) * 2.0
	var hair_pts := PackedVector2Array()
	for p: Vector2 in [Vector2(12, -4), Vector2(11, -12), Vector2(3, -16), Vector2(-7, -14),
			Vector2(-13, -6), Vector2(-12, 4), Vector2(-6, -4), Vector2(3, -7)]:
		hair_pts.append(head + Vector2(p.x * f, p.y))  # mirror with facing
	Ink.poly(self, hair_pts, hair)
	Ink.poly(self, PackedVector2Array([head + Vector2(-10 * f, -10), head + Vector2(-12 * f, -2),
		head + Vector2(-25 * f, 5 + sway)]), hair)
	Ink.line(self, head + Vector2(-11 * f, -10), head + Vector2(-13 * f, -3), trim, 3.0)   # hair tie
	if "dusk" in modes:
		var night := PackedVector2Array([head + Vector2(0, -11)])
		for i in 9:
			night.append(head + Vector2(-f * sin(i * PI / 8.0) * 11.0, -cos(i * PI / 8.0) * 11.0))
		Ink.poly(self, night, Color(0.05, 0.04, 0.12, 0.8))
	if "sage" in modes:
		_draw_antlers(head, f, _stage_of("sage"))
	Ink.disc(self, head + Vector2(5 * f, -1), 2.0, Color(0.1, 0.1, 0.15) if not "bankai" in modes else Color(1.0, 0.5, 0.1))
	if powering:
		# Scream: open mouth and shout lines.
		var mouth := head + Vector2(6 * f, 5)
		Ink.disc(self, mouth, 3.0 + sin(_anim * 40.0) * 0.8, Color(0.25, 0.05, 0.05))
		for i in 3:
			var ray := deg_to_rad(-35.0 + i * 30.0)
			var d := Vector2(cos(ray) * f, sin(ray))
			var r0 := 16.0 + fmod(_anim * 120.0 + i * 7.0, 14.0)
			Ink.line(self, mouth + d * r0, mouth + d * (r0 + 9.0), Color(1, 1, 1, 0.8), 2.0)
	if is_fist():
		_draw_fists(f, lean, modes)
		draw_set_transform(Vector2.ZERO)
		_draw_charge(f)
		return

	# Sword: hand at shoulder, blade rotates with the swing
	var hand := Vector2(8 * f + lean, -50)
	var ang := _sword_angle()
	var dir := Vector2(cos(ang) * f, sin(ang))
	var blade_len := 62.0 * stat("reach_mult")
	var blade_col := Color(0.85, 0.9, 1.0)
	var blade_w := 4.0
	if path == "sword":
		blade_col = Color(0.75, 0.78, 0.85)
		blade_w = 6.0
	var forged := Economy.weapon("sword") if not puppet else ""
	if forged != "":
		blade_col = EconomyData.WEAPONS[forged].color
		blade_w = 6.0
	if "gear" in modes:
		blade_col = Color(0.35, 0.75, 1.0)
	if path == "power" and mode == "":
		Ink.disc(self, hand + dir * 4.0, 7.0, Color(0.5, 0.55, 0.62))   # iron glove
	Ink.line(self, hand - dir * 10.0, hand, Color(0.3, 0.2, 0.15), 5.0)          # grip
	Ink.line(self, hand + dir.orthogonal() * 6.0, hand - dir.orthogonal() * 6.0, Color(0.85, 0.7, 0.2), 4.0)  # guard
	if "bankai" in modes:
		_draw_ember_blade(hand, dir, blade_len, _stage_of("bankai"))
	else:
		Ink.line(self, hand, hand + dir * blade_len, blade_col, blade_w)              # blade
		Ink.line(self, hand, hand + dir * blade_len, Color(1, 1, 1, 0.6), 1.5)

	# Slash trail during active frames
	if state == State.ATTACK:
		var move: Dictionary = _move()
		var t := _attack_time
		if t >= move.startup and t <= move.startup + move.active + 0.06:
			var arc: Vector2 = move.arc
			var a0 := deg_to_rad(arc.x)
			var a1 := ang
			var fade := 1.0 - clampf((t - move.startup - move.active) / 0.06, 0.0, 1.0)
			var trail_col := Color(0.7, 0.9, 1.0, 0.55 * fade)
			if _combo_index == _combo().size() - 1:
				trail_col = Color(1.0, 0.8, 0.4, 0.65 * fade)
			if "bankai" in modes:
				trail_col = Color(1.0, 0.42, 0.1, 0.7 * fade)
			elif aura.a > 0.0:
				trail_col = Color(aura.lerp(trail_col, 0.5), trail_col.a)
			# Mirror angles when facing left.
			if f < 0.0:
				a0 = PI - a0
				a1 = PI - a1
			draw_arc(hand, blade_len * 0.8, a0, a1, 16, trail_col, 18.0)
			draw_arc(hand, blade_len * 0.98, a0, a1, 16, Color(1, 1, 1, 0.8 * fade), 3.0)

	draw_set_transform(Vector2.ZERO)
	_draw_charge(f)


func _diamond(at: Vector2, r: float, c: Color) -> void:
	Ink.poly(self, PackedVector2Array([at + Vector2(0, -r * 1.5), at + Vector2(r, 0), at + Vector2(0, r * 1.5), at + Vector2(-r, 0)]), c)


## Stage (1-4) of one of the active evolutions: every stage shows more.
func _stage_of(m: String) -> int:
	if puppet and not VersusData.on():   # (in a match all have the same masteries)
		return clampi(int(puppet_stages.get(m, 1)), 1, 4)
	return MasteryData.evo_stage(GameState.prof_level(m))


## Schwarzglut: sparks rising, from the third stage on flames on the back, at
## last a crown of embers over the head.
func _draw_embers(stage: int, f: float) -> void:
	for i in 4 * (stage - 1):
		var k := fmod(_anim * 0.9 + i * 0.31, 1.0)
		var at := Vector2(sin(i * 2.4 + _anim) * 30.0, -6.0 - k * 100.0)
		_diamond(at, 1.5 + 2.5 * (1.0 - k), Color(1.0, 0.55 + 0.3 * k, 0.2, 1.0 - k))
	if stage >= 3:
		for i in 5:
			var out := Vector2(-f * (0.55 + 0.12 * i), -1.05 + 0.32 * i).normalized()
			var from := Vector2(-6.0 * f, -58.0 + i * 5.0)
			var ln := (30.0 + 7.0 * (stage - 3)) * (0.8 + 0.25 * absf(sin(_anim * 9.0 + i * 1.9)))
			Ink.poly(self, PackedVector2Array([from + out.orthogonal() * 7.0, from + out * ln, from - out.orthogonal() * 7.0]), Color(1.0, 0.4, 0.1, 0.75))
			Ink.poly(self, PackedVector2Array([from + out.orthogonal() * 3.5, from + out * ln * 0.6, from - out.orthogonal() * 3.5]), Color(1.0, 0.85, 0.4, 0.85))
	if stage >= 4:
		for i in 7:
			var a := PI + (i + 0.5) * PI / 7.0
			var p := Vector2(0, -88) + Vector2(cos(a) * 21.0, sin(a) * 13.0 - 6.0)
			_diamond(p, 3.4 + (1.8 if i == 3 else 0.0) + 0.5 * sin(_anim * 6.0 + i), Color(1.0, 0.72, 0.3))


## Schwarzglut blade: broken into shards that hang in the air behind each
## other, black cores with a glowing edge.
func _draw_ember_blade(hand: Vector2, dir: Vector2, blade_len: float, stage: int) -> void:
	var on: CanvasItem = foto_on if foto_on else self
	var side := dir.orthogonal()
	Ink.line(on, hand, hand + dir * blade_len, Color(1.0, 0.45, 0.1, 0.22), 9.0 + 3.0 * stage)
	var n := 4 + stage
	var edge := Color(1.0, 0.5, 0.12).lerp(Color(1.0, 0.93, 0.7), 0.25 * (stage - 1))
	for i in n:
		var a := blade_len * (float(i) + 0.12) / n
		var b := blade_len * (float(i) + 0.88) / n
		var off := side * sin(_anim * 5.0 + i * 1.6) * (1.0 + i * 0.7)
		var w := (5.5 - 3.0 * i / n) * (0.9 + 0.1 * stage)
		var p0 := hand + dir * a + off
		var p1 := hand + dir * b + off
		var mid := p0.lerp(p1, 0.45)
		var pts := PackedVector2Array([p0, mid + side * w, p1, mid - side * w])
		Ink.poly(on, pts, Color(0.16, 0.12, 0.13))
		pts.append(p0)
		on.draw_polyline(pts, edge, 1.7 + 0.3 * stage)


## Wurzelwacht: antlers of light.
func _draw_antlers(head: Vector2, f: float, stage: int) -> void:
	var on: CanvasItem = foto_on if foto_on else self
	var big := 0.9 + 0.12 * stage
	var c := Color(0.8, 1.0, 0.5, 0.9 + 0.1 * sin(_anim * 4.0))
	for side: float in [-1.0, 1.0]:
		var base := head + Vector2(side * 6.0 - f * 2.0, -12)
		var stem := PackedVector2Array([base, base + Vector2(side * 7, -10) * big, base + Vector2(side * 9, -22) * big, base + Vector2(side * 5, -32) * big])
		on.draw_polyline(stem, Color(c, 0.25), 7.0)
		on.draw_polyline(stem, c, 2.5)
		Ink.line(on, stem[1], stem[1] + Vector2(side * 11, -5), c, 2.0)
		Ink.line(on, stem[2], stem[2] + Vector2(side * 9, -8), c, 2.0)
		if stage >= 2:   # they blossom
			for at: Vector2 in [stem[1] + Vector2(side * 11, -5), stem[2] + Vector2(side * 9, -8), stem[3]]:
				Ink.disc(on, at, 2.0 + 0.6 * stage, Color(1.0, 0.75, 0.85, 0.95))
				Ink.disc(on, at, 1.2, Color(1.0, 0.95, 0.6))
		if stage >= 3:
			Ink.line(on, stem[2], stem[2] + Vector2(side * 16, 3), c, 2.0)
			Ink.line(on, stem[3], stem[3] + Vector2(side * 10, -9), c, 2.0)


## Wurzelwacht: roots of light on the ground and leaves circling the body.
func _draw_root_circle(stage: int) -> void:
	if stage >= 4:
		_draw_world_tree()
	var roots := 4 + 2 * stage
	for i in roots:
		var x := (i - (roots - 1) * 0.5) * 17.0
		var bend := sin(_anim * 2.0 + i) * 4.0
		draw_polyline(PackedVector2Array([Vector2(x * 0.3, 0), Vector2(x * 0.8, -4 + bend * 0.3), Vector2(x * 1.3, -1)]), Color(0.6, 0.9, 0.35, 0.7), 2.5)
	var leaves := 3 + 2 * stage
	for i in leaves:
		var a := _anim * 1.6 + i * TAU / leaves
		var at := Vector2(cos(a) * (32.0 + 4.0 * stage), -46.0 + sin(a * 1.3) * 30.0)
		var d := Vector2.from_angle(a * 2.0) * 6.0
		Ink.poly(self, PackedVector2Array([at - d, at + d.orthogonal() * 0.45, at + d, at - d.orthogonal() * 0.45]), Color(1.0, 0.75, 0.85, 0.9) if stage >= 2 and i % 3 == 0 else Color(0.55, 0.85, 0.35, 0.9))


## Wurzelwacht, last stage: a tree of light behind the player.
func _draw_world_tree() -> void:
	var c := Color(0.6, 0.95, 0.4, 0.4)
	Ink.line(self, Vector2(0, 0), Vector2(0, -96), c, 12.0)
	for side: float in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([Vector2(0, -60), Vector2(side * 22, -86), Vector2(side * 40, -122)]), c, 6.0)
		draw_polyline(PackedVector2Array([Vector2(0, -84), Vector2(side * 10, -112), Vector2(side * 16, -140)]), c, 5.0)
	for i in 7:
		var at := Vector2((i - 3) * 17.0, -150.0 + absf(i - 3) * 9.0 + sin(_anim * 1.5 + i) * 2.0)
		Ink.disc(self, at, 17.0, Color(0.55, 0.9, 0.4, 0.28))


## Zwielicht: the shadows of the clones behind the player. They move along,
## a moment late, and swing when the player swings.
func _draw_shadows(n: int, f: float, stage: int) -> void:
	var ang := _sword_angle()
	if stage >= 3:
		# The night rises behind them: a half moon, at last a full one.
		var moon := Vector2(-10.0 * f, -84.0)
		Ink.disc(self, moon, 40.0, Color(0.6, 0.58, 1.0, 0.18))
		if stage == 3:
			var half := PackedVector2Array()
			for i in 13:
				half.append(moon + Vector2.from_angle(PI * 0.5 + i * PI / 12.0) * Vector2(30.0 * f, 30.0))
			for i in range(1, 12):
				half.append(moon + Vector2.from_angle(PI * 1.5 - i * PI / 12.0) * Vector2(10.0 * f, 30.0))
			Ink.poly(self, half, Color(0.86, 0.86, 1.0, 0.9))
		else:
			Ink.disc(self, moon, 30.0, Color(0.86, 0.86, 1.0, 0.9))
	for i in n:
		var side := -1.0 if i % 2 == 0 else 0.55
		var at := Vector2(side * f * (20.0 + 13.0 * (i / 2)) + sin(_anim * 2.0 + i * 1.7) * 3.0 - velocity.x * 0.012 * (i + 1), -2.0 * i)
		var a := 0.6 - 0.05 * i
		var c := Color(0.13, 0.1, 0.28, a)
		Ink.poly(self, PackedVector2Array([at + Vector2(-11, -62), at + Vector2(11, -62), at + Vector2(14, -10), at + Vector2(3, 0), at + Vector2(-14, -8)]), c)
		Ink.disc(self, at + Vector2(0, -74), 10.0, c)
		Ink.disc(self, at + Vector2(4 * f, -75), 1.5 + 0.4 * stage, Color(0.75, 0.73, 1.0, a + 0.2))
		if stage >= 2:   # a rim of moonlight
			draw_polyline(PackedVector2Array([at + Vector2(-14 * f, -8), at + Vector2(-11 * f, -62), at + Vector2(-7 * f, -82)]), Color(0.7, 0.68, 1.0, 0.25 + 0.15 * stage), 2.0)
		var dir := Vector2(cos(ang) * f, sin(ang))
		var hand := at + Vector2(8 * f, -50)
		Ink.line(self, hand, hand + dir * (46.0 if is_fist() else 58.0), Color(0.6, 0.58, 1.0, a * (0.9 if state == State.ATTACK else 0.4)), 2.4 + 0.6 * stage)


## Flutform: two rings of water turning around the legs.
func _draw_tide_swirl(stage: int) -> void:
	for i in 1 + stage:
		draw_set_transform(Vector2(0, -10.0 - i * 16.0), 0.0, Vector2(1.0, 0.28))
		var a := _anim * (5.0 if i % 2 == 0 else -4.0)
		for k in 3:
			draw_arc(Vector2.ZERO, 28.0 + 4.0 * stage - i * 5.0, a + k * TAU / 3.0, a + k * TAU / 3.0 + 1.5, 10, Color(0.45, 0.8, 1.0, 0.75).lerp(Color(0.85, 0.97, 1.0, 0.8), 0.15 * i), 6.0)
	draw_set_transform(Vector2.ZERO)
	if stage >= 3:
		# Waves rearing up on both sides
		for side: float in [-1.0, 1.0]:
			var h := (34.0 if stage == 3 else 62.0) + sin(_anim * 4.0 + side) * 4.0
			var x := side * 38.0
			var crest := PackedVector2Array([Vector2(x + side * 16.0, 0), Vector2(x + side * 15.0, -h * 0.55), Vector2(x + side * 4.0, -h * 0.95), Vector2(x - side * 12.0, -h), Vector2(x - side * 2.0, -h * 0.72), Vector2(x, -h * 0.35), Vector2(x - side * 6.0, 0)])
			Ink.poly(self, crest, Color(0.2, 0.6, 1.0, 0.55))
			draw_polyline(crest.slice(1, 5), Color(0.9, 0.98, 1.0, 0.95), 2.5)


## Flutform: breastplate and shoulders of clear water.
func _draw_water_armor(lean: float, stage: int) -> void:
	var water := Color(0.3, 0.7, 1.0, 0.65)
	var foam := Color(0.85, 0.97, 1.0, 0.95)
	var wob := sin(_anim * 6.0) * 1.5
	Ink.poly(self, PackedVector2Array([Vector2(-13 + lean, -63), Vector2(13 + lean, -63), Vector2(12, -44 + wob), Vector2(0, -38 - wob), Vector2(-12, -44 + wob)]), water)
	draw_polyline(PackedVector2Array([Vector2(-12, -44 + wob), Vector2(0, -38 - wob), Vector2(12, -44 + wob)]), foam, 2.0)
	for side: float in [-1.0, 1.0]:
		var c := Vector2(side * 14.0 + lean, -62)
		var r := 7.0 + stage + wob * 0.5
		Ink.disc(self, c, r, water)
		draw_arc(c, r, PI, TAU, 10, foam, 2.0)
	if stage >= 4:   # crown of foam
		for i in 5:
			var x := (i - 2) * 5.0 + lean
			Ink.poly(self, PackedVector2Array([Vector2(x - 3.0, -88), Vector2(x, -97 - absf(sin(_anim * 5.0 + i)) * 5.0 - (4.0 if i == 2 else 0.0)), Vector2(x + 3.0, -88)]), foam)


## Sonnenform aura: a quiet disc of light that grows with the stage and
## the mastery; while transforming a sunbeam falls on the player.
func _draw_sun_aura(stage: int, lvl: int, powering: bool) -> void:
	var gold := Color(1.0, 0.82, 0.35) if stage < 4 else Color(0.85, 0.85, 1.0)
	var aura := MasteryData.ssj_aura_scale(lvl) * float(MasteryData.SSJ_STAGES[maxi(stage, 1) - 1].aura)
	if powering:
		aura *= 1.15 + (0.0 if Settings.reduce_flashes else 0.1 * sin(_anim * 30.0))
		# Sunbeam: wide at the top, narrow at the feet
		var w := 26.0 * aura
		for k: float in [1.0, 0.45]:
			Ink.poly(self, PackedVector2Array([Vector2(-w * 2.0 * k, -420), Vector2(w * 2.0 * k, -420), Vector2(w * k, 4), Vector2(-w * k, 4)]), Color(1.0, 0.93, 0.65, 0.17))
	# Bigger aura = thinner, so the fight stays readable.
	var strength := 0.2 / sqrt(aura)
	for i in 3:
		Ink.disc(self, Vector2(0, -44), (40.0 + i * 13.0 + sin(_anim * 3.0) * 2.0) * aura, Color(gold, strength / (i + 1)))


## Sonnenform sign: rings of light behind the back, one more per stage.
## The last stage (Finsternis) is a black sun with a white rim.
func _draw_sun_halo(stage: int, f: float) -> void:
	var c := Vector2(-3.0 * f, -66)
	var gold := Color(1.0, 0.86, 0.42)
	if stage >= 4:
		for i in 16:
			var d := Vector2.from_angle(_anim * 0.4 + i * TAU / 16.0)
			var ln := 47.0 + (12.0 if i % 2 == 0 else 5.0) + sin(_anim * 4.0 + i * 1.7) * 3.0
			Ink.poly(self, PackedVector2Array([c + d * 32.0 + d.orthogonal() * 4.0, c + d * ln, c + d * 32.0 - d.orthogonal() * 4.0]), Color(0.95, 0.95, 1.0, 0.85))
		Ink.disc(self, c, 35.0, Color(1, 1, 1, 0.95))
		Ink.disc(self, c, 32.0, Color(0.03, 0.02, 0.08))
		return
	for i in stage:
		var r := 24.0 + i * 9.0
		draw_arc(c, r, 0, TAU, 40, Color(gold, 0.25), 6.0)
		draw_arc(c, r, 0, TAU, 40, Color(gold.lightened(0.3), 0.95), 2.0)
		# Small rays that turn, every ring the other way
		var n := 8 + i * 4
		for k in n:
			var d := Vector2.from_angle(_anim * (0.6 if i % 2 == 0 else -0.5) + k * TAU / n)
			Ink.line(self, c + d * (r + 1.0), c + d * (r + 5.0), Color(gold.lightened(0.3), 0.9), 2.0)


## Glints of light around the body: more and bigger with stage and mastery.
func _draw_sun_motes(stage: int, lvl: int) -> void:
	var n := mini(3 + int(MasteryData.ssj_spark_rate(lvl) * (1.0 + 0.8 * (stage - 1)) * 0.4), 11)
	var size := minf(MasteryData.ssj_spark_size(lvl) * (0.7 + 0.1 * (stage - 1)), 1.6)
	var spread := 34.0 * MasteryData.ssj_aura_scale(lvl)
	for i in n:
		var k := fmod(_anim * 0.8 + i * 0.37, 1.0)
		var at := Vector2(sin(i * 2.4) * spread, -10.0 - fmod(i * 41.0, 80.0) - k * 34.0)
		var a := sin(k * PI)
		var r := (2.0 + 2.5 * a) * size
		Ink.line(self, at - Vector2(r * 1.6, 0), at + Vector2(r * 1.6, 0), Color(1.0, 0.95, 0.75, a), 1.5)
		Ink.line(self, at - Vector2(0, r * 2.2), at + Vector2(0, r * 2.2), Color(1.0, 0.95, 0.75, a), 1.5)


## Small sun in front of the hands while charging a beam; grows with the
## charge (no limit on power, the drawing stops growing at some point).
func _draw_charge(f: float) -> void:
	if skills == null or skills.charge_t < 0.0:
		return
	if skills.charge_skill in SkillData.CHARGED_SHOTS:
		_draw_charged_shot(f)
		return
	var pw: float = skills.charge_power()
	var r := MasteryData.kame_ball_radius(pw)
	var elev: float = puppet_aim if puppet else skills.aim
	var dirv: Vector2 = skills.aim_dir(f, elev)
	# The ball touches the hands and grows away from the player.
	var pos := Vector2(0, -48.0) + dirv * (14.0 + r)
	# Aim guide: where the beam will go.
	if skills.charge_t >= 0.15:
		for i in 6:
			var p0 := pos + dirv * (r + 30.0 + i * 46.0)
			Ink.line(self, p0, p0 + dirv * 22.0, Color(1.0, 0.88, 0.5, 0.5 - i * 0.07), 3.0)
	# Super / Zenitlanze: own colors and a bigger halo.
	var tier: int = puppet_kame_tier if puppet else skills.kame_tier()
	var cols: Array = MasteryData.kame_colors(tier)
	var col: Color = cols[0]
	var flick := 1.0 + 0.08 * sin(_anim * 40.0)
	Ink.disc(self, pos, r * (1.5 + 0.3 * tier) * flick, Color(col, 0.18))
	# Rays turning around the disc, more of them per tier
	var n := 8 + 4 * tier
	for i in n:
		var d := Vector2.from_angle(_anim * 1.5 + i * TAU / n)
		var ln := r * (1.45 if i % 2 == 0 else 1.25) * flick
		Ink.poly(self, PackedVector2Array([pos + d * r * 0.8 + d.orthogonal() * r * 0.16, pos + d * ln, pos + d * r * 0.8 - d.orthogonal() * r * 0.16]), Color(col, 0.85))
	Ink.disc(self, pos, r * 0.95, Color(col, 0.85))
	Ink.disc(self, pos, r * 0.6, Color(cols[1], 0.95))
	# The tip of the lance already shows
	var tip := pos + dirv * r * (1.9 + 0.2 * tier)
	Ink.poly(self, PackedVector2Array([pos + dirv.orthogonal() * r * 0.3, tip, pos - dirv.orthogonal() * r * 0.3]), Color(cols[1], 0.9))
	# Light being pulled in
	for i in 4:
		var a := _anim * 2.0 + i * TAU / 4.0
		var d := r * 2.4 - fmod(_anim * 120.0 + i * 13.0, r * 1.2 + 6.0)
		Ink.line(self, pos + Vector2.from_angle(a) * d, pos + Vector2.from_angle(a) * (d - 8.0), Color(col.lightened(0.4), 0.8), 2.0)


## Leerenschnitt / Mahlstrom being charged: the rift or the whirl opens in front
## of the hands, as big as it will fly off.
func _draw_charged_shot(f: float) -> void:
	if skills.charge_t < 0.1:
		return   # a tap
	var size: float = puppet_shot_size if puppet and puppet_shot_size > 0.0 else skills.shot_preview()
	var dirv: Vector2 = skills.aim_dir(f, puppet_aim if puppet else skills.aim)
	var full: bool = skills.charge_power() >= 1.0
	var flick := 1.0 + 0.05 * sin(_anim * 40.0)
	var col: Color
	var reach := 26.0
	var from := Vector2(0, -48.0)
	if skills.charge_skill == "getsuga":
		var cols: Array = MasteryData.getsuga_colors(0 if puppet else MasteryData.getsuga_tier(GameState.prof_level("getsuga")), skills.has_mode("bankai"))
		col = cols[0]
		var half := MasteryData.GETSUGA_BASE_HALF_HEIGHT * size * flick
		var w := 9.0 * size
		var side := dirv.orthogonal()
		var at := from + dirv * (30.0 + w)
		for layer: Array in [[1.08, 2.0, Color(col, 0.2)], [1.0, 1.1, Color(col, 0.75 if full else 0.5)], [0.86, 0.55, Color(cols[1], 0.85)]]:
			var h: float = half * float(layer[0])
			var b: float = w * float(layer[1])
			Ink.poly(self, PackedVector2Array([at - side * h - dirv * b, at - side * h * 0.4 + dirv * b * 0.8, at + side * h * 0.4 + dirv * b * 0.8,
				at + side * h - dirv * b, at + side * h * 0.35 - dirv * b * 0.7, at - side * h * 0.35 - dirv * b * 0.7]), layer[2])
		reach += w * 2.0
		# Air torn into the rift
		for i in 5:
			var k := fmod(_anim * 1.8 + i * 0.23, 1.0)
			var p := at + side * (i - 2.0) * half * 0.42 + dirv * (1.0 - k) * (26.0 + 14.0 * size)
			Ink.line(self, p, p + dirv * 9.0, Color(col.lightened(0.3), k * 0.8), 2.0)
	else:
		var r := MasteryData.RAS_RADIUS * size * flick
		var elements: Array = [] if puppet else GameState.ras_elements()
		col = SkillData.ras_color(elements)
		var at := from + dirv * (16.0 + r)
		Ink.disc(self, at, r * 1.15, Color(col, 0.18))
		Ink.disc(self, at, r * 0.92, Color(col.darkened(0.55), 0.7))
		for i in 5:
			var pts := PackedVector2Array()
			for k in 7:
				var q := k / 6.0
				pts.append(at + Vector2.from_angle(_anim * 15.0 + i * TAU / 5.0 - q * 2.3) * r * lerpf(0.28, 1.15, q))
			# (as in rasengan_ball.gd: with several elements every arm shows one)
			var arm: Color = SkillData.RAS_ELEMENTS[elements[i % elements.size()]].color if elements.size() >= 2 else col.lightened(0.15 if i % 2 == 0 else 0.5)
			draw_polyline(pts, Color(arm, 0.9 if full else 0.6), maxf(2.0, r * 0.13))
		Ink.disc(self, at, r * 0.28, Color(0.02, 0.07, 0.1))
		for e: String in elements:
			RasenganBall.draw_element(self, at, e, GameState.ras_element_rank(e), r, dirv, _anim * 30.0, _anim, 0.9 if full else 0.5)
		reach += r * 2.0
	if skills.charge_t >= SkillData.TAP_TIME:   # where it will fly
		for i in 6:
			var p0 := from + dirv * (reach + 24.0 + i * 46.0)
			Ink.line(self, p0, p0 + dirv * 22.0, Color(col.lightened(0.3), 0.5 - i * 0.07), 3.0)


## Fist style: sword on the back, two fists that punch with the combo.
func _draw_fists(f: float, lean: float, modes: Array) -> void:
	# Sheathed sword across the back
	Ink.line(self, Vector2(-14 * f + lean, -70), Vector2(10 * f + lean, -30), Color(0.25, 0.2, 0.2), 5.0)
	var skin := Color(1.0, 0.82, 0.66)
	var fist_col := skin
	if (GameState.has_perk("fist", "armament") and not puppet) or "gear" in modes:
		fist_col = Color(0.5, 0.55, 0.62)   # iron glove
	var size := 7.0 * (1.6 if "gear" in modes else 1.0)
	var shoulder := Vector2(6 * f + lean, -56)
	var back_shoulder := Vector2(-4 * f + lean, -56)
	# Guard pose
	var front := shoulder + Vector2(16 * f, 4)
	var back := back_shoulder + Vector2(12 * f, -2)
	if state == State.ATTACK:
		var move: Dictionary = _move()
		var t := _attack_time
		var k := 0.0
		if t >= move.startup:
			k = clampf((t - move.startup) / float(move.active), 0.0, 1.0)
			k = 1.0 - pow(1.0 - k, 3.0)
		var reach := 40.0 * stat("reach_mult") * fist_reach()
		var hgt: float = -float(move.get("punch", 0.0)) * 30.0
		var punch_end := shoulder + Vector2(reach * f, hgt)
		if _combo_index % 2 == 1:
			back = back_shoulder.lerp(back_shoulder + Vector2(reach * 1.1 * f, hgt), k)
		else:
			front = front.lerp(punch_end, k)
		# Impact streaks
		if k > 0.2 and k < 1.0:
			var tip := back if _combo_index % 2 == 1 else front
			var c := _aura() if _aura().a > 0.0 else Color(1.0, 0.85, 0.5)
			for i in 3:
				Ink.line(self, tip - Vector2(f * (12 + i * 8), -6 + i * 6), tip - Vector2(f * (26 + i * 10), -6 + i * 6), Color(c, 0.6 * (1.0 - k)), 3.0)
			if _combo_index == _combo().size() - 1:
				Ink.disc(self, tip, 20.0 * k, Color(c, 0.25 * (1.0 - k)))
	# Sleeve up to the elbow; a fist that flies further hangs on a chain.
	for arm: Array in [[back_shoulder, back], [shoulder, front]]:
		var a0: Vector2 = arm[0]
		var a1: Vector2 = arm[1]
		var elbow := a0 + (a1 - a0).limit_length(20.0)
		Ink.line(self, a0, elbow, Color(0.12, 0.2, 0.27), 6.0)
		var gap := elbow.distance_to(a1)
		if gap > 14.0:
			var along := (a1 - elbow).normalized()
			for i in int(gap / 8.0):
				var link := elbow + along * (i * 8.0 + 4.0)
				var half := (along if i % 2 == 0 else along * 0.6) * 4.5
				Ink.line(self, link - half, link + half, Color(0.62, 0.66, 0.74), 4.0 if i % 2 == 0 else 2.0)
		elif gap > 0.5:
			Ink.line(self, elbow, a1, skin.darkened(0.1), 5.0)
	Ink.disc(self, back, size, fist_col.darkened(0.2))
	Ink.disc(self, front, size, fist_col)
	if "gear" in modes:
		# Anchor flukes on the big fists
		for at: Vector2 in [back, front]:
			draw_arc(at, size + 3.0, (-1.3 if f > 0.0 else PI - 1.3), (1.3 if f > 0.0 else PI + 1.3), 10, Color(0.75, 0.95, 1.0), 4.0)
	# Wraps on the fists
	Ink.line(self, front + Vector2(-size * 0.6, 0), front + Vector2(size * 0.6, 0), Color(0.9, 0.9, 0.95, 0.8), 2.0)
