extends Node
## What all skills share: the state of the skill runner, costs and
## cooldowns, aiming, and the tools skills are built from (projectiles,
## beams, explosions).
##
## The skill runner is built in layers, each file adding to the one before:
##     skills_base.gd         this file
##     skills_forms.gd        what each evolution does beyond its stats
##     skills_links.gd        crossings of the Skilltree, other passives
##     skills_evolution.gd    U: starting, holding and ending evolutions
##     skills_kamehameha.gd   charging and the sustained beam
##     skills.gd              reads the buttons; Leerenschnitt, Mahlstrom,
##                            Wille der Wacht, clones, fusion cores

signal mode_started(mode_name: String)
signal mode_ended

const PlayerProjectile := preload("res://scripts/player/player_projectile.gd")
const MapObject := preload("res://scripts/world/objects/map_object.gd")
const CloneBrain := preload("res://scripts/player/clone_brain.gd")
## Loaded at runtime: player.tscn preloads this script (no cycle).
const PLAYER_SCENE := "res://scenes/player.tscn"
const RingFx := preload("res://scripts/fx/ring_fx.gd")
const BeamFx := preload("res://scripts/fx/beam_fx.gd")
const FusionOrb := preload("res://scripts/player/fusion_orb.gd")
const RasenganBall := preload("res://scripts/player/rasengan_ball.gd")
const GroundPatch := preload("res://scripts/fx/ground_patch.gd")
const Afterimage := preload("res://scripts/fx/afterimage.gd")

## What is dealing damage right now, for the damage table of the versus mode
## (VersusData.HITS). "" = nothing in particular.
var hit_tag := ""
## How far the Leerenschnitt or Mahlstrom that hits right now was charged
## (SkillData.shot_power), for the same table.
var hit_power := 1.0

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
var charge_t := -1.0          # >= 0 while charging a skill (real seconds)
var charge_skill := ""        # "kamehameha", "getsuga" or "rasengan"
## Charge in "mastery seconds": real time x MasteryData.kame_charge_rate.
var charge_amount := 0.0
## Sonnenlanze aim (elevation, radians): 0 = forward, PI/4 = diagonally up,
## PI/2 = straight up, negative = the same downwards. Up / down held =
## straight up / down, with left/right = diagonal.
var aim := 0.0
var _charge_action := ""
var _charge_sound := 0.0

## Sonnenlanze beam after release. Without a new press it lasts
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

var _gear_tick := 0.0
var _next_clone_id := 0
var _sage_tick := 0.0
var _shield_tick := 0.0

## Sonnenform: current stage (0 = not transformed, 1-4 = Sonnenform..Finsternis).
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
var _ssj_aura_tick := 0.0


func _ready() -> void:
	player = get_parent()


## Extra stat value from the active evolution mode(s).
func mode_bonus(key: String) -> float:
	var v := 0.0
	for m: String in modes:
		v += float(SkillData.MODES[m].stats.get(key, 0.0))
	return v + ssj_bonus(key) + _stage_bonus(key)


## Stat bonus of the current Sonnenform stage (0 when not transformed).
func ssj_bonus(key: String) -> float:
	if ssj_stage <= 0 or not has_mode("super_saiyan"):
		return 0.0
	return float(MasteryData.SSJ_STAGES[ssj_stage - 1].stats.get(key, 0.0))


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


func _pay(skill: Dictionary, cost_key := "cost") -> bool:
	return _pay_amount(float(skill[cost_key]))


## Energieniveau makes every cost smaller; spending trains it.
## reduced = the cost already includes the Energieniveau discount.
func _pay_amount(cost: float, reduced := false) -> bool:
	if has_mode("super_saiyan"):
		return true   # infinite ki
	if not reduced:
		cost *= GameState.energy_cost_mult()
	if not player.is_on_floor() and GameState.linked("weightless"):
		cost *= 0.7
	if GameState.has_perk("energy_mastery", "free_cast") and randf() < 0.2:
		GameFeel.text_popup(player.global_position + Vector2(0, -110), "Reine Energie!", Color(0.6, 1.0, 0.9))
		_note_use()
		return true
	if player.energy < cost:
		GameFeel.text_popup(player.global_position + Vector2(0, -110), "Keine Energie!", Color(0.5, 0.7, 1.0))
		Sfx.play("no", 1.0)
		return false
	player.energy -= cost
	if not player.is_clone:
		GameState.spend_energy(cost)
	_note_use()
	return true


