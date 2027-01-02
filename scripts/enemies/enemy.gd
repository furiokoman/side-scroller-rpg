class_name Enemy
extends "res://scripts/enemies/enemy_special_types.gd"
## Data-driven enemy. The type key picks stats from EnemyData.TYPES, the
## behaviour (_think) and the look (_draw, bodies in enemy_art.gd). Elites
## get a golden aura and an affix. Graphics are procedural.
##
## This is the top of five layers, see enemy_body.gd for the map.


## Behaviour per AI type. Boss overrides this.
func _think(delta: float) -> void:
	if not is_instance_valid(player) or not player.is_alive():
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)
		return
	var dx: float = player.global_position.x - global_position.x
	var dist := absf(dx)
	match data.ai:
		"melee":
			_think_melee(delta, dx, dist)
		"ranged":
			_think_ranged(delta, dx, dist)
		"flyer":
			_think_flyer(delta, dx, dist)
		"bomber":
			_think_bomber(delta, dx, dist)
		"assassin":
			_think_assassin(delta, dx, dist)
		"shaman":
			_think_shaman(delta, dx, dist)
		"charger":
			_think_charger(delta, dx, dist)
		"leaper":
			_think_leaper(delta, dx, dist)
		"golem":
			_think_golem(delta, dx, dist)
		"wisp":
			_think_wisp(delta, dx, dist)
		"banner":
			_think_banner(delta, dx, dist)
		"burrower":
			_think_burrower(delta, dx, dist)
		"warlock":
			_think_warlock(delta, dx, dist)
		"spinner":
			_think_spinner(delta, dx, dist)
		"turret":
			_think_turret(delta, dx, dist)
		"ghost":
			_think_ghost(delta, dx, dist)
		"glitch":
			_think_glitch(delta, dx, dist)
		"grabber":
			_think_grabber(delta, dx, dist)
		"thief":
			_think_thief(delta, dx, dist)
		"knight":
			_think_knight(delta, dx, dist)
		"orb":
			# Boss helper that just hangs in the air (Sonnenkugel).
			velocity = velocity.move_toward(Vector2(0, sin(_anim * 2.0) * 12.0), 600.0 * delta)


# ---------------------------------------------------------------------------
# Visuals
# ---------------------------------------------------------------------------

