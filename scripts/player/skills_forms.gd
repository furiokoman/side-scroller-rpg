extends "res://scripts/player/skills_base.gd"
## What each evolution does beyond its plain stats (SkillData.MODES), and what
## its mastery adds stage by stage (MasteryData.PERKS):
##   bankai (Schwarzglut), sage (Wurzelwacht), gear (Flutform) and
##   dusk (Zwielicht: the clones are inside the player and repeat every hit).
## Sonnenform has its stages in skills_evolution.gd.

## Time between two of the big attacks of the last stages.
const ROOTS_EVERY := 4.0
const TIDE_EVERY := 5.0
## Zwielicht: hits are collected this long, then the shadows repeat them.
const ECHO_DELAY := 0.15
## Nachhall: how far it carries.
const ECHO_REACH := 240.0
## Seconds to change places with the shadow a dash left behind.
const SWAP_TIME := 1.5

var _last_spark := false       # Letzter Funke still there in this transformation
var _big_t := {}               # mode -> time until its next big attack
var _echo := {}                # enemy -> damage the shadows still owe it
var _echo_t := 0.0
var _merged := 0               # clones that went into the player
var _shadow_pos := Vector2.INF # Schattentausch: where the dash started
var _shadow_t := 0.0


func evo_level(m: String) -> int:
	return GameState.prof_level(m)


## Stage of an active evolution, 0 = not transformed into it.
func form_stage(m: String) -> int:
	return MasteryData.evo_stage(evo_level(m)) if has_mode(m) else 0


## Active evolution -> its stage, for the partner's screen.
func form_stages() -> Dictionary:
	var out := {}
	for m: String in modes:
		out[m] = form_stage(m)
	return out


## Is this evolution active and its mastery that far?
func form_perk(m: String, key: String) -> bool:
	return has_mode(m) and GameState.has_perk(m, key)


func _stage_bonus(key: String) -> float:
	if key != "reach_mult" or not has_mode("bankai"):
		return 0.0
	return 1.0 if form_stage("bankai") >= 4 else (0.4 if form_stage("bankai") >= 2 else 0.0)


## Damage the evolutions keep away (counts once, however many are fused).
func form_armor() -> float:
	return 0.85 if modes.any(func(m: String) -> bool: return GameState.has_perk(m, "armor")) else 1.0


## A form begins / ends.
func _start_form(m: String) -> void:
	_big_t[m] = 1.0
	match m:
		"bankai":
			_last_spark = true
		"gear":
			player.shield = 90.0 if form_perk("gear", "flow") else 60.0
			_shield_tick = _shield_every()
		"dusk":
			_merged = 0
			for c in squad():
				# They walk into the player.
				_merged += 1
				_shade(c.global_position, c.facing, 0.4)
				c.vanish()
			player.clones = []


func _end_form(m: String) -> void:
	if m != "dusk":
		return
	_flush_echo()
	_shadow_t = 0.0
	if not player.is_alive():
		return
	if GameState.has_perk("dusk", "farewell"):
		for i in shadow_count():
			var side := -1.0 if i % 2 == 0 else 1.0
			var p := _projectile("shadow", player.global_position + Vector2(side * (20.0 + i * 8.0), -50.0 - i * 6.0), Vector2(side * 700.0, -120.0), 45.0 * GameState.prof_mult("dusk"), false, 1.4)
			p.homing = true
			p.seeks_all_around = true
	_step_out(_merged)


func _tick_forms(delta: float) -> void:
	if has_mode("sage"):
		var heal := 4.0 * (2.0 if form_stage("sage") >= 2 else 1.0)
		if player.hp < player.stats.max_hp * 0.3 and form_perk("sage", "green"):
			heal *= 2.0
		player.heal(heal * delta)
		_sage_tick -= delta
		if _sage_tick <= 0.0:
			_sage_tick = 0.25
			var reach := 560.0 if form_stage("sage") >= 3 else 280.0
			for e in alive_enemies():
				if e.global_position.distance_to(player.global_position) < reach:
					e.slowed = maxf(e.slowed, 0.4)
		if form_stage("sage") >= 4 and _big_attack("sage", ROOTS_EVERY, delta):
			_world_roots()
	if has_mode("gear"):
		_shield_tick -= delta
		if _shield_tick <= 0.0:
			_shield_tick = _shield_every()
			player.shield = maxf(player.shield, 60.0 if form_perk("gear", "flow") else 40.0)
		if form_stage("gear") >= 4 and _big_attack("gear", TIDE_EVERY, delta):
			_ocean()
	if has_mode("dusk"):
		_shadow_t = maxf(0.0, _shadow_t - delta)
		_echo_t -= delta
		if _echo_t <= 0.0 and not _echo.is_empty():
			_flush_echo()


