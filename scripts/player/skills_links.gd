extends "res://scripts/player/skills_forms.gd"
## What the crossings of the Skilltree do (WeaveData.CROSSINGS), everything
## the player adds to swings, hits, dashes, jumps and kills, and the passive
## effects that tick on their own.
## GameState.linked(key) = the crossing is open. Clones have the crossings
## too, but whatever sends out more things is left to the player: a squad of
## eight would fill the screen.

const JUDGE_TIME := 4.0
const RIFT_EVERY := 5        # Rissklinge: every fifth swing

var _judge_t := 0.0          # Richterhieb: time left for the double cut
var _flow := false           # Fließender Wechsel: the next hit counts double
var _swings := 0
var _mirror_t := 0.0


func _linked(key: String) -> bool:
	return not player.is_clone and GameState.linked(key)


# ---------------------------------------------------------------------------
# Moving
# ---------------------------------------------------------------------------

func on_jump(in_air: bool) -> void:
	if _linked("updraft"):
		player.add_energy(2.0)
	if in_air and has_mode("dusk") and _linked("dusk_jump"):
		var p := _projectile("shadow", player.global_position + Vector2(0, -50), Vector2(player.facing * 650.0, 0), 22.0 * GameState.prof_mult("dusk"), false, 1.2)
		p.homing = true
		p.seeks_all_around = true


func on_dash(from: Vector2) -> void:
	if _linked("updraft"):
		player.add_energy(3.0)
	_leave_shadow(from)
	if _linked("shadow_dash") and not SealData.locked("clones"):
		_shade(from, player.facing, 0.6)
		get_tree().create_timer(0.35, false).timeout.connect(_shadow_strike.bind(from))


func on_dash_end(from: Vector2) -> void:
	var at: Vector2 = player.global_position
	if GameState.linked("rift_break"):
		explode(at + Vector2(player.facing * 40.0, -45.0), 130.0, 30.0 * GameState.prof_mult("getsuga"), Color(0.5, 0.8, 1.0), 450.0, false, ["getsuga", "rasengan"])
	if form_perk("bankai", "trail"):
		ember_trail(from, at)


## Schattensprung: the shadow a dash left behind strikes once.
func _shadow_strike(at: Vector2) -> void:
	for e in alive_enemies():
		var c: Vector2 = e.hurtbox_rect().get_center()
		if absf(c.x - at.x) < 120.0 and absf(c.y - at.y + 44.0) < 80.0:
			player.deal_damage(e, 18.0 * GameState.prof_mult("clones"), Vector2(signf(c.x - at.x) * 180.0, -80.0), "skill", false, "cut", ["clones"])
	GameFeel.hit_spark(at + Vector2(0, -45), 0.0, Color(0.7, 0.68, 1.0), 1.4)


func on_style_switch() -> void:
	if player._since_attack < PlayerData.COMBAT.combo_reset and _linked("flow_switch"):
		_flow = true


# ---------------------------------------------------------------------------
# Swings and hits
# ---------------------------------------------------------------------------

## Factor for a melee hit that is about to land.
func melee_mult() -> float:
	if not _flow:
		return 1.0
	_flow = false
	GameFeel.text_popup(player.global_position + Vector2(0, -120), "Doppelt!", Color(1.0, 0.85, 0.4))
	return 2.0


## Called by the player at the start of every combo swing.
func on_swing(index: int) -> void:
	if bare_clone() or SealData.locked(player.my_style()):
		return
	var f: float = player.facing
	var from: Vector2 = player.global_position + Vector2(f * 40.0, -50.0)
	var fist: bool = player.is_fist()
	var last: bool = index == player._combo().size() - 1
	if has_mode("bankai"):
		ember_swing(index)
	elif (not fist and (GameState.has_perk("sword", "wave_all") or (last and GameState.has_perk("sword", "wave")))) \
			or (fist and last and _linked("duel_master") and not SealData.locked("sword")):
		# Klingenwelle / Klingensturm (Schwertkampf mastery).
		var dmg := float(PlayerData.COMBO[mini(index, PlayerData.COMBO.size() - 1)].damage) * 0.5 * GameState.prof_mult("sword")
		_projectile("sword_wave", from, Vector2(f * 900.0, 0), dmg, true, 0.7 if GameState.has_perk("sword", "master") else 0.35)
	if fist and last:
		if GameState.has_perk("fist", "cannon"):
			_projectile("air_ball", from, Vector2(f * 850.0, 0), 20.0 * GameState.prof_mult("fist"), true, 0.6)
		if _linked("whirl_fist"):
			small_ball(from, Vector2(f, 0), 0.6)
	if not fist and _linked("rift_blade") and not SealData.locked("getsuga"):
		_swings += 1
		if _swings % RIFT_EVERY == 0:
			var p := _projectile("getsuga", from, Vector2(f * MasteryData.GETSUGA_SPEED, 0), 14.0 * GameState.prof_mult("getsuga"), true, 0.5, {"sc": 0.55, "bk": has_mode("bankai")})
			p.size_scale = 0.55
			p.bankai = has_mode("bankai")


