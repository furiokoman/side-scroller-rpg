extends Node2D
## Somebody who lives in the village (VillageData.PEOPLE): stands or strolls
## about, turns to the player who comes close. Only drawn, nothing touches them.
##
## look: coat, hair, skin, sash, glow = colors; style = short, bun, braid, tail,
## long, bald; beard, bent, apron = true; hat = captain, cone; size; item =
## stick, wood, bottle, wrench, hammer, scroll. kind "owl" = Mira.

const Owl := preload("res://scripts/world/rescue_owl.gd")
const FotoLook := preload("res://foto/enemy_look.gd")

var def: Dictionary
var portrait := false      # big, on the screen of the conversation
var _t := randf() * 10.0
var _facing := -1.0
var _home := 0.0
var _step := 0.0           # > 0 while walking


func _ready() -> void:
	z_index = 4
	_home = position.x


func _process(delta: float) -> void:
	_t += delta
	if portrait:
		_facing = 1.0
		queue_redraw()
		return
	var player: Node2D = get_tree().get_first_node_in_group("player")
	var way := float(def.get("walk", 0.0))
	_step = 0.0
	if player and absf(player.global_position.x - global_position.x) < 190.0:
		_facing = -1.0 if player.global_position.x < global_position.x else 1.0
	elif way > 0.0:
		var goal := _home + sin(_t * 0.5) * way
		_step = absf(goal - position.x)
		if _step > 0.05:
			_facing = signf(goal - position.x)
		position.x = move_toward(position.x, goal, 90.0 * delta)
	if GameFeel.on_screen(global_position, 200.0):
		queue_redraw()


func height() -> float:
	return 74.0 if def.look.get("kind", "") == "owl" else 92.0 * float(def.look.get("size", 1.0))


func _draw() -> void:
	var look: Dictionary = def.look
	draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.25))
	Ink.disc(self, Vector2.ZERO, 22.0, Color(0, 0, 0, 0.3))
	if look.get("kind", "") == "owl":
		draw_set_transform(Vector2.ZERO)
		# Her perch: an old post.
		Ink.rect(self, Rect2(-5, -30, 10, 30), Color(0.24, 0.17, 0.14))
		Ink.rect(self, Rect2(-20, -32, 40, 6), Color(0.3, 0.21, 0.16))
		Owl.paint(self, Vector2(0, -58), _facing, 0.0, _t, 0.72)
		return
	draw_set_transform(Vector2.ZERO)
	FotoLook.villager(self)