func _big_attack(m: String, every: float, delta: float) -> bool:
	_big_t[m] = float(_big_t.get(m, 1.0)) - delta
	if _big_t[m] > 0.0 or alive_enemies().is_empty():
		return false
	_big_t[m] = every
	return true


func _shield_every() -> float:
	return 1.5 if form_perk("gear", "deep") else 3.0


## Is this spot on the screen (roughly, seen from the player)?
func _on_screen(at: Vector2) -> bool:
	return absf(at.x - player.global_position.x) < 700.0 and absf(at.y - player.global_position.y) < 450.0


## Weltenbaum: roots break out under every enemy.
func _world_roots() -> void:
	for e in alive_enemies():
		if _on_screen(e.global_position):
			_patch("roots", e.global_position, 90.0, 0.9)
			root(e, 1.2)
			player.deal_damage(e, 25.0 * GameState.prof_mult("sage"), Vector2(0, -60), "skill")
	Sfx.play("explosion", 0.7)
	GameFeel.shake(5.0)


## Ozean: a big wave from behind the player over the whole screen.
func _ocean() -> void:
	var f: float = player.facing
	_projectile("tide_wave", Vector2(player.global_position.x - f * 560.0, player.global_position.y - 70.0), Vector2(f * 950.0, 0), 45.0 * GameState.prof_mult("gear"), true, 1.35)
	Sfx.play("wave", 0.6)
	GameFeel.shake(5.0)


## Flutform: shockwave of a hit. `strength` 1 = combo finisher.
func tide_blast(at: Vector2, strength: float) -> void:
	var radius := (195.0 if form_stage("gear") >= 2 else 130.0) * lerpf(0.6, 1.0, strength)
	var pull := GameState.has_perk("gear", "undertow")
	if GameState.has_perk("gear", "spray"):
		for e in alive_enemies():
			if e.hurtbox_rect().get_center().distance_to(at) < radius + 20.0:
				e.slowed = maxf(e.slowed, 2.0)
	explode(at, radius, 18.0 * strength * GameState.prof_mult(player.my_style()), Color(0.35, 0.7, 1.0), -350.0 if pull else 600.0, strength < 1.0)


## Schwarzglut: the wave(s) of one swing.
func ember_swing(index: int) -> void:
	var f: float = player.facing
	var dmg := (10.0 + index * 4.0) * GameState.prof_mult(player.my_style())
	for a: float in ([0.0, 0.22, -0.22] if form_stage("bankai") >= 3 else [0.0]):
		var p := _projectile("bankai_wave", player.global_position + Vector2(f * 40.0, -50.0), aim_dir(f, a) * 900.0, dmg * (1.0 if a == 0.0 else 0.6), true, 0.5)
		p.splits = GameState.has_perk("bankai", "split")


## Glutspur: the way of the dash burns.
func ember_trail(from: Vector2, to: Vector2) -> void:
	var g := _patch("ember", (from + to) * 0.5, maxf(absf(to.x - from.x), 40.0), 2.5)
	g.damage = 9.0 * GameState.prof_mult("bankai")


## Letzter Funke: survives one deadly hit per transformation.
func last_spark() -> bool:
	if not _last_spark or not form_perk("bankai", "last"):
		return false
	_last_spark = false
	GameFeel.text_popup(player.global_position + Vector2(0, -120), "Letzter Funke!", Color(1.0, 0.6, 0.2))
	explode(player.global_position + Vector2(0, -44), 170.0, 25.0 * GameState.prof_mult("bankai"), Color(1.0, 0.5, 0.15), 700.0)
	return true