## Called by the player for every melee hit that lands. dmg = damage dealt,
## first = first enemy hit by this swing.
func on_melee_hit(target: Node, finisher: bool, dmg: int, first: bool) -> void:
	if not is_instance_valid(target) or not "ai" in target or bare_clone():
		return
	var at: Vector2 = target.global_position + Vector2(0, -40)
	var fist: bool = player.is_fist()
	var shared: bool = finisher and GameState.linked("duel_master")
	if has_mode("gear") and (finisher or (first and form_stage("gear") >= 3)):
		tide_blast(at, 1.0 if finisher else 0.5)
	if (fist or shared) and finisher and GameState.has_perk("fist", "stun"):
		target.stunned = maxf(target.stunned, 1.0)
	if first and ((fist and GameState.has_perk("fist", "master")) or (finisher and (fist or shared) and GameState.has_perk("fist", "shock"))):
		explode(at, 100.0, 10.0 * GameState.prof_mult(player.my_style()), Color(1.0, 0.75, 0.4), 300.0, true)
	if fist:
		if first and finisher and _linked("will_fist"):
			small_will(at, 150.0)
		if GameState.linked("root_fist"):
			root(target, 0.6)
		if has_mode("gear") and GameState.linked("surf_fist"):
			player.shield = minf(player.shield + 3.0, 90.0)
		return
	if target.ai == target.AI.DEAD:
		return
	if mode != "" and GameState.linked("ember_blade"):
		target.apply_burn(dmg * 0.25, 2.0)
	if GameState.has_perk("sword", "execute") and target.type_key != "boss" and target.hp <= target.max_hp * 0.15:
		GameFeel.text_popup(target.global_position + Vector2(0, -target.data.size.y - 30), "GNADENSTOSS", Color(1.0, 0.4, 0.4))
		target.take_hit(int(ceil(target.hp / 0.7)) + 1, Vector2(player.facing * 300.0, -200.0), true)
	elif GameState.has_perk("sword", "double"):
		player._delayed_extra_hit(target, dmg * 0.35, Vector2.ZERO)


func on_lance_hit(energy: float) -> void:
	if GameState.linked("sun_store") and not has_mode("super_saiyan"):
		player.add_energy(energy)


## Called for every enemy killed while this player is in the stage.
func on_kill(at: Vector2) -> void:
	if GameState.has_perk("energy_mastery", "kill_energy"):
		player.add_energy(5.0)
	if form_perk("super_saiyan", "frenzy") or form_perk("bankai", "frenzy"):
		mode_time = minf(mode_time + 0.6, mode_duration)
	if form_perk("sage", "seeds"):
		var g := _patch("blossom", Vector2(at.x, MapGen.floor_at(at.x, at.y - 40.0)), 20.0, 7.0)
		g.heal_share = 0.03


# ---------------------------------------------------------------------------
# Skills that call others
# ---------------------------------------------------------------------------

## After the Mahlstrom left the player's hand.
func _after_ball(dir: Vector2) -> void:
	if _linked("whirl_watch"):
		for c in skilled_squad():
			c.skills.small_ball(c.global_position + Vector2(0, -48) + dir * 30.0, dir, 0.4)


## After a Leerenschnitt. The clones' cuts are as strong and big as it was charged.
func _after_cut(dir: Vector2, dmg: float, power := 1.0) -> void:
	_judge_t = 0.0
	if _linked("shadow_cut"):
		for c in skilled_squad():
			var size := snappedf(0.7 * SkillData.shot_size(power), 0.01)
			var p: Node2D = c.skills._projectile("getsuga", c.global_position + Vector2(0, -48) + dir * 30.0, dir * MasteryData.GETSUGA_SPEED, dmg * 0.4, true, 0.8, {"sc": size})
			p.size_scale = size
			p.power = power


## Richterhieb: factor of the next Leerenschnitt.
func _judge_mult() -> float:
	return 2.0 if _judge_t > 0.0 else 1.0


## After the pressure wave of Wille der Wacht.
func _after_will() -> void:
	if _linked("judge_cut"):
		_judge_t = JUDGE_TIME
	if _linked("ghost_watch"):
		for c in skilled_squad():
			c.skills.small_will(c.global_position + Vector2(0, -44), 130.0)


