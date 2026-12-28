extends Node
## An opponent, the way skills see an enemy: it answers to everything they ask
## of one (enemy_body.gd) and passes what they do on to the match. One for every
## pair of attacker and figure; the figure is its parent, so it goes with it.

enum AI { ALIVE, WINDUP, ATTACK, DEAD }

var match_node          # match.gd
var figure              # the player_body it stands for (fighter or clone)
var by := 0             # fighter who attacks, 0 = something on the map

const data := {"size": Vector2(32, 84), "weight": 1.0, "ai": "rival", "xp": 0}
const type_key := "rival"
const elite := false
## The ball grinds a figure that is moved elsewhere without pulling itself back.
const net_puppet := false

var ai: int:
	get:
		return AI.ALIVE if is_instance_valid(figure) and figure.is_alive() and not figure.is_queued_for_deletion() else AI.DEAD
var global_position: Vector2:
	get:
		return figure.global_position
var hp: float:
	get:
		return figure.hp
var max_hp: float:
	get:
		return figure.stats.get("max_hp", VersusData.LIFE)
var velocity: Vector2:
	get:
		return figure.velocity
	set(v):
		if by == 0:   # things on the map lift the figures of this device
			match_node.effect(self, "push", 0.0, v)

## What skills set on an enemy.
var stunned: float:
	set(v):
		match_node.effect(self, "stun", v)
var slowed: float:
	set(v):
		match_node.effect(self, "slow", v)
var rooted: float:
	set(v):
		match_node.effect(self, "root", v)
var guard_broken := 0.0
var _hp_bar := 0.0
var _type_popup := 0.0
var _poise_left := 0.0


func hurtbox_rect() -> Rect2:
	return figure.hurtbox()


## Hits that don't come through the player's damage formula.
func take_hit(n: int, kb: Vector2, _crit := false) -> bool:
	match_node.raw_hit(self, n, kb)
	return true


func shove(v: Vector2) -> void:
	match_node.effect(self, "shove", 0.0, v)


func rasengan_push(v: Vector2, _seconds := 0.2) -> void:
	match_node.effect(self, "push", 0.0, v, "rasengan")


## Life is lost in one go here, nothing burns on.
func apply_burn(_dps: float, _seconds: float) -> void:
	pass


func apply_bleed(_dps: float, _seconds: float) -> void:
	pass


func damage_type_mult(_kind: String) -> float:
	return 1.0


## Wille der Wacht compares levels: in a match both are the same, so it stuns
## everyone and knocks nobody out (MasteryData.haki_edge = 0).
func level() -> int:
	return GameState.level + int(ceil(MasteryData.haki_bonus(GameState.prof_level("haoshoku"))))


## The wards of enemies (DefenseData). Players defend themselves with guard.gd,
## on the device that plays them.
func wards_off(_used: Array, _by_clone := false) -> bool:
	return false


func ward_hit(_used: Array, _by_clone := false) -> void:
	pass


func wear_ward(_amount: float, _share := true) -> void:
	pass


func study(_used: Array, _amount: int, _by_clone := false) -> void:
	pass