## A skill really goes off (challenge "only the combo").
func _note_use() -> void:
	if not player.is_clone:
		Challenges.skill_used()


## A sealed attack (SealData) goes up in smoke: no damage, no cost.
func fizzle(id: String) -> void:
	if player.is_clone:
		return
	SealData.note(id)
	GameFeel.text_popup(player.global_position + Vector2(0, -115), "VERSCHLUCKT", Color(0.72, 0.62, 0.95))
	var ring := RingFx.new()
	ring.position = player.global_position + Vector2(player.facing * 34.0, -48.0)
	ring.radius = 34.0
	ring.color = Color(0.45, 0.35, 0.65)
	GameFeel.fx_root.add_child(ring)
	Sfx.play("no", 0.7)


## The base skill behind every pressure wave (Player.deal_damage: used).
const WILL := ["haoshoku"]


func _set_cooldown(skill: String, base: float) -> void:
	var cd := base * (1.0 - clampf(player.stat("cooldown_reduction"), 0.0, 0.6))
	cooldowns[skill] = cd
	cooldown_max[skill] = cd


## Beam from any point (used by fusion cores).
func beam_at(origin: Vector2, f: float, length: float, height: float, dmg: float, color: Color, core: Color, used: Array) -> void:
	_beam(origin, f, length, height, dmg, color, core, true, 0.0, used)


## Aim from the current input (see `aim`).
func read_aim() -> float:
	var v := signf(player.inp.get_axis(MapGen.down_key(player.inp), MapGen.up_key(player.inp)))
	if v == 0.0:
		return 0.0
	if player.inp.is_action_pressed("move_left") or player.inp.is_action_pressed("move_right"):
		return v * PI * 0.25
	return v * PI * 0.5


## Unit direction of an aimed shot for facing `f` and elevation `a`.
static func aim_dir(f: float, a: float) -> Vector2:
	return Vector2(f * cos(a), -sin(a))


## Skill visual for the partners. A clone's carry its id, so they go away
## with the clone there too.
func _send_fx(d: Dictionary) -> void:
	if player.is_clone:
		d["cl"] = player.clone_id
	if VersusData.on():
		d["fi"] = player.fighter
	Net.fx(d)


## Damage every enemy inside a beam (energy damage). burn = damage per second
## of the fire it leaves on them.
func _beam_hits(origin: Vector2, f: float, angle: float, length: float, height: float, dmg: float, push: float, burn := 0.0, used: Array = ["kamehameha"]) -> void:
	var d := aim_dir(f, angle)
	var hits := 0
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
			if player.deal_damage(e, dmg, kb, "skill", false, "energy", used) <= 0:
				continue
			hits += 1
			if burn > 0.0 and e.has_method("apply_burn"):
				e.apply_burn(burn, 2.5)
	var lit := func(r: Rect2) -> bool:
		var rel := r.get_center() - origin
		var half := (absf(d.y) * r.size.x + absf(d.x) * r.size.y) * 0.5
		return rel.dot(d) >= 0.0 and rel.dot(d) <= length and absf(rel.cross(d)) <= height * 0.5 + half
	MapObject.strike(player, lit, d.x, height > 60.0)
	if hits > 0:
		on_lance_hit(minf(hits, 3) * 0.6)


## Instant beam (fusion cores): one hit, then fades.
## angle: elevation (0 = straight ahead, PI/2 = straight up).
func _beam(origin: Vector2, f: float, length: float, height: float, dmg: float, color: Color, core: Color, sound := true, angle := 0.0, used: Array = ["kamehameha"]) -> void:
	hit_tag = "lance_tick"   # (cores have their own, see core_hits)
	_beam_hits(origin, f, angle, length, height, dmg, 400.0, 0.0, used)
	hit_tag = ""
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
	if VersusData.on():
		p.owner_color = Versus.match_node.color_of(player.fighter)
	p.set_meta("shooter", player.get_instance_id())
	GameFeel.fx_root.add_child(p)
	var m := {"k": "proj", "s": style, "x": roundf(pos.x), "y": roundf(pos.y), "vx": roundf(vel.x), "vy": roundf(vel.y), "l": life}
	m.merge(net_extra)
	_send_fx(m)
	return p


