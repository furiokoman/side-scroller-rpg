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

var _hitstop_until_ms := 0
var _hitstop_token := 0


## Freezes gameplay for `duration` seconds (real time). Overlapping calls
## extend the freeze instead of stacking it.
func hitstop(duration: float) -> void:
	var until := Time.get_ticks_msec() + int(duration * 1000.0)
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


func shake(strength: float) -> void:
	if camera and camera.has_method("add_shake"):
		camera.add_shake(strength)


func damage_number(pos: Vector2, amount: int, crit := false, color := Color.WHITE) -> void:
	if not fx_root:
		return
	var n := DamageNumber.new()
	n.setup(amount, crit, color)
	n.position = pos
	fx_root.add_child(n)


## Floating text (e.g. "Ausgewichen!", "Keine Energie!").
func text_popup(pos: Vector2, text: String, color := Color.WHITE) -> void:
	if not fx_root:
		return
	var n := DamageNumber.new()
	n.setup_text(text, color)
	n.position = pos
	fx_root.add_child(n)


func hit_spark(pos: Vector2, direction: float, color := Color.WHITE, size := 1.0) -> void:
	if not fx_root:
		return
	var s := HitSpark.new()
	s.setup(direction, color, size)
	s.position = pos
	fx_root.add_child(s)
