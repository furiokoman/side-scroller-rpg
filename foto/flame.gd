extends Node2D
## A burning spot in the ruins with the light it throws.
## The pictures come from a small fluid simulation (tools/foto/fire.py).

const FIRE := preload("res://foto/art/fire.webp")
const GLOW := preload("res://foto/art/glow.png")
const PICTURES := 48
const SPEED := 24.0
var size := 60.0
var _t := randf() * 10.0
var _fire: Array[Sprite2D] = []
var _glow: Sprite2D


func _ready() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow = Sprite2D.new()
	_glow.texture = GLOW
	_glow.material = add
	_glow.position.y = -size * 0.4
	add_child(_glow)
	for i in 3:
		# One big flame between two small ones
		var s := Sprite2D.new()
		s.texture = FIRE
		s.hframes = 8
		s.vframes = 6
		s.material = add
		s.flip_h = i == 1
		var k: float = size * [2.0, 1.25, 1.1][i] / 112.0
		s.scale = Vector2(k, k)
		s.position = Vector2([0.0, -0.55, 0.6][i] * size, -80.0 * k)
		add_child(s)
		_fire.append(s)


func _process(delta: float) -> void:
	_t += delta
	for i in _fire.size():
		_fire[i].frame = int(_t * SPEED + i * 17) % PICTURES
	var k := 0.8 + 0.12 * sin(_t * 9.0) + 0.08 * sin(_t * 23.0 + 1.0)
	_glow.scale = Vector2.ONE * size * 5.5 / GLOW.get_width() * (0.95 + 0.05 * k)
	_glow.modulate = Color(0.85, 0.36, 0.1, 0.42 * k)