## Area damage around `center`, pushing enemies outward. soft = frequent small
## waves: no explosion sound, hardly any shake. used = see Player.deal_damage.
func explode(center: Vector2, radius: float, dmg: float, color: Color, push := 450.0, soft := false, used: Array = []) -> void:
	if SealData.stops(used):
		return
	if player.is_clone:
		GameFeel.quiet += 1
	var r := radius
	var was_tag := hit_tag
	if hit_tag == "":
		hit_tag = "blast"
	for e in alive_enemies():
		var c: Vector2 = e.hurtbox_rect().get_center()
		if c.distance_to(center) <= r + 20.0:
			var dir: float = signf(c.x - center.x) if c.x != center.x else player.facing
			player.deal_damage(e, dmg, Vector2(dir * push, -220.0), "skill", false, "", used)
	hit_tag = was_tag
	var blast := func(hit: Rect2) -> bool:
		return hit.get_center().distance_to(center) <= r + 20.0 or hit.has_point(center)
	MapObject.strike(player, blast, player.facing, not soft)
	if not soft:
		for life in get_tree().get_nodes_in_group("small_life"):
			life.blast(center, r)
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


func explode_later(delay: float, center: Vector2, radius: float, dmg: float, color: Color, used: Array = []) -> void:
	await get_tree().create_timer(delay, false).timeout
	explode(center, radius, dmg, color, 450.0, false, used)


func alive_enemies() -> Array:
	var out := []
	for e in player.foes():
		if e.has_method("hurtbox_rect") and e.ai != e.AI.DEAD:
			out.append(e)
	return out


## Something that stays on the ground (ground_patch.gd).
func _patch(style: String, pos: Vector2, width: float, seconds: float) -> Node2D:
	var g := GroundPatch.new()
	g.style = style
	g.position = pos
	g.width = width
	g.lifetime = seconds
	g.player = player
	g.set_meta("shooter", player.get_instance_id())
	GameFeel.fx_root.add_child(g)
	_send_fx({"k": "patch", "s": style, "x": roundf(pos.x), "y": roundf(pos.y), "w": roundf(width), "l": seconds})
	return g


## Holds an enemy on its spot. Bosses only get slower.
func root(e: Node, seconds: float) -> void:
	if e.type_key == "boss":
		e.slowed = maxf(e.slowed, seconds)
	else:
		e.rooted = maxf(e.rooted, seconds)


## A clone in a versus match that only knows the bare hit: the player's sword
## waves, cannon fist and so on are not for it.
func bare_clone() -> bool:
	return player.is_clone and VersusData.on() and not MasteryData.clone_can(VersusData.clone_level(), "combo")


## The clones that join in when the player uses a skill (crossings).
func skilled_squad() -> Array:
	return [] if VersusData.on() and MasteryData.clone_skill_slots(VersusData.clone_level()) == 0 else squad()


## Living clones of this player.
func squad() -> Array:
	return player.clones.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.is_queued_for_deletion() and c.is_alive())


func nearest_enemy(from: Vector2, reach: float) -> Node:
	var best: Node = null
	for e in alive_enemies():
		var d: float = e.hurtbox_rect().get_center().distance_to(from)
		if d < reach:
			reach = d
			best = e
	return best


# ---------------------------------------------------------------------------
# Filled in by the layers above
# ---------------------------------------------------------------------------

## Stats the current stages of the evolutions add (skills_forms.gd).
func _stage_bonus(_key: String) -> float:
	return 0.0


## The Sonnenlanze hit something: energy it gives back (skills_links.gd).
func on_lance_hit(_energy: float) -> void:
	pass


## The effect of a skill, without paying for it. `mult` scales damage.
func _fire(_id: String, _mult: float, _power := 1.0) -> void:
	pass
