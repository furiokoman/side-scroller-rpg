extends Node
## Autoload "GameFeel": one place for all the "juice".
##
##   GameFeel.hitstop(0.05)                 # freeze the game for 50 ms
##   GameFeel.shake(8.0)                    # add screen shake (pixels)
##   GameFeel.damage_number(pos, 42, true)  # floating number, crit style
##   GameFeel.hit_spark(pos, dir, color)    # little burst of lines
##
## Effects are spawned into `fx_root`, which the level sets on startup.

const DamageNumber := preload("res://scripts/fx/damage_number.gd")
const HitSpark := preload("res://scripts/fx/hit_spark.gd")

## Node that floating effects get added to (set by main.gd).
var fx_root: Node2D
## Camera that receives shake (set by main.gd).
var camera: Node

## > 0 while a shadow clone acts: no hitstop, shake or text popups, so a
## squad of clones doesn't freeze and rattle the screen on every hit.
var quiet := 0

var _hitstop_until_ms := 0
var _hitstop_token := 0
var _hitstop_end_ms := -100000

## Small freezes (crits, ordinary hits) need this much free play time after
## the last freeze. In big fights dozens of hits land per second, and a freeze
## on each of them made the game stutter.
const HITSTOP_GAP_MS := 220
## Freezes at least this long (finishers, ultimates) always play.
const HITSTOP_BIG := 0.07
## Floating numbers / sparks alive at once; the oldest go first.
const MAX_NUMBERS := 18
const MAX_SPARKS := 24

var _numbers: Array[Node] = []
var _sparks: Array[Node] = []


## Freezes gameplay for `duration` seconds (real time). Overlapping calls
## extend the freeze instead of stacking it.
func hitstop(duration: float) -> void:
	if quiet > 0 or VersusData.on():
		return   # (a match goes on for everyone else)
	var now := Time.get_ticks_msec()
	if duration < HITSTOP_BIG and (now < _hitstop_until_ms or now - _hitstop_end_ms < HITSTOP_GAP_MS):
		return
	var until := now + int(duration * 1000.0)
	if until <= _hitstop_until_ms:
		return
	_hitstop_until_ms = until
	_hitstop_token += 1
	var token := _hitstop_token
	Engine.time_scale = 0.0
	# ignore_time_scale = true, otherwise the timer would be frozen too.
	await get_tree().create_timer(duration, true, false, true).timeout
	# Only the most recent hitstop may unfreeze the game.
	if token == _hitstop_token:
		Engine.time_scale = 1.0
		_hitstop_until_ms = 0
		_hitstop_end_ms = Time.get_ticks_msec()


func shake(strength: float) -> void:
	if quiet > 0:
		return
	if camera and camera.has_method("add_shake"):
		camera.add_shake(strength * Settings.shake)


func damage_number(pos: Vector2, amount: int, crit := false, color := Color.WHITE) -> void:
	if not fx_root:
		return
	var n := DamageNumber.new()
	n.setup(amount, crit, color)
	n.position = pos
	_add_capped(n, _numbers, MAX_NUMBERS)


## Floating text (e.g. "Ausgewichen!", "Keine Energie!").
func text_popup(pos: Vector2, text: String, color := Color.WHITE) -> void:
	if not fx_root or quiet > 0:
		return
	var n := DamageNumber.new()
	n.setup_text(Lang.t(text), color)
	n.position = pos
	_add_capped(n, _numbers, MAX_NUMBERS)


func hit_spark(pos: Vector2, direction: float, color := Color.WHITE, size := 1.0) -> void:
	if not fx_root:
		return
	var s := HitSpark.new()
	s.setup(direction, color, size)
	s.position = pos
	_add_capped(s, _sparks, MAX_SPARKS)


## Adds a short-lived effect; past `cap` the oldest one is removed, so heavy
## fights don't pile up hundreds of nodes that each redraw every frame.
func _add_capped(node: Node, list: Array[Node], cap: int) -> void:
	var i := 0
	while i < list.size():
		if not is_instance_valid(list[i]) or list[i].is_queued_for_deletion():
			list.remove_at(i)
		else:
			i += 1
	while list.size() >= cap:
		list.pop_front().queue_free()
	list.append(node)
	fx_root.add_child(node)
