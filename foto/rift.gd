extends Node2D
## The look of a Leerenschnitt, hangs on the projectile of the real game.

const SHADER := preload("res://foto/rift.gdshader")
const NOISE := preload("res://foto/art/noise.png")
const GLOW := preload("res://foto/art/glow.png")
var shot: Node2D
var _mat := ShaderMaterial.new()
var _light := Sprite2D.new()


func _ready() -> void:
	_mat.shader = SHADER
	_mat.set_shader_parameter("noise", NOISE)
	_mat.set_shader_parameter("seed", randf())
	_mat.set_shader_parameter("dir", 1.0)
	material = _mat
	# Light it throws on the ground and the ruins
	_light.texture = GLOW
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = m
	_light.modulate = Color(0.36, 0.2, 0.85, 0.75)
	_light.z_index = -1
	add_child(_light)
	rotation = shot.velocity.angle()


func _process(_d: float) -> void:
	var left: float = clampf((shot.lifetime - shot._t) / 0.18, 0.0, 1.0)
	_mat.set_shader_parameter("fade", left)
	var h: float = MasteryData.GETSUGA_BASE_HALF_HEIGHT * shot.size_scale
	_light.scale = Vector2.ONE * h * 6.5 / GLOW.get_width()
	_light.modulate.a = 0.75 * left
	queue_redraw()


func _draw() -> void:
	var h: float = MasteryData.GETSUGA_BASE_HALF_HEIGHT * shot.size_scale * 1.35
	draw_texture_rect(NOISE, Rect2(-h * 1.15, -h, h * 2.3, h * 2.0), false)