## The player was hit. Dornen: whoever stands next to them pays for it.
func on_hurt(amount: int) -> void:
	if form_perk("sage", "thorns"):
		var e := nearest_enemy(player.global_position + Vector2(0, -44), 200.0)
		if e:
			e.take_hit(maxi(1, int(round((15.0 + amount) * GameState.prof_mult("sage") * player.stat("damage_mult")))), Vector2(signf(e.global_position.x - player.global_position.x) * 200.0, -120.0), false)
			GameFeel.hit_spark(e.global_position + Vector2(0, -45), 0.0, Color(0.6, 0.95, 0.4), 1.0)


# ---------------------------------------------------------------------------
# Zwielicht
# ---------------------------------------------------------------------------

func shadow_count() -> int:
	return 3 if VersusData.on() else MasteryData.clone_count(GameState.prof_level("clones"))


## Every hit of the player is written down for the shadows.
func on_damage(target: Node, amount: int) -> void:
	if not has_mode("dusk"):
		return
	if _echo.is_empty():
		_echo_t = ECHO_DELAY
	_echo[target] = float(_echo.get(target, 0.0)) + amount * MasteryData.dusk_echo(evo_level("dusk"), shadow_count())


func _flush_echo() -> void:
	var sum := 0.0
	for e in _echo:
		if is_instance_valid(e) and e.ai != e.AI.DEAD:
			if e.wards_off(["clones"]):
				e.ward_hit(["clones"])
				continue
			var n := maxi(1, int(round(_echo[e])))
			sum += n
			e.take_hit(n, Vector2.ZERO, false)
			GameFeel.hit_spark(e.global_position + Vector2(randf_range(-14, 14), -45), player.facing, Color(0.62, 0.6, 1.0), 0.9)
			if GameState.has_perk("dusk", "spread"):
				_echo_on(e, n)
	_echo.clear()
	if GameState.has_perk("dusk", "drain"):
		player.drain_life(sum * 0.02)


## Nachhall: half of what the shadows did also reaches the enemy next to it.
func _echo_on(from: Node, n: int) -> void:
	var best: Node = null
	var best_d := ECHO_REACH
	for e in alive_enemies():
		var d: float = e.global_position.distance_to(from.global_position)
		if e != from and d < best_d and not e.wards_off(["clones"]):
			best = e
			best_d = d
	if best:
		best.take_hit(maxi(1, n / 2), Vector2.ZERO, false)
		GameFeel.hit_spark(best.global_position + Vector2(0, -45), player.facing, Color(0.62, 0.6, 1.0), 1.1)


## Clones come out of the player again, rested.
func _step_out(n: int) -> void:
	for i in n:
		_spawn_clone()


## A dark figure that fades.
func _shade(pos: Vector2, f: float, seconds: float) -> void:
	if player.get("foto"):
		GameFeel.fx_root.add_child(player.foto.ghost(Color(0.35, 0.3, 0.75), seconds, pos, f < 0.0))
		return
	var a := Afterimage.new()
	a.facing = f
	a.position = pos
	a.color = Color(0.3, 0.25, 0.6)
	a.lifetime = seconds
	GameFeel.fx_root.add_child(a)


## Schattentausch: dash again and the player is back where the shadow stands.
func swap_with_shadow() -> bool:
	if _shadow_t <= 0.0 or not form_perk("dusk", "swap"):
		return false
	_shadow_t = 0.0
	_shade(player.global_position, player.facing, 0.5)
	player.global_position = _shadow_pos
	player._iframes = maxf(player._iframes, 0.3)
	_shade(_shadow_pos, player.facing, 0.3)
	Sfx.play("dash", 0.7)
	return true


func _leave_shadow(pos: Vector2) -> void:
	if form_perk("dusk", "swap"):
		_shadow_pos = pos
		_shadow_t = SWAP_TIME
		_shade(pos, player.facing, SWAP_TIME)


## Filled in by skills.gd: one more clone beside the player.
func _spawn_clone() -> void:
	pass