func _draw() -> void:
	var pal := _palette()
	var white := _flash > 0.0 and not Settings.reduce_flashes
	var body: Color = Color.WHITE if white else pal.body
	var accent: Color = Color.WHITE if white else pal.accent
	var mask: Color = Color.WHITE if white else pal.mask
	var alpha := 1.0
	if ai == AI.DEAD:
		alpha = clampf(1.0 - _death_t / 0.6, 0.0, 1.0)
		body.a = alpha
		accent.a = alpha
		mask.a = alpha

	var f := facing
	var bob := sin(_anim * 10.0) * 2.0 if ai == AI.CHASE else 0.0
	var lean := 0.0
	if ai == AI.WINDUP:
		lean = -6.0 * f     # pull back
	elif ai == AI.ATTACK:
		lean = 10.0 * f     # lunge
	elif ai == AI.HURT:
		lean = -8.0 * f

	# Elites: golden aura and bigger body
	if elite and ai != AI.DEAD:
		for i in 3:
			Ink.disc(self, Vector2(0, -data.size.y * 0.5), data.size.y * (0.55 + i * 0.12) + sin(_anim * 6.0 + i) * 4.0, Color(1.0, 0.8, 0.2, 0.1 / (i + 1)))
	if slowed > 0.0 and ai != AI.DEAD:
		draw_arc(Vector2(0, -data.size.y * 0.5), data.size.y * 0.6, _anim * 3.0, _anim * 3.0 + 4.0, 16, Color(1.0, 0.55, 0.15, 0.6), 3.0)
	if rooted > 0.0 and ai != AI.DEAD:
		for i in 4:
			var x: float = (i - 1.5) * data.size.x * 0.32
			draw_polyline(PackedVector2Array([Vector2(x * 1.7, 2), Vector2(x * 1.3, -14), Vector2(x * 0.5, -26)]), Color(0.5, 0.8, 0.35, 0.9), 4.0)
	# Ground shadow (shrinks while airborne)
	if ai != AI.DEAD and not _is_flyer() and not is_buried():
		var sk := 1.0 if _floor() else 0.6
		draw_set_transform(Vector2(0, -2), 0.0, Vector2(1.0, 0.25))
		Ink.disc(self, Vector2.ZERO, data.size.x * 0.6 * sk, Color(0, 0, 0, 0.28 * alpha))
		draw_set_transform(Vector2.ZERO)
	# Just spawned: it steps out of a small rift of void.
	if _spawn_t < SPAWN_TIME and type_key != "boss":
		var k := _spawn_t / SPAWN_TIME
		var ra := sin(k * PI)
		draw_set_transform(Vector2(0, -data.size.y * 0.5), 0.0, Vector2(0.35 + 0.3 * ra, 1.0))
		Ink.disc(self, Vector2.ZERO, data.size.y * 0.7, Color(0.45, 0.2, 0.85, 0.35 * ra))
		Ink.disc(self, Vector2.ZERO, data.size.y * 0.45, Color(0.05, 0.0, 0.1, 0.6 * ra))
		draw_set_transform(Vector2.ZERO)
	if elite:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * 1.15)
	draw_set_transform(Vector2.ZERO)
	if not FotoLook.enemy(self):
		EnemyArt.draw(self, bob, lean, body, accent, mask, alpha)
	draw_set_transform(Vector2.ZERO)
	if ai != AI.DEAD:
		_draw_ward_flash()
		_draw_lunge()
	if elite and ai != AI.DEAD:
		var label := "%s · LV %d" % [Lang.t(EnemyData.ELITE_AFFIXES.get(affix, "Elite")), level()]
		var font := ThemeDB.fallback_font
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_upright(Vector2(-w * 0.5, -data.size.y - 30))
		draw_string_outline(font, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.85, 0.3))
		draw_set_transform(Vector2.ZERO)

	# Inside a Standartenträger's aura: small golden arrows rising.
	if _buffed > 0.0 and ai != AI.DEAD:
		for i in 3:
			var ph := fmod(_anim * 1.1 + i * 0.33, 1.0)
			var ap := Vector2((i - 1) * data.size.x * 0.45, -data.size.y * (0.1 + 0.9 * ph))
			draw_polyline(PackedVector2Array([ap + Vector2(-5, 5), ap, ap + Vector2(5, 5)]), Color(1.0, 0.8, 0.3, 0.9 * (1.0 - ph)), 2.5)
	# Stunned: little stars circling the head
	if stunned > 0.0 and ai != AI.DEAD:
		for i in 3:
			var ang := _anim * 6.0 + i * TAU / 3.0
			Ink.disc(self, Vector2(cos(ang) * 18.0, -data.size.y - 10 + sin(ang) * 5.0), 4.0, Color(1.0, 0.9, 0.3))

	# Attack telegraph: "!" and a glow while winding up.
	if ai == AI.WINDUP:
		var k := clampf(_t / maxf(data.windup, 0.01), 0.0, 1.0)
		var top := Vector2(0, -data.size.y - 26)
		Ink.disc(self, top, 10.0 + 4.0 * k, Color(1.0, 0.85, 0.2, 0.25 + 0.5 * k))
		draw_string(ThemeDB.fallback_font, top + Vector2(-4, 7), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.9))

	# Bleeding (cut wounds): drops falling off the body.
	if _bleed_t > 0.0 and ai != AI.DEAD:
		for i in 3:
			var ph := fmod(_anim * 1.6 + i * 0.33, 1.0)
			draw_rect(Rect2(Vector2((i - 1) * data.size.x * 0.25, -data.size.y * (0.6 - 0.5 * ph)), Vector2(3, 5)), Color(0.8, 0.05, 0.1, 0.9 * (1.0 - ph)))
	# Burning (Mahlstrom fire): small flames licking up.
	if _burn_t > 0.0 and ai != AI.DEAD:
		for i in 4:
			var ph := fmod(_anim * 2.2 + i * 0.27, 1.0)
			var x: float = (i - 1.5) * data.size.x * 0.22 + sin(_anim * 9.0 + i) * 3.0
			Ink.disc(self, Vector2(x, -data.size.y * (0.25 + 0.6 * ph)), 5.0 * (1.0 - ph) + 1.5, Color(1.0, 0.5 + 0.3 * ph, 0.1, 0.85 * (1.0 - ph)))
	# HP bar shortly after a hit
	if _hp_bar > 0.0 and ai != AI.DEAD:
		var a := clampf(_hp_bar, 0.0, 1.0)
		var w := maxf(50.0, data.size.x + 10.0)
		var y: float = -data.size.y - 16.0
		draw_rect(Rect2(-w / 2 - 2, y - 2, w + 4, 8), Color(0, 0, 0, 0.7 * a))
		draw_rect(Rect2(-w / 2, y, w * clampf(hp / max_hp, 0.0, 1.0), 4), Color(0.95, 0.3, 0.3, a))
		if not elite:   # elites carry it in their name tag
			var lv := Lang.t("LV %d") % level()
			var lw := ThemeDB.fallback_font.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			_upright(Vector2(-lw * 0.5, y - 5))
			draw_string_outline(ThemeDB.fallback_font, Vector2.ZERO, lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.7 * a))
			draw_string(ThemeDB.fallback_font, Vector2.ZERO, lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, a))
			draw_set_transform(Vector2.ZERO)


## Warning before the leap: "!" and the way it will take.
func _draw_lunge() -> void:
	if _lunge <= 0.0:
		return
	var k := clampf(1.0 - (_lunge - DefenseData.LUNGE_TIME) / DefenseData.LUNGE_WARN, 0.0, 1.0)
	var mid: float = -data.size.y * 0.5
	if k < 1.0:
		_upright(Vector2(0, -data.size.y - 26))
		Ink.disc(self, Vector2.ZERO, 10.0 + 4.0 * k, Color(1.0, 0.3, 0.2, 0.3 + 0.5 * k))
		draw_string(ThemeDB.fallback_font, Vector2(-4, 7), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
		draw_set_transform(Vector2.ZERO)
		draw_line(Vector2(0, mid), Vector2(facing * DefenseData.LUNGE_SPEED * DefenseData.LUNGE_TIME, mid), Color(1.0, 0.5, 0.4, 0.2 + 0.5 * k), 3.0)
	else:
		for i in 3:
			draw_line(Vector2(-facing * 14.0, mid + (i - 1) * 18.0), Vector2(-facing * (60.0 + 16.0 * i), mid + (i - 1) * 18.0), Color(1.0, 0.8, 0.7, 0.6), 3.0)


## Writing at a place over the head, readable in a world on its head too.
func _upright(at: Vector2) -> void:
	draw_set_transform(at, 0.0, Vector2(1.0, MapGen.text_y()))
