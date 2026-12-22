extends Node
## SkillRunner: lives under the Player and handles the learned skills
## (one button each, see SkillData.SKILL_BUTTONS), free skill fusions
## (keys 7 / 8), U = ultimate (evolution mode(s) when the Overdrive bar is
## full, several at once if fused), plus passive effects that tick on their own
## (Reiatsu pressure, Super-Gear). Numbers: SkillData.SKILLS.
## Every skill use trains its proficiency, which raises its damage.

signal mode_started(mode_name: String)
signal mode_ended

const PlayerProjectile := preload("res://scripts/player/player_projectile.gd")
const CloneBrain := preload("res://scripts/player/clone_brain.gd")
## Loaded at runtime: player.tscn preloads this script (no cycle).
const PLAYER_SCENE := "res://scenes/player.tscn"
const RingFx := preload("res://scripts/fx/ring_fx.gd")
const BeamFx := preload("res://scripts/fx/beam_fx.gd")
const FusionOrb := preload("res://scripts/player/fusion_orb.gd")
const RasenganBall := preload("res://scripts/player/rasengan_ball.gd")

var player  # the Player (untyped: we use its script API)

## Active evolution mode ("" = none) and its remaining time. With a fused
## evolution `modes` holds both parts and `mode` is the first one.
var mode := ""
var modes: Array = []
var mode_time := 0.0
var mode_duration := 1.0

## skill id -> remaining cooldown / full cooldown
var cooldowns := {}
var cooldown_max := {}
var charge_t := -1.0          # >= 0 while charging a beam (real seconds)
var charge_skill := ""        # "kamehameha"
## Charge in "mastery seconds": real time x SkillData.kame_charge_rate.
var charge_amount := 0.0
## Kamehameha aim (elevation, radians): 0 = forward, PI/4 = diagonally up,
## PI/2 = straight up, negative = the same downwards. Up / down held =
## straight up / down, with left/right = diagonal.
var aim := 0.0
var _charge_action := ""
var _charge_sound := 0.0

## Kamehameha beam after release. Without a new press it lasts
## SKILLS.kamehameha.short_beam seconds; pressing the key again right away and
## holding it keeps it on until release or the energy runs out.
var beam_on := false
var _beam_held := false
var _beam_left := 0.0
var _beam_power := 0.0
var _beam_tier := 0
var _beam_mult := 1.0        # mastery x tier damage multiplier
var _beam_tick := 0.0
var _beam_net := 0.0
var _beam_hum := 0.0
var _beam_held_t := 0.0
var _beam_fx: Node2D
var _beam_fx_back: Node2D     # Doppelstrahl (mastery): second beam backwards
const BEAM_TICK := 0.1

var _aura_tick := 0.0
var _gear_tick := 0.0
var _next_clone_id := 0
var _sage_tick := 0.0
var _shield_tick := 0.0

## Super-Saiyajin: current stage (0 = not transformed, 1-4 = SSJ..SSJ Blue).
var ssj_stage := 0
## Transformation in progress (scream): >= 0 while powering up. While
## `powerup_charging` the player holds U from normal form and the target
## stage climbs; otherwise it runs out after `_powerup_len` and transforms.
var powerup_t := -1.0
var powerup_target := 0
var powerup_charging := false
var _powerup_len := 0.0
var _scream: AudioStreamPlayer   # running transformation scream
## U button: held since (s), and whether this press is still "open".
var _u_held := 0.0
var _u_open := false
var _ssj_xp := 0.0
var _ssj_aura_tick := 0.0


func _ready() -> void:
	player = get_parent()


## Extra stat value from the active evolution mode(s).
func mode_bonus(key: String) -> float:
	var v := 0.0
	for m: String in modes:
		v += float(SkillData.MODES[m].stats.get(key, 0.0))
	v += ssj_bonus(key)
	return v


## Stat bonus of the current Super-Saiyajin stage (0 when not transformed).
func ssj_bonus(key: String) -> float:
	if ssj_stage <= 0 or not has_mode("super_saiyan"):
		return 0.0
	return float(SkillData.SSJ_STAGES[ssj_stage - 1].stats.get(key, 0.0))


func powering_up() -> bool:
	return powerup_t >= 0.0


func has_mode(m: String) -> bool:
	return m in modes


