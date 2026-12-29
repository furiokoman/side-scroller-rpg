extends "res://scripts/versus/guard.gd"
## Blocking in the story and in co-op: the key, the Haltung and the look are
## those of a match (guard.gd), but the hits come from enemies (player_body.gd,
## take_hit). No Wachten, and no breaking free: that would eat the Overdrive
## the evolution needs.
##
## A hit only says where it pushes, so that is how block and parry know which
## side it comes from. A grab doesn't push and can't be blocked.

const PARRY_STUN := 0.9
const PARRY_STUN_BOSS := 0.5
const PARRY_REACH := Vector2(190, 130)
## Safe for a moment after a block or parry, so the same swing or beam doesn't
## hit in every frame.
const REST := 0.3

var _parry_frame := -1


func _break_free() -> void:
	pass


func _in_front(knockback: Vector2) -> bool:
	return knockback != Vector2.ZERO and (absf(knockback.x) < 1.0 or signf(-knockback.x) == signf(player.facing))


## Was the key pressed a moment ago? Then the hit does nothing and whoever
## swung is open.
func parries(knockback: Vector2) -> bool:
	if helpless() or player.state == player.State.HURT or not _in_front(knockback) \
			or _since_press > V.PARRY + (V.PARRY_NET if Net.is_guest() else 0.0):
		return false
	_parry_frame = Engine.get_physics_frames()
	_parry_fx = 0.35
	player._iframes = maxf(player._iframes, REST)
	player.add_energy(V.PARRY_ENERGY)
	player.add_overdrive(4.0)
	Sfx.play("crit", 1.5)
	GameInput.vibrate(25)
	GameFeel.text_popup(player.global_position + Vector2(0, -120), "PARIERT", Color(1.0, 0.85, 0.4))
	_stagger_attacker(signf(-knockback.x) if absf(knockback.x) >= 1.0 else player.facing)
	return true


## For what flies: it was parried just now (enemy_projectile.gd).
func parried_now() -> bool:
	return _parry_frame == Engine.get_physics_frames()


func _stagger_attacker(side: float) -> void:
	var best: Node = null
	var best_d := PARRY_REACH.x
	for e in get_tree().get_nodes_in_group("enemies"):
		if not "stunned" in e or not e.ai in [e.AI.ATTACK, e.AI.RECOVER]:
			continue
		var d: Vector2 = e.global_position - player.global_position
		if absf(d.x) < best_d and absf(d.y) < PARRY_REACH.y and (signf(d.x) == side or absf(d.x) < 20.0):
			best = e
			best_d = absf(d.x)
	if best:
		best.stunned = maxf(best.stunned, PARRY_STUN_BOSS if best.type_key == "boss" else PARRY_STUN)


## What comes through of a hit that would take `share` of the full life.
func blocks(share: float, knockback: Vector2) -> bool:
	if not active or not _in_front(knockback):
		return false
	_wear(share)
	_flash = 0.15
	_flash_c = Color(0.85, 0.92, 1.0)
	return true


## Standing behind the block or in a parry: no blinking.
func steady() -> bool:
	return active or _parry_fx > 0.0
