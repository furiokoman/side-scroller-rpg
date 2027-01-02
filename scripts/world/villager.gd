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
	if FotoLook.villager(self):
		return
	var k := float(look.get("size", 1.0))
	var walking := _step > 0.05
	var bob := absf(sin(_t * 9.0)) * 2.0 if walking else sin(_t * 1.8) * 0.8
	draw_set_transform(Vector2(0, -bob), 0.0, Vector2(k * _facing, k))
	var coat: Color = look.coat
	var skin: Color = look.get("skin", Color(0.93, 0.77, 0.65))
	var hair: Color = look.get("hair", Color(0.3, 0.2, 0.15))
	var style: String = look.get("style", "short")
	var lean := 7.0 if look.get("bent", false) else 0.0
	if look.has("glow"):
		Ink.disc(self, Vector2(0, -48), 56.0 + sin(_t * 1.5) * 3.0, Color(look.glow, 0.1))
		Ink.disc(self, Vector2(0, -48), 36.0, Color(look.glow, 0.12))
	var stride := sin(_t * 9.0) * 7.0 if walking else 4.0
	for s: float in [-1.0, 1.0]:
		Ink.line(self, Vector2(s * 3.0, -26), Vector2(s * stride, 0), coat.darkened(0.55), 7.0)
	var head := Vector2(lean + 1.0, -78)
	if style == "long":
		Ink.poly(self, PackedVector2Array([head + Vector2(-11, -4), head + Vector2(2, -6), Vector2(-4, -30), Vector2(-17, -34)]), hair)
	# Coat
	Ink.poly(self, PackedVector2Array([Vector2(-9 + lean, -66), Vector2(9 + lean, -66), Vector2(15, -14), Vector2(-15, -14)]), coat)
	Ink.poly(self, PackedVector2Array([Vector2(-9 + lean, -66), Vector2(-2 + lean, -66), Vector2(-6, -14), Vector2(-15, -14)]), coat.darkened(0.22))
	if look.get("apron", false):
		Ink.poly(self, PackedVector2Array([Vector2(-1 + lean, -56), Vector2(9 + lean, -56), Vector2(13, -20), Vector2(-1, -20)]), Color(0.78, 0.7, 0.58))
	Ink.line(self, Vector2(-12 + lean * 0.4, -40), Vector2(12 + lean * 0.4, -40), look.get("sash", coat.darkened(0.45)), 5.0)
	# Head
	Ink.disc(self, head, 11.0, skin)
	if style != "bald":
		for i in 5:
			var a := PI * (0.55 + 0.19 * i)
			Ink.disc(self, head + Vector2(cos(a) * 8.0, -absf(sin(a)) * 8.0 - 1.0), 6.0, hair)
		Ink.disc(self, head + Vector2(-7, 1), 5.0, hair)
	match style:
		"bun":
			Ink.disc(self, head + Vector2(-8, -12), 6.0, hair)
		"braid":
			for i in 4:
				Ink.disc(self, head + Vector2(-10 - i, 8 + i * 8), 4.4 - i * 0.5, hair)
		"tail":
			Ink.line(self, head + Vector2(-8, -6), head + Vector2(-20, 14 + sin(_t * 2.0) * 2.0), hair, 6.0)
	if look.get("beard", false):
		Ink.poly(self, PackedVector2Array([head + Vector2(-6, 3), head + Vector2(11, 1), head + Vector2(8, 16), head + Vector2(0, 20)]), hair)
	if fmod(_t, 3.7) > 0.14:
		Ink.disc(self, head + Vector2(5.5, -1), 1.7, Color(0.1, 0.08, 0.12))
	else:
		Ink.line(self, head + Vector2(3.5, -1), head + Vector2(8, -1), Color(0.1, 0.08, 0.12), 1.4)
	match String(look.get("hat", "")):
		"captain":
			Ink.poly(self, PackedVector2Array([head + Vector2(-15, -6), head + Vector2(15, -6), head + Vector2(9, -19), head + Vector2(-9, -19)]), coat.darkened(0.35))
			Ink.line(self, head + Vector2(-15, -6), head + Vector2(16, -6), Color(0.9, 0.75, 0.35), 3.0)
		"cone":
			Ink.poly(self, PackedVector2Array([head + Vector2(-23, -3), head + Vector2(23, -3), head + Vector2(0, -21)]), Color(0.75, 0.62, 0.4))
	# The arm in front, with what they hold
	var wave := sin(_t * 2.2) * 2.0
	var hand := Vector2(17 + lean, -40 + wave)
	match String(look.get("item", "")):
		"stick":
			Ink.line(self, hand + Vector2(3, -14), Vector2(24, 0), Color(0.4, 0.28, 0.18), 4.0)
		"wood":
			Ink.line(self, hand, hand + Vector2(24, -26 + wave * 2.0), Color(0.66, 0.48, 0.3), 5.0)
		"bottle":
			Ink.disc(self, hand + Vector2(4, 1), 6.0, Color(0.45, 1.0, 0.6))
			Ink.rect(self, Rect2(hand + Vector2(2, -10), Vector2(4, 7)), Color(0.8, 0.9, 0.85))
		"wrench":
			Ink.line(self, hand, hand + Vector2(9, -20), Color(0.6, 0.64, 0.7), 4.0)
			Ink.disc(self, hand + Vector2(10, -21), 5.0, Color(0.6, 0.64, 0.7))
		"hammer":
			Ink.line(self, hand, hand + Vector2(8, -22), Color(0.42, 0.3, 0.2), 4.0)
			Ink.rect(self, Rect2(hand + Vector2(-2, -31), Vector2(22, 11)), Color(0.5, 0.53, 0.6))
		"scroll":
			Ink.rect(self, Rect2(hand + Vector2(-2, -10), Vector2(13, 17)), Color(0.93, 0.88, 0.74))
	Ink.line(self, Vector2(6 + lean, -60), hand, coat.lightened(0.08), 7.0)
	Ink.disc(self, hand, 4.0, skin)
	draw_set_transform(Vector2.ZERO)