## While the Sonnenlanze burns: mirrored by the clones, with a whirl around it.
func _along_beam(origin: Vector2, dir: Vector2, length: float, height: float, dps: float, delta: float) -> void:
	if _linked("sun_storm") and not SealData.locked("rasengan"):
		for e in alive_enemies():
			var rel: Vector2 = e.hurtbox_rect().get_center() - origin
			var along := rel.dot(dir)
			var off := rel - dir * along
			if along > 0.0 and along < length and off.length() > height * 0.4 and off.length() < height * 0.5 + 190.0 and e.type_key != "boss" and not e.wards_off(["kamehameha", "rasengan"], player.is_clone):
				e.rasengan_push(-off.normalized() * 240.0)
	_mirror_t -= delta
	if _mirror_t > 0.0 or not _linked("mirror_sun"):
		return
	_mirror_t = 0.3
	for c in skilled_squad():
		var from: Vector2 = c.global_position + Vector2(0, -48)
		var e := nearest_enemy(from, 700.0)
		if e:
			var to: Vector2 = e.hurtbox_rect().get_center() - from
			var f := signf(to.x) if to.x != 0.0 else 1.0
			c.skills._beam(from, f, to.length() + 60.0, 14.0, dps * 0.3 * 0.25, Color(1.0, 0.85, 0.4), Color(1.0, 1.0, 0.9), false, atan2(-to.y, absf(to.x)))


## Small ball of the Mahlstrom, without elements and explosion.
func small_ball(pos: Vector2, dir: Vector2, share: float) -> void:
	if SealData.locked("rasengan"):
		return
	var lvl := GameState.prof_level("rasengan")
	var b := RasenganBall.new()
	b.player = player
	b.set_meta("shooter", player.get_instance_id())
	b.dir = dir
	b.position = pos
	b.speed = MasteryData.RAS_SPEED * 1.2
	b.range_px = 260.0
	b.radius = 17.0
	b.damage = float(SkillData.SKILLS.rasengan.damage) * share * GameState.prof_mult("rasengan") * float(MasteryData.RAS_TIER_DAMAGE[MasteryData.ras_tier(lvl)])
	GameFeel.fx_root.add_child(b)
	_send_fx({"k": "ras", "x": roundf(pos.x), "y": roundf(pos.y), "dx": snappedf(dir.x, 0.01), "dy": snappedf(dir.y, 0.01),
		"sp": roundf(b.speed), "rg": b.range_px, "r": b.radius, "el": [], "tr": 0})


## A small pressure wave: stuns and pushes, no damage.
func small_will(center: Vector2, radius: float) -> void:
	if SealData.locked("haoshoku"):
		return
	var lvl := GameState.prof_level("haoshoku")
	hit_tag = "haoshoku"
	for e in alive_enemies():
		var c: Vector2 = e.hurtbox_rect().get_center()
		if c.distance_to(center) > radius:
			continue
		if e.wards_off(WILL, player.is_clone):
			e.ward_hit(WILL, player.is_clone)
			continue
		var grip := MasteryData.haki_grip(MasteryData.haki_edge(GameState.level, lvl, e.level()))
		if grip > 0.0:
			e.stunned = maxf(e.stunned, (0.3 if e.type_key == "boss" else 0.8) * grip)
			e.shove(Vector2(signf(c.x - center.x) * 260.0, -120.0) * grip)
	hit_tag = ""
	var ring := RingFx.new()
	ring.position = center
	ring.radius = radius
	ring.color = Color(0.55, 0.9, 0.95)
	GameFeel.fx_root.add_child(ring)
	_send_fx({"k": "ring", "x": roundf(center.x), "y": roundf(center.y), "r": roundf(radius), "c": "8ce6f2"})


# ---------------------------------------------------------------------------
# On their own
# ---------------------------------------------------------------------------

func _tick_passives(delta: float) -> void:
	if charge_t < 0.0 or charge_skill != "getsuga":   # waits for a cut that is being charged
		_judge_t = maxf(0.0, _judge_t - delta)
	# Springflut: push enemies away (no damage) and regenerate HP.
	if GameState.linked("spring_tide"):
		player.heal(1.5 * delta)
		_gear_tick -= delta
		if _gear_tick <= 0.0:
			_gear_tick = 1.0
			for e in alive_enemies():
				var d: float = e.global_position.x - player.global_position.x
				if absf(d) < 110.0 and e.type_key != "boss":
					e.shove(Vector2(signf(d) * 380.0, -120.0))