## 0..1, 1 = ready (for HUD / touch buttons).
func ready_ratio(skill: String) -> float:
	var cd: float = cooldowns.get(skill, 0.0)
	if cd <= 0.0:
		return 1.0
	return 1.0 - clampf(cd / maxf(float(cooldown_max.get(skill, 1.0)), 0.01), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if player.is_clone:
		GameFeel.quiet += 1
		_tick(delta)
		GameFeel.quiet -= 1
	else:
		_tick(delta)


func _tick(delta: float) -> void:
	if not player.is_alive():
		if not player.clones.is_empty():
			dismiss_clones()   # the player fell: the clones go with them
		charge_t = -1.0
		if beam_on:
			_end_beam()
		return
	if delta <= 0.0:
		return   # hitstop: frozen, keep charge / beam
	for k in cooldowns:
		cooldowns[k] = float(cooldowns[k]) - delta
	if not player.is_clone and player.inp.is_action_just_pressed("clones_dismiss") and not player.clones.is_empty():
		dismiss_clones()
	_tick_mode(delta)
	_tick_passives(delta)

	var can_act: bool = (player.state == player.State.NORMAL or player.state == player.State.ATTACK) \
		and not powering_up()
	# Beam charging (Kamehameha): no time limit,
	# release the button to fire. Getting hit (player.charging cleared,
	# HURT state) breaks the charge without firing.
	if beam_on:
		_tick_beam(delta, can_act)
	elif charge_t >= 0.0:
		if not player.charging or player.state == player.State.HURT or player.state == player.State.DEAD:
			_cancel_charge()
		elif not player.inp.is_action_pressed(_charge_action) or not can_act:
			_release_charge()
		else:
			aim = read_aim()
			charge_t += delta
			charge_amount += delta * SkillData.kame_charge_rate(GameState.prof_level(charge_skill))
			_charge_sound -= delta
			if _charge_sound <= 0.0 and charge_t >= 0.25:
				# Rising hum: faster and higher the longer you charge.
				var pw := charge_power()
				_charge_sound = maxf(0.12, 0.3 - 0.02 * pw)
				Sfx.play("charge", minf(0.7 + 0.18 * pw, 3.0))
	elif can_act:
		for b: Array in SkillData.SKILL_BUTTONS:
			var action: String = b[0]
			var skill: String = b[1]
			if not player.inp.is_action_just_pressed(action):
				continue
			if not GameState.has_skill(skill):
				GameFeel.text_popup(player.global_position + Vector2(0, -110), _locked_text(skill), Color(0.8, 0.8, 0.9))
				Sfx.play("no", 1.0)
				break
			if float(cooldowns.get(skill, 0.0)) > 0.0:
				break
			if skill == "clones":
				if player.is_clone:
					break   # clones don't summon clones
				if _live_clones() >= SkillData.clone_count(GameState.prof_level("clones")):
					GameFeel.text_popup(player.global_position + Vector2(0, -110), "Alle Klone sind da", Color(0.9, 0.9, 1.0))
					Sfx.play("no", 1.0)
					break
			if skill == "kamehameha":
				if not _can_afford_beam():
					# Not enough energy for a beam: tap fires a ki blast right away.
					_ki_blast()
					break
				charge_t = 0.0
				charge_amount = 0.0
				charge_skill = skill
				_charge_action = action
				_charge_sound = 0.0
				player.charging = true
				player.state = player.State.NORMAL
			else:
				_use(GameState.effective_skill(skill), skill)
			break
		for i in SkillData.FUSION_BUTTONS.size():
			if player.inp.is_action_just_pressed(SkillData.FUSION_BUTTONS[i]):
				_use_fusion(i)
	_tick_ultimate(delta, can_act)


# ---------------------------------------------------------------------------
# Skills
# ---------------------------------------------------------------------------

func _pay(skill: Dictionary, cost_key := "cost") -> bool:
	return _pay_amount(float(skill[cost_key]))


## Energieniveau makes every cost smaller; spending trains it.
## reduced = the cost already includes the Energieniveau discount.
func _pay_amount(cost: float, reduced := false) -> bool:
	if has_mode("super_saiyan"):
		return true   # infinite ki
	if not reduced:
		cost *= GameState.energy_cost_mult()
	if GameState.has_perk("energy_mastery", "free_cast") and randf() < 0.2:
		GameFeel.text_popup(player.global_position + Vector2(0, -110), "Reine Energie!", Color(0.6, 1.0, 0.9))
		return true
	if player.energy < cost:
		GameFeel.text_popup(player.global_position + Vector2(0, -110), "Keine Energie!", Color(0.5, 0.7, 1.0))
		Sfx.play("no", 1.0)
		return false
	player.energy -= cost
	if not player.is_clone:
		GameState.spend_energy(cost)
	return true


func _set_cooldown(skill: String, base: float) -> void:
	var cd := base * (1.0 - clampf(player.stat("cooldown_reduction"), 0.0, 0.6))
	cooldowns[skill] = cd
	cooldown_max[skill] = cd


## `id` = what fires (fusions may upgrade it), `button_skill` = whose
## cooldown it uses (and whose proficiency it trains).
func _use(id: String, button_skill: String) -> void:
	var s: Dictionary = SkillData.SKILLS[id]
	if not _pay(s):
		return
	_set_cooldown(button_skill, s.cd * (0.7 if id == "getsuga" and GameState.has_perk("getsuga", "quick") else 1.0))
	player.state = player.State.NORMAL
	_fire(id, GameState.prof_mult(button_skill))
	player.train(button_skill, SkillData.PROF_XP_SKILL)


## Fusion slot i (keys 7 / 8): launches the fusion core (fusion_orb.gd).
func _use_fusion(i: int) -> void:
	if i >= GameState.skill_fusions.size():
		GameFeel.text_popup(player.global_position + Vector2(0, -110), "Keine Fusion auf %s" % SkillData.key_label(SkillData.FUSION_BUTTONS[i]), Color(0.8, 0.8, 0.9))
		Sfx.play("no", 1.0)
		return
	var key := "fusion_%d" % i
	if float(cooldowns.get(key, 0.0)) > 0.0:
		return
	var parts: Array = GameState.skill_fusions[i]
	if not _pay_amount(SkillData.fusion_energy(parts)):
		return
	_set_cooldown(key, SkillData.fusion_cooldown(parts))
	player.state = player.State.NORMAL
	# Proficiency: the average of the parts, and every part trains.
	var pm := 0.0
	for part: String in parts:
		pm += GameState.prof_mult(part)
		player.train(part, SkillData.PROF_XP_SKILL)
	pm /= parts.size()
	var dmg := SkillData.fusion_damage(parts) * pm
	var f: float = player.facing
	var origin: Vector2 = player.global_position + Vector2(f * 40.0, -50.0)
	var speed := 760.0 if parts.has("getsuga") else 480.0
	_fusion_orb(parts, origin, Vector2(f * speed, 0), dmg, false)
	if parts.has("clones"):
		for dy in [-70.0, 34.0]:
			_fusion_orb(parts, origin + Vector2(-f * 20.0, dy), Vector2(f * speed * 0.9, 0), dmg * 0.45, true)
	if parts.has("haoshoku"):
		var center: Vector2 = player.global_position + Vector2(0, -44)
		explode(center, 140.0, dmg * 0.3, SkillData.FUSION_TRAITS.haoshoku.color, 600.0)
		for p in get_tree().get_nodes_in_group("enemy_projectiles"):
			if p.global_position.distance_to(center) < 220.0:
				p.reflect()
	player.velocity.x -= f * 120.0
	Sfx.play("aura", 1.0 + 0.1 * parts.size())
	GameFeel.text_popup(player.global_position + Vector2(0, -120), SkillData.FUSION_TITLES.get(parts.size(), "Kern"), SkillData.fusion_color(parts).lightened(0.4))
	GameFeel.shake(4.0 + parts.size())


func _fusion_orb(parts: Array, pos: Vector2, vel: Vector2, dmg: float, split: bool) -> void:
	var o := FusionOrb.new()
	o.player = player
	o.set_meta("shooter", player.get_instance_id())
	o.parts = parts
	o.position = pos
	o.velocity = vel
	o.damage = dmg
	o.split = split
	o.lifetime = 1.2 if parts.has("getsuga") else 1.5
	GameFeel.fx_root.add_child(o)
	_send_fx({"k": "orb", "parts": parts, "x": roundf(pos.x), "y": roundf(pos.y), "vx": roundf(vel.x), "sp": split, "l": o.lifetime})


## Beam from any point (used by fusion cores).
func beam_at(origin: Vector2, f: float, length: float, height: float, dmg: float, color: Color, core: Color) -> void:
	_beam(origin, f, length, height, dmg, color, core)


## Aim from the current input (see `aim`).
func read_aim() -> float:
	var v := signf(player.inp.get_axis("fly_down", "fly_up"))
	if v == 0.0:
		return 0.0
	if player.inp.is_action_pressed("move_left") or player.inp.is_action_pressed("move_right"):
		return v * PI * 0.25
	return v * PI * 0.5


## Unit direction of an aimed shot for facing `f` and elevation `a`.
static func aim_dir(f: float, a: float) -> Vector2:
	return Vector2(f * cos(a), -sin(a))


## The effect of a skill, without paying for it. `mult` scales damage.
func _fire(id: String, mult: float) -> void:
	var s: Dictionary = SkillData.SKILLS[id]
	var f: float = player.facing
	var origin: Vector2 = player.global_position + Vector2(f * 30.0, -48.0)
	var center: Vector2 = player.global_position + Vector2(0, -44)
	match id:
		"getsuga":
			_fire_getsuga(s, mult)
		"rasengan":
			_fire_rasengan(s, mult)
		"kamehameha":
			Sfx.play("shot", 1.3)
			var a := read_aim()
			var o: Vector2 = player.global_position + Vector2(0, -48.0) + aim_dir(f, a) * 30.0
			var homing := GameState.has_perk("kamehameha", "homing")
			# Ki-Salve: two weaker blasts fan out beside the main one.
			for spread: float in ([0.0, 0.14, -0.14] if GameState.has_perk("kamehameha", "salvo") else [0.0]):
				var p := _projectile("ki", o, aim_dir(f, a + spread) * 1000.0, s.damage * mult * (1.0 if spread == 0.0 else 0.5), false, 0.9)
				p.homing = homing
		"clones":
			_summon_clones()
		"haoshoku":
			_haoshoku()


## Getsuga Tenshō: aimable like the Kamehameha (up / down, with a
## direction = diagonal). Mastery makes the crescent bigger and fly further and unlocks
## stronger forms (SkillData.getsuga_*); Bankai turns it black-red.
func _fire_getsuga(s: Dictionary, mult: float) -> void:
	var f: float = player.facing
	var a := read_aim()
	var dir := aim_dir(f, a)
	var lvl := GameState.prof_level("getsuga")
	var tier := SkillData.getsuga_tier(lvl)
	var bankai := has_mode("bankai")
	var size := SkillData.getsuga_size(lvl) * float(SkillData.GETSUGA_TIER_SIZE[tier])
	var reach := SkillData.getsuga_range(lvl)
	var dmg := float(s.damage) * mult * float(SkillData.GETSUGA_TIER_DAMAGE[tier])
	if bankai:
		size *= float(SkillData.GETSUGA_BANKAI.size)
		reach *= float(SkillData.GETSUGA_BANKAI.range)
		dmg *= float(SkillData.GETSUGA_BANKAI.damage)
	var origin: Vector2 = player.global_position + Vector2(0, -48.0) + dir * 30.0
	_getsuga_wave(origin, dir, dmg, reach, size, tier, bankai)
	if GameState.has_perk("getsuga", "twin"):
		_second_getsuga(dir, dmg * 0.4, reach, size, tier, bankai)
	Sfx.play("wave", 1.0 - 0.08 * tier - (0.12 if bankai else 0.0))
	GameFeel.shake(4.0 + 2.0 * tier + (2.0 if bankai else 0.0))
	player.velocity -= dir * 80.0 * Vector2(1.0, 0.5)  # small recoil, away from the shot


func _getsuga_wave(origin: Vector2, dir: Vector2, dmg: float, reach: float, size: float, tier: int, bankai: bool) -> void:
	var returns := GameState.has_perk("getsuga", "return")
	var p := _projectile("getsuga", origin, dir * SkillData.GETSUGA_SPEED, dmg, true,
			SkillData.GETSUGA_BASE_LIFE * reach, {"sc": snappedf(size, 0.01), "gt": tier, "bk": bankai, "rt": returns})
	p.size_scale = size
	p.tier = tier
	p.bankai = bankai
	p.returns = returns
	p.deflects = GameState.has_perk("getsuga", "deflect")
	p.breaks_guard = GameState.has_perk("getsuga", "breaker")


## Doppelsichel (mastery): a weaker crescent follows the first one.
func _second_getsuga(dir: Vector2, dmg: float, reach: float, size: float, tier: int, bankai: bool) -> void:
	await get_tree().create_timer(0.16, false).timeout
	if player.is_alive():
		_getsuga_wave(player.global_position + Vector2(0, -48.0) + dir * 30.0, dir, dmg, reach, size, tier, bankai)


## Rasengan (rasengan_ball.gd): aimed like Getsuga (up / down, with a
## direction = diagonal). Mastery: faster, further, bigger, end explosion, Ōdama.
## The Rasengan tree adds damage, faster grinding and the elements.
func _fire_rasengan(s: Dictionary, mult: float) -> void:
	var f: float = player.facing
	var dir := aim_dir(f, read_aim())
	var lvl := GameState.prof_level("rasengan")
	var tier := SkillData.ras_tier(lvl)
	var elements: Array = GameState.ras_elements.duplicate()
	var size := SkillData.ras_size(lvl) * float(SkillData.RAS_TIER_SIZE[tier])
	var reach := SkillData.ras_range(lvl)
	var dmg: float = float(s.damage) * mult * float(SkillData.RAS_TIER_DAMAGE[tier]) * player.stat("rasengan_damage")
	var tick: float = SkillData.RAS_TICK / (1.0 + player.stat("rasengan_tick"))
	for e: String in elements:
		var r := GameState.ras_element_rank(e)
		var el: Dictionary = SkillData.RAS_ELEMENTS[e]
		dmg *= 1.0 + SkillData.RAS_ELEMENT_DAMAGE * r + float(el.get("damage", 0.0)) * r
		size *= 1.0 + float(el.get("size", 0.0)) * r
		tick /= 1.0 + float(el.get("tick", 0.0)) * r
		reach *= 1.0 + float(el.get("range", 0.0)) * r
	if elements.size() >= 2 and GameState.has_flag("ras_dual"):
		dmg *= 1.0 + SkillData.RAS_FUSION_BONUS   # Elementfusion
	var start: Vector2 = player.global_position + Vector2(0, -48.0) + dir * (30.0 + SkillData.RAS_RADIUS * (size - 1.0) * 0.6)
	_rasengan_ball(s, start, dir, mult, 1.0, dmg, tick, size, reach, lvl, elements)
	if GameState.has_perk("rasengan", "twin"):
		# Rasenrengan: the second ball flies beside the first (above it when
		# thrown level).
		var side := dir.orthogonal()
		if side.y > 0.0:
			side = -side
		_rasengan_ball(s, start + side * SkillData.RAS_RADIUS * size * 1.3, dir, mult, 0.6, dmg, tick, size, reach, lvl, elements)
	Sfx.play("aura", 1.6 - 0.2 * tier)
	GameFeel.shake(2.0 + 2.0 * tier)
	player.velocity -= dir * 80.0 * Vector2(1.0, 0.5)  # small recoil


## One ball. `share` scales all its damage (second ball of Rasenrengan).
func _rasengan_ball(s: Dictionary, pos: Vector2, dir: Vector2, mult: float, share: float, dmg: float, tick: float,
		size: float, reach: float, lvl: int, elements: Array) -> void:
	var tier := SkillData.ras_tier(lvl)
	var b := RasenganBall.new()
	b.player = player
	b.set_meta("shooter", player.get_instance_id())
	b.dir = dir
	b.position = pos
	b.speed = SkillData.RAS_SPEED * SkillData.ras_speed(lvl)
	b.range_px = SkillData.RAS_RANGE * reach
	b.radius = SkillData.RAS_RADIUS * size
	b.damage = dmg * share
	b.tick = tick
	b.tier = tier
	b.elements = elements
	b.pull = GameState.has_perk("rasengan", "pull")
	b.explode_twice = GameState.has_perk("rasengan", "chain")
	if lvl >= SkillData.RAS_EXPLODE_LEVEL:
		var fin: float = 1.0 + player.stat("rasengan_finale")
		b.explode_damage = float(s.explode_damage) * mult * share * float(SkillData.RAS_TIER_DAMAGE[tier]) * player.stat("rasengan_damage") * fin
		b.explode_radius = (70.0 + b.radius) * fin
	GameFeel.fx_root.add_child(b)
	_send_fx({"k": "ras", "x": roundf(b.position.x), "y": roundf(b.position.y), "dx": snappedf(dir.x, 0.01), "dy": snappedf(dir.y, 0.01),
		"sp": roundf(b.speed), "rg": roundf(b.range_px), "r": roundf(b.radius), "el": elements, "tr": tier})


## Strength of the current charge: 0.35 at the start, 1.0 after one
## second, then keeps growing (+0.65 per second, no limit). Mastery makes
## the seconds count faster (SkillData.kame_charge_rate).
func charge_power() -> float:
	if charge_t < 0.0:
		return 0.0
	return 0.35 + 0.65 * charge_amount


## Kamehameha stage from mastery: 0 normal, 1 Super, 2 10×, 3 divine.
func kame_tier() -> int:
	return SkillData.kame_tier(GameState.prof_level("kamehameha"))


## Kamehameha costs, already reduced by its mastery and by Energieniveau
## (so they go to _pay_amount with reduced = true).
func _kame_cost(key: String) -> float:
	return float(SkillData.SKILLS["kamehameha"][key]) * SkillData.kame_cost_mult(GameState.prof_level("kamehameha")) * GameState.energy_cost_mult()


func _can_afford_beam() -> bool:
	return has_mode("super_saiyan") or player.energy >= _kame_cost("charge_cost")


func _ki_blast() -> void:
	if _pay_amount(_kame_cost("cost"), true):
		_fire("kamehameha", GameState.prof_mult("kamehameha"))
		_set_cooldown("kamehameha", SkillData.SKILLS["kamehameha"].cd)
		player.train("kamehameha", 1)


func _cancel_charge() -> void:
	charge_t = -1.0
	player.charging = false
	GameFeel.text_popup(player.global_position + Vector2(0, -120), "Aufladen unterbrochen!", Color(1.0, 0.5, 0.4))
	Sfx.play("no", 0.8)


func _release_charge() -> void:
	var t := charge_t
	var power := charge_power()
	charge_t = -1.0
	player.charging = false
	if t < 0.25 or not _can_afford_beam():
		# Tap: quick ki blast (also when there's no energy for the beam).
		_ki_blast()
		return
	if not _pay_amount(_kame_cost("charge_cost"), true):
		return
	_start_beam(power)


# ---------------------------------------------------------------------------
# Kamehameha beam (sustained)
# ---------------------------------------------------------------------------

func _beam_origin(f: float, a: float) -> Vector2:
	return player.global_position + Vector2(0, -48.0) + aim_dir(f, a) * 30.0


func _start_beam(power: float) -> void:
	var s: Dictionary = SkillData.SKILLS["kamehameha"]
	beam_on = true
	_beam_held = false
	_beam_left = float(s.short_beam)
	_beam_power = power
	_beam_tier = kame_tier()
	_beam_mult = GameState.prof_mult("kamehameha") * float(SkillData.KAME_TIER_DAMAGE[_beam_tier])
	_beam_tick = BEAM_TICK
	_beam_net = 0.0
	_beam_hum = 0.3
	_beam_held_t = 0.0
	player.charging = true   # stand still while the beam runs
	player.state = player.State.NORMAL
	var f: float = player.facing
	aim = read_aim()
	var length := SkillData.kame_length(_beam_tier, power)
	var height := SkillData.kame_thickness(power)
	var origin := _beam_origin(f, aim)
	player.train("kamehameha", SkillData.PROF_XP_SKILL + int(power))
	# Ignition: one heavy hit, then damage over time while it lasts.
	var burst := float(s.beam_burst) * power * _beam_mult
	_beam_hits(origin, f, aim, length, height, burst, 400.0)
	_beam_fx = _new_beam_fx()
	_update_beam_fx(_beam_fx, origin, f, aim, length, height)
	_send_beam(origin, f, aim, length, height, false)
	if GameState.has_perk("kamehameha", "twin"):
		# Opposite direction = other facing, mirrored elevation.
		var back := _beam_origin(-f, -aim)
		_beam_hits(back, -f, -aim, length, height, burst * 0.5, 400.0)
		_beam_fx_back = _new_beam_fx()
		_update_beam_fx(_beam_fx_back, back, -f, -aim, length, height)
		_send_beam(back, -f, -aim, length, height, true)
	if GameState.has_perk("kamehameha", "blast"):
		explode(player.global_position + Vector2(0, -44), 170.0, 15.0 * GameState.prof_mult("kamehameha"), SkillData.kame_colors(_beam_tier)[0], 800.0, true)
	# Bigger charge = deeper, heavier sound and more shake.
	Sfx.play("beam", clampf(1.25 - 0.12 * power, 0.45, 1.25))
	if power >= 2.0 or _beam_tier >= 2:
		Sfx.play("explosion", clampf(1.0 - 0.08 * power, 0.5, 1.0))
	GameFeel.shake(minf(4.0 + 5.0 * power + 4.0 * _beam_tier, 22.0))
	if power >= 1.5:
		GameFeel.hitstop(minf(0.05 + 0.02 * power, 0.14))
	player.velocity -= aim_dir(f, aim) * minf(60.0 * power, 400.0) * Vector2(1.0, 0.5)


func _tick_beam(delta: float, can_act: bool) -> void:
	if not player.charging or not can_act:
		_end_beam()   # hit, dash, death, ...
		return
	var s: Dictionary = SkillData.SKILLS["kamehameha"]
	var pressed: bool = player.inp.is_action_pressed(_charge_action)
	if not _beam_held and pressed:
		# Second press (the key was up when the beam fired): keep it on.
		# Not just_pressed: a press during hitstop would be missed.
		_beam_held = true
	if _beam_held:
		if not pressed:
			_end_beam()
			return
		if not has_mode("super_saiyan"):
			if player.energy <= 0.0:
				GameFeel.text_popup(player.global_position + Vector2(0, -110), "Keine Energie!", Color(0.5, 0.7, 1.0))
				_end_beam()
				return
			# Longer charged beams burn energy faster.
			var drain := (float(s.drain_base) + float(s.drain_per_power) * _beam_power) * SkillData.kame_cost_mult(GameState.prof_level("kamehameha")) * GameState.energy_cost_mult()
			var used := minf(drain * delta, player.energy)
			player.energy -= used
			if not player.is_clone:
				GameState.spend_energy(used)
		_beam_held_t += delta
		if _beam_held_t >= 1.0:
			_beam_held_t -= 1.0
			player.train("kamehameha", 1)
	else:
		_beam_left -= delta
		if _beam_left <= 0.0:
			_end_beam()
			return
	var f: float = player.facing
	aim = read_aim()
	var length := SkillData.kame_length(_beam_tier, _beam_power)
	var height := SkillData.kame_thickness(_beam_power)
	var origin := _beam_origin(f, aim)
	_update_beam_fx(_beam_fx, origin, f, aim, length, height)
	var twin := is_instance_valid(_beam_fx_back)
	var back := _beam_origin(-f, -aim)
	if twin:
		_update_beam_fx(_beam_fx_back, back, -f, -aim, length, height)
	_beam_tick -= delta
	if _beam_tick <= 0.0:
		_beam_tick += BEAM_TICK
		var dps := float(s.beam_dps) * _beam_power * _beam_mult
		# Nachglühen (mastery): enemies keep burning after the beam.
		var burn: float = dps * 0.2 * player.stat("damage_mult") if GameState.has_perk("kamehameha", "burn") else 0.0
		_beam_hits(origin, f, aim, length, height, dps * BEAM_TICK, 120.0, burn)
		if twin:
			_beam_hits(back, -f, -aim, length, height, dps * BEAM_TICK * 0.5, 120.0, burn * 0.5)
	_beam_net -= delta
	if _beam_net <= 0.0:
		_beam_net = 0.12
		_send_beam(origin, f, aim, length, height, true)
		if twin:
			_send_beam(back, -f, -aim, length, height, true)
	_beam_hum -= delta
	if _beam_hum <= 0.0:
		_beam_hum = 0.3
		Sfx.play("charge", clampf(0.9 - 0.06 * _beam_power, 0.4, 0.9))
	if _beam_held and Engine.get_physics_frames() % 4 == 0:
		GameFeel.shake(minf(1.5 + _beam_power * 0.5, 6.0))


## Skill visual for the partners. A clone's carry its id, so they go away
## with the clone there too.
func _send_fx(d: Dictionary) -> void:
	if player.is_clone:
		d["cl"] = player.clone_id
	Net.fx(d)


## A held beam lives in fx_root and only ends when told to. Whoever holds it
## leaves (a clone dies or is dismissed): let it go, or it stays forever.
func _exit_tree() -> void:
	for fx in [_beam_fx, _beam_fx_back]:
		if is_instance_valid(fx):
			fx.release()


func _end_beam() -> void:
	if not beam_on:
		return
	beam_on = false
	_beam_held = false
	player.charging = false
	for fx in [_beam_fx, _beam_fx_back]:
		if is_instance_valid(fx):
			fx.release()
	_beam_fx = null
	_beam_fx_back = null
	_set_cooldown("kamehameha", 1.0)


func _new_beam_fx() -> Node2D:
	var cols: Array = SkillData.kame_colors(_beam_tier)
	var fx := BeamFx.new()
	fx.hold = true
	fx.set_meta("shooter", player.get_instance_id())
	fx.tier = _beam_tier
	fx.color = cols[0]
	fx.core = cols[1]
	GameFeel.fx_root.add_child(fx)
	return fx


func _update_beam_fx(fx: Node2D, origin: Vector2, f: float, a: float, length: float, height: float) -> void:
	if not is_instance_valid(fx):
		return
	fx.position = origin
	fx.facing = f
	fx.rotation = -a * f
	fx.length = length
	fx.height = height


## Partner sees the beam: a short-lived copy, refreshed while it lasts.
func _send_beam(origin: Vector2, f: float, a: float, length: float, height: float, quiet: bool) -> void:
	var cols: Array = SkillData.kame_colors(_beam_tier)
	_send_fx({"k": "beam", "x": roundf(origin.x), "y": roundf(origin.y), "f": f, "len": roundf(length), "h": roundf(height),
		"c": (cols[0] as Color).to_html(false), "cc": (cols[1] as Color).to_html(false), "a": snappedf(a, 0.01),
		"t": _beam_tier, "l": 0.2 if quiet else BeamFx.LIFE, "q": quiet})


## Damage every enemy inside a beam (energy damage). burn = damage per second
## of the fire it leaves on them.
func _beam_hits(origin: Vector2, f: float, angle: float, length: float, height: float, dmg: float, push: float, burn := 0.0) -> void:
	var d := aim_dir(f, angle)
	for e in alive_enemies():
		# Distance of the enemy's hurtbox from the beam's center line.
		var hb: Rect2 = e.hurtbox_rect()
		var rel: Vector2 = hb.get_center() - origin
		var along := rel.dot(d)
		var reach := (absf(d.x) * hb.size.x + absf(d.y) * hb.size.y) * 0.5
		var side := absf(rel.cross(d))
		var across := (absf(d.y) * hb.size.x + absf(d.x) * hb.size.y) * 0.5
		if along >= -reach and along <= length + reach and side <= height * 0.5 + across:
			var kb := d * push + Vector2(0, -push * 0.375 * cos(angle))
			player.deal_damage(e, dmg, kb, "skill", false, "energy")
			if burn > 0.0 and e.has_method("apply_burn"):
				e.apply_burn(burn, 2.5)


## Instant beam (fusion cores): one hit, then fades.
## angle: elevation (0 = straight ahead, PI/2 = straight up).
func _beam(origin: Vector2, f: float, length: float, height: float, dmg: float, color: Color, core: Color, sound := true, angle := 0.0) -> void:
	_beam_hits(origin, f, angle, length, height, dmg, 400.0)
	if sound:
		Sfx.play("beam")
	_send_fx({"k": "beam", "x": roundf(origin.x), "y": roundf(origin.y), "f": f, "len": roundf(length), "h": roundf(height),
		"c": color.to_html(false), "cc": core.to_html(false), "a": snappedf(angle, 0.01)})
	var fx := BeamFx.new()
	fx.set_meta("shooter", player.get_instance_id())
	fx.position = origin
	fx.rotation = -angle * f
	fx.facing = f
	fx.length = length
	fx.height = height
	fx.color = color
	fx.core = core
	GameFeel.fx_root.add_child(fx)


func _projectile(style: String, pos: Vector2, vel: Vector2, dmg: float, pierce: bool, life: float, net_extra := {}) -> Node2D:
	var p := PlayerProjectile.new()
	p.style = style
	p.position = pos
	p.velocity = vel
	p.damage = dmg
	p.pierce = pierce
	p.lifetime = life
	p.player = player
	p.set_meta("shooter", player.get_instance_id())
	GameFeel.fx_root.add_child(p)
	var m := {"k": "proj", "s": style, "x": roundf(pos.x), "y": roundf(pos.y), "vx": roundf(vel.x), "vy": roundf(vel.y), "l": life}
	m.merge(net_extra)
	_send_fx(m)
	return p


## Area damage around `center`, pushing enemies outward. soft = frequent small
## waves: no explosion sound, hardly any shake.
func explode(center: Vector2, radius: float, dmg: float, color: Color, push := 450.0, soft := false) -> void:
	if player.is_clone:
		GameFeel.quiet += 1
	var r := radius
	for e in alive_enemies():
		var c: Vector2 = e.hurtbox_rect().get_center()
		if c.distance_to(center) <= r + 20.0:
			var dir: float = signf(c.x - center.x) if c.x != center.x else player.facing
			player.deal_damage(e, dmg, Vector2(dir * push, -220.0), "skill")
	if not soft:
		Sfx.play("explosion")
	var ring := RingFx.new()
	ring.position = center
	ring.radius = r
	ring.color = color
	GameFeel.fx_root.add_child(ring)
	GameFeel.shake(1.5 if soft else 5.0)
	_send_fx({"k": "ring", "x": roundf(center.x), "y": roundf(center.y), "r": roundf(r), "c": color.to_html(false)})
	if player.is_clone:
		GameFeel.quiet -= 1


func explode_later(delay: float, center: Vector2, radius: float, dmg: float, color: Color) -> void:
	await get_tree().create_timer(delay, false).timeout
	explode(center, radius, dmg, color)


## Haki-Aura (Aura-Schub + Königshaki): pressure wave around the player.
## No damage. What it does depends on the enemy's level against the player's
## level plus the Haki mastery (SkillData.haki_edge): far weaker enemies are
## knocked out at once, equal ones stunned, far stronger ones don't care,
## with a linear transition in between. Bosses are never knocked out.
## echo = the weaker second wave (Nachbeben): trains nothing, no third wave.
func _haoshoku(echo := false) -> void:
	var center: Vector2 = player.global_position + Vector2(0, -44)
	var lvl := GameState.prof_level("haoshoku")
	var radius := SkillData.haki_radius(lvl)
	var strength := 0.5 if echo else 1.0
	var hits := 0       # enemies in range
	var gripped := 0    # enemies that felt it
	var knocked := 0
	for e in alive_enemies():
		var c: Vector2 = e.hurtbox_rect().get_center()
		if c.distance_to(center) > radius:
			continue
		hits += 1
		e._hp_bar = 2.5   # shows its level
		var popup_at: Vector2 = e.global_position + Vector2(0, -e.data.size.y - 46)
		var edge := SkillData.haki_edge(GameState.level, lvl, e.level())
		var grip := SkillData.haki_grip(edge) * strength
		if grip <= 0.0:
			if hits <= 4:
				GameFeel.text_popup(popup_at, "ZU STARK", Color(0.65, 0.68, 0.75))
			continue
		gripped += 1
		var boss: bool = e.type_key == "boss"
		var dir: float = signf(c.x - center.x) if c.x != center.x else player.facing
		var kb := Vector2(dir * (120.0 if boss else 520.0), -200.0)
		e.stunned = maxf(e.stunned, SkillData.haki_stun(lvl, boss) * grip)
		if GameState.has_perk("haoshoku", "fear"):
			e.slowed = maxf(e.slowed, 3.0 * grip)
		if GameState.has_perk("haoshoku", "breaker"):
			e.guard_broken = maxf(e.guard_broken, 3.0 * grip)
		if not boss and randf() < SkillData.haki_ko_chance(edge) * strength:
			# Knocked out: enough to get through every damage reduction.
			knocked += 1
			e.take_hit(int(ceil(e.hp / 0.4)) + 1, kb, true)
			GameFeel.text_popup(popup_at, "AUSGESCHALTET", Color(0.85, 0.5, 1.0))
			continue
		e.shove(kb * grip)
		if hits <= 4:
			GameFeel.text_popup(popup_at, "BETÄUBT", Color(0.8, 0.5, 1.0))
	# Aura part: reflect enemy projectiles, short invulnerability.
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		if p.global_position.distance_to(center) < radius + 40.0:
			p.reflect()
	player._iframes = maxf(player._iframes, 1.0 if GameState.has_perk("haoshoku", "ward") else 0.3)
	if GameState.has_perk("haoshoku", "drain"):
		player.add_energy(3.0 * gripped)
		player.add_overdrive(2.0 * gripped)
	if GameState.has_perk("haoshoku", "heal"):
		player.heal(player.stats.max_hp * 0.01 * mini(gripped, 10))
	if not echo:
		# Mastery grows faster the more enemies the wave catches.
		player.train("haoshoku", mini(hits, 6))
		if GameState.has_perk("haoshoku", "echo"):
			get_tree().create_timer(0.5, false).timeout.connect(_haki_echo)
	var ring := RingFx.new()
	ring.position = center
	ring.radius = radius
	ring.color = Color(0.5, 0.1, 0.7)
	ring.thick = true
	GameFeel.fx_root.add_child(ring)
	_send_fx({"k": "ring", "x": roundf(center.x), "y": roundf(center.y), "r": roundf(radius), "c": "801ab3", "th": true})
	var inner := RingFx.new()
	inner.position = center
	inner.radius = radius * 0.45
	inner.color = Color(1.0, 0.85, 0.3)
	GameFeel.fx_root.add_child(inner)
	GameFeel.shake(8.0 + minf(lvl * 0.3, 8.0))
	GameFeel.hitstop(0.08 if knocked > 0 else 0.05)
	Sfx.play("aura", 0.6)


func _haki_echo() -> void:
	if player.is_alive():
		_haoshoku(true)


# ---------------------------------------------------------------------------
# Schattendoppelgänger: clones are full copies of the player (player.tscn),
# steered by clone_brain.gd. They stay until they die or are dismissed
# (clones_dismiss). Count, strength, abilities and smarts come from the
# clone mastery (SkillData.clone_*).
# ---------------------------------------------------------------------------

func _live_clones() -> int:
	var live := []
	for c in player.clones:
		if is_instance_valid(c) and not c.is_queued_for_deletion() and c.is_alive():
			live.append(c)
	player.clones = live
	return live.size()


## Why a skill key does nothing yet.
func _locked_text(skill: String) -> String:
	var req: Dictionary = SkillData.SKILLS[skill].get("unlock", {})
	for d: String in req:
		return "Ab %s %d" % [SkillData.discipline_name(d), int(req[d])]
	return "Noch nicht gelernt"


## Tops the squad up to the mastery's clone count.
func _summon_clones() -> void:
	var lvl := GameState.prof_level("clones")
	var n := SkillData.clone_count(lvl) - _live_clones()
	if n <= 0:
		return
	var scene: PackedScene = load(PLAYER_SCENE)
	Sfx.play("dash", 1.4)
	for i in n:
		var c = scene.instantiate()
		c.is_clone = true
		c.clone_owner = player
		c.clone_power = SkillData.clone_power(lvl)
		_next_clone_id += 1
		c.clone_id = _next_clone_id
		var brain := CloneBrain.new()
		brain.name = "Brain"
		c.add_child(brain)
		c.inp = brain.vin
		c.facing = player.facing
		var k: int = player.clones.size()
		var side := -1.0 if k % 2 == 0 else 1.0
		c.position = player.global_position + Vector2(side * player.facing * (45.0 + 25.0 * (k / 2)), -2.0)
		player.get_parent().add_child(c)
		player.clones.append(c)
		GameFeel.hit_spark(c.global_position + Vector2(0, -44), 0.0, Color(1, 1, 1, 0.85), 1.8)


## All clones go up in smoke (the dismiss key, or the player fell).
func dismiss_clones() -> void:
	for c in player.clones.duplicate():
		if is_instance_valid(c):
			c.vanish()
	player.clones = []


# ---------------------------------------------------------------------------
# U: evolution / overdrive
# ---------------------------------------------------------------------------

## U: tap = transform (Super-Saiyajin: SSJ), hold from normal form =
## charge up through the unlocked stages and release on the one you want.
## While transformed: tap = next SSJ stage, hold = power down.
const U_HOLD := 0.3
const U_POWER_DOWN := 0.6


func _tick_ultimate(delta: float, can_act: bool) -> void:
	if player.is_clone:
		# Clones: U = their evolution right away (never Super-Saiyajin,
		# so no scream / stages).
		if player.inp.is_action_just_pressed("ultimate") and can_act:
			_try_ultimate()
		return
	if powering_up():
		_tick_powerup(delta)
		return
	if player.inp.is_action_just_pressed("ultimate"):
		_u_open = true
		_u_held = 0.0
		if mode == "" and not "super_saiyan" in SkillData.evo_parts(GameState.evolution):
			# Other evolutions: transform right away.
			_u_open = false
			if can_act:
				_try_ultimate()
			return
	if not _u_open:
		return
	if player.inp.is_action_pressed("ultimate"):
		_u_held += delta
		if mode == "" and _u_held >= U_HOLD and can_act and _can_transform(true):
			# Charge up from normal form: the target stage climbs.
			_u_open = false
			_begin_powerup(1, true)
		elif mode != "" and _u_held >= U_POWER_DOWN:
			_u_open = false
			power_down()
		return
	# Released before the hold threshold: a tap.
	_u_open = false
	if not can_act:
		return
	if mode == "":
		if _can_transform(false):
			_begin_powerup(1, false)
	elif has_mode("super_saiyan"):
		if ssj_stage < _ssj_max():
			_begin_powerup(ssj_stage + 1, false)
		else:
			var msg := "Höchste Stufe" if _ssj_max() >= SkillData.SSJ_STAGES.size() else \
				"%s ab Meisterung %d" % [SkillData.SSJ_STAGES[ssj_stage].short, SkillData.SSJ_STAGE_LEVELS[ssj_stage]]
			GameFeel.text_popup(player.global_position + Vector2(0, -120), msg, Color(1.0, 0.9, 0.4))


func _ssj_max() -> int:
	return SkillData.ssj_max_stage(GameState.prof_level("super_saiyan"))


func _can_transform(quiet: bool) -> bool:
	if GameState.evolution == "":
		if not quiet:
			GameFeel.text_popup(player.global_position + Vector2(0, -110), "Noch keine Evolution", Color(1.0, 0.8, 0.4))
			Sfx.play("no", 1.0)
		return false
	if player.overdrive < 100.0:
		if not quiet:
			GameFeel.text_popup(player.global_position + Vector2(0, -110), "Overdrive nicht voll", Color(1.0, 0.8, 0.4))
		return false
	return charge_t < 0.0 and not beam_on


## Scream pitch per target stage (higher stage = a bit more strained).
static func _scream_pitch(stage: int) -> float:
	return minf(1.0 + 0.05 * (stage - 1), 1.2)


const SCREAM_RISE := 0.06   # pitch gained per second


## Super-Saiyajin transformation: the player stands, screams and the aura
## flares; at the end the stage changes with a burst.
func _begin_powerup(target: int, charging: bool) -> void:
	powerup_t = 0.0
	powerup_target = target
	powerup_charging = charging
	_powerup_len = SkillData.SSJ_STEP_TIME if mode != "" else SkillData.SSJ_POWERUP_TIME
	_scream = Sfx.play("scream", _scream_pitch(target))
	player.charging = true
	player.invulnerable = true
	player.velocity.x = 0.0
	GameFeel.shake(4.0)


func _tick_powerup(delta: float) -> void:
	powerup_t += delta
	if _scream and not _scream.playing:
		# Still holding U after a full breath: scream again.
		_scream = Sfx.play("scream", _scream_pitch(powerup_target))
	elif _scream:
		# The voice climbs while the power rises.
		_scream.pitch_scale += SCREAM_RISE * delta
	GameFeel.shake(2.0 + 2.0 * powerup_target)
	if int(powerup_t * 30.0) % 3 == 0:
		# Dust and rocks pulled up around the feet.
		var p: Vector2 = player.global_position + Vector2(randf_range(-70, 70), -4)
		GameFeel.hit_spark(p, 0.6, Color(1.0, 0.9, 0.5, 0.8), 1.0)
	if powerup_charging:
		var reached := 1 + int(powerup_t / SkillData.SSJ_CHARGE_PER_STAGE)
		var top := mini(reached, _ssj_max())
		if top > powerup_target:
			powerup_target = top
			GameFeel.text_popup(player.global_position + Vector2(0, -130), SkillData.SSJ_STAGES[top - 1].short, Color(1.0, 0.9, 0.3))
			GameFeel.shake(10.0)
			GameInput.vibrate(60)
		if not player.inp.is_action_pressed("ultimate") and powerup_t >= 0.25:
			_finish_powerup()
		return
	if powerup_t >= _powerup_len:
		_finish_powerup()


func _finish_powerup() -> void:
	# The scream rings out over the burst.
	Sfx.fade_out(_scream, "scream", 0.8)
	_scream = null
	powerup_t = -1.0
	powerup_charging = false
	player.charging = false
	player.invulnerable = false
	if mode == "":
		_try_ultimate(powerup_target)
	else:
		_set_ssj_stage(powerup_target)


func _set_ssj_stage(stage: int) -> void:
	ssj_stage = clampi(stage, 1, SkillData.SSJ_STAGES.size())
	var col: Color = SkillData.MODES.super_saiyan.color
	explode(player.global_position + Vector2(0, -44), 160.0 + 40.0 * ssj_stage, 14.0 * ssj_stage, col, 650.0)
	GameFeel.shake(10.0 + 4.0 * ssj_stage)
	GameFeel.hitstop(0.1)
	Sfx.play("aura", 0.9 + 0.1 * ssj_stage)
	GameInput.vibrate(120)
	player.refresh_stats()
	mode_started.emit(mode_name())


## Banner name of the active mode, with the SSJ stage.
func mode_name() -> String:
	var names := []
	for m: String in modes:
		if m == "super_saiyan" and ssj_stage > 0:
			names.append(SkillData.SSJ_STAGES[ssj_stage - 1].name)
		else:
			names.append(SkillData.MODES[m].name)
	return " × ".join(names)


func _try_ultimate(ssj := 1) -> void:
	if mode != "" or not _can_transform(false):
		return
	modes = SkillData.evo_parts(GameState.evolution)
	if player.is_clone:
		modes.erase("super_saiyan")   # Marcel: Super-Saiyajin doesn't power up clones
		if modes.is_empty():
			return
	mode = modes[0]
	ssj_stage = clampi(ssj, 1, _ssj_max()) if has_mode("super_saiyan") else 0
	var dur := 0.0
	var col := Color(0, 0, 0)
	for m: String in modes:
		var d := float(SkillData.MODES[m].duration)
		if m == "super_saiyan":
			d = SkillData.ssj_duration(GameState.prof_level("super_saiyan"))
		dur = maxf(dur, d)
		col += SkillData.MODES[m].color / modes.size()
	mode_duration = dur
	mode_time = mode_duration
	# Activation burst (bigger for fused evolutions and higher SSJ stages)
	explode(player.global_position + Vector2(0, -44), 200.0 * (1.0 + 0.3 * (modes.size() - 1) + 0.2 * maxi(0, ssj_stage - 1)), 20.0 * modes.size(), col, 700.0)
	GameFeel.shake(14.0)
	GameFeel.hitstop(0.12)
	for m: String in modes:
		match m:
			"gear":
				player.shield = 60.0
			"super_saiyan":
				player.energy = player.stats.max_energy
				player.train("super_saiyan", SkillData.SSJ_XP_TRANSFORM)
	player.refresh_stats()
	Sfx.play("aura", 1.0)
	if not player.is_clone:
		GameInput.vibrate(150)
	mode_started.emit(mode_name())


## Ends the mode early (U held). What is left of the bar stays.
func power_down() -> void:
	if mode == "":
		return
	var left: float = player.overdrive
	_end_mode()
	player.overdrive = left
	GameFeel.text_popup(player.global_position + Vector2(0, -110), "Verwandlung beendet", Color(1.0, 0.9, 0.6))
	Sfx.play("dash", 0.7)


func _end_mode() -> void:
	mode = ""
	modes = []
	ssj_stage = 0
	player.overdrive = 0.0
	player.shield = 0.0
	player.refresh_stats()
	mode_ended.emit()


func _tick_mode(delta: float) -> void:
	if mode == "":
		return
	# Higher SSJ stages burn through the time faster.
	var drain := 1.0
	if has_mode("super_saiyan") and ssj_stage > 0:
		drain = float(SkillData.SSJ_STAGES[ssj_stage - 1].drain)
		# Mastery grows with every second spent transformed (more in higher stages).
		_ssj_xp += delta * SkillData.SSJ_XP_PER_SEC * ssj_stage
		if _ssj_xp >= 1.0:
			var n := int(_ssj_xp)
			_ssj_xp -= n
			player.train("super_saiyan", n)
		if ssj_stage <= 2 and GameState.has_perk("super_saiyan", "calm"):
			drain *= 0.7
		if GameState.has_perk("super_saiyan", "aura"):
			_ssj_aura_tick -= delta
			if _ssj_aura_tick <= 0.0:
				_ssj_aura_tick = 0.5
				var burn_dmg: float = 5.0 * ssj_stage * GameState.prof_mult("super_saiyan") * player.stat("damage_mult")
				for e in alive_enemies():
					if e.global_position.distance_to(player.global_position) < 140.0:
						e.take_hit(maxi(1, int(round(burn_dmg))), Vector2.ZERO, false)
	if GameState.has_perk("energy_mastery", "master"):
		drain *= 0.7
	mode_time -= delta * drain
	player.overdrive = 100.0 * clampf(mode_time / mode_duration, 0.0, 1.0)
	# Sage: nature energy slows nearby enemies and heals you.
	if has_mode("sage"):
		player.heal(4.0 * delta)
		_sage_tick -= delta
		if _sage_tick <= 0.0:
			_sage_tick = 0.25
			for e in alive_enemies():
				if e.global_position.distance_to(player.global_position) < 280.0:
					e.slowed = maxf(e.slowed, 0.4)
	# Gear: the shield recharges.
	if has_mode("gear"):
		_shield_tick -= delta
		if _shield_tick <= 0.0:
			_shield_tick = 3.0
			player.shield = maxf(player.shield, 40.0)
	if mode_time <= 0.0:
		_end_mode()


## Called by the player at the start of every combo swing.
func on_swing(index: int) -> void:
	if has_mode("bankai"):
		# Bankai: every swing launches a black-red sword wave.
		var f: float = player.facing
		var dmg := (10.0 + index * 4.0) * GameState.prof_mult(GameState.style)
		_projectile("bankai_wave", player.global_position + Vector2(f * 40.0, -50.0), Vector2(f * 900.0, 0), dmg, true, 0.5)
	elif not player.is_fist():
		# Klingenwelle / Klingensturm (Schwertkampf mastery).
		var last: bool = index == PlayerData.COMBO.size() - 1
		if GameState.has_perk("sword", "wave_all") or (last and GameState.has_perk("sword", "wave")):
			var f: float = player.facing
			var dmg := float(PlayerData.COMBO[index].damage) * 0.5 * GameState.prof_mult("sword")
			var life := 0.7 if GameState.has_perk("sword", "master") else 0.35
			_projectile("sword_wave", player.global_position + Vector2(f * 40.0, -50.0), Vector2(f * 900.0, 0), dmg, true, life)
	if player.is_fist() and index == PlayerData.FIST_COMBO.size() - 1 and GameState.has_perk("fist", "cannon"):
		var f: float = player.facing
		_projectile("air_ball", player.global_position + Vector2(f * 40.0, -50.0), Vector2(f * 850.0, 0), 20.0 * GameState.prof_mult("fist"), true, 0.6)


## Called by the player for every melee hit that lands. dmg = damage dealt,
## first = first enemy hit by this swing.
func on_melee_hit(target: Node, finisher: bool, dmg: int, first: bool) -> void:
	if not is_instance_valid(target):
		return
	var at: Vector2 = target.global_position + Vector2(0, -40)
	var style_mult := GameState.prof_mult(GameState.style)
	if has_mode("gear") and finisher:
		# Gear: the finisher sends a shockwave through the crowd.
		explode(at, 130.0, 18.0 * style_mult, Color(1.0, 0.45, 0.55), 600.0)
	if player.is_fist():
		if finisher and "stunned" in target and GameState.has_perk("fist", "stun"):
			target.stunned = maxf(target.stunned, 1.0)
		if first and (GameState.has_perk("fist", "master") or (finisher and GameState.has_perk("fist", "shock"))):
			explode(at, 100.0, 10.0 * style_mult, Color(1.0, 0.75, 0.4), 300.0, true)
		return
	if not "ai" in target or target.ai == target.AI.DEAD:
		return
	if GameState.has_perk("sword", "execute") and target.type_key != "boss" and target.hp <= target.max_hp * 0.15:
		GameFeel.text_popup(target.global_position + Vector2(0, -target.data.size.y - 30), "GNADENSTOSS", Color(1.0, 0.4, 0.4))
		target.take_hit(int(ceil(target.hp / 0.7)) + 1, Vector2(player.facing * 300.0, -200.0), true)
	elif GameState.has_perk("sword", "double"):
		player._delayed_extra_hit(target, dmg * 0.35, Vector2.ZERO)


## Called for every enemy killed while this player is in the stage.
func on_kill() -> void:
	if GameState.has_perk("energy_mastery", "kill_energy"):
		player.add_energy(5.0)
	if ssj_stage > 0 and GameState.has_perk("super_saiyan", "frenzy"):
		mode_time = minf(mode_time + 0.6, mode_duration)


# ---------------------------------------------------------------------------
# Passive effects
# ---------------------------------------------------------------------------

func _tick_passives(delta: float) -> void:
	# Reiatsu pressure: damage nearby enemies twice per second.
	var aura_dps: float = player.stat("aura_damage")
	if aura_dps > 0.0:
		_aura_tick -= delta
		if _aura_tick <= 0.0:
			_aura_tick = 0.5
			for e in alive_enemies():
				if e.global_position.distance_to(player.global_position) < 120.0:
					e.take_hit(maxi(1, int(round(aura_dps * 0.5))), Vector2.ZERO, false)
	# Super-Gear fusion: push enemies away and regenerate HP.
	if GameState.has_flag("super_gear"):
		player.heal(1.5 * delta)
		_gear_tick -= delta
		if _gear_tick <= 0.0:
			_gear_tick = 1.0
			for e in alive_enemies():
				var d: float = e.global_position.x - player.global_position.x
				if absf(d) < 110.0:
					player.deal_damage(e, 6.0, Vector2(signf(d) * 380.0, -120.0), "skill")


func alive_enemies() -> Array:
	var out := []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("hurtbox_rect") and e.ai != e.AI.DEAD:
			out.append(e)
	return out


