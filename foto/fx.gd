extends Node2D
## Dust, sparks and ash of the photo test piece. Called through the group
## "foto_fx".

const PUFF := preload("res://foto/art/puff.png")
const GLOW := preload("res://foto/art/glow.png")


func _ready() -> void:
	add_to_group("foto_fx")
	z_index = 12


func _burst(at: Vector2, n: int, life: float, tex: Texture2D, add: bool) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = tex
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = n
	p.lifetime = life
	p.position = at
	p.local_coords = false
	if add:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = m
	p.finished.connect(p.queue_free)
	add_child(p)
	return p


static func _fade(c: Color, peak := 0.15) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, peak, 1.0])
	g.colors = PackedColorArray([Color(c, 0.0), c, Color(c, 0.0)])
	return g


func dust(at: Vector2, n: int) -> void:
	var p := _burst(at + Vector2(0, -5), n, 1.1, PUFF, false)
	p.direction = Vector2(0, -1)
	p.spread = 85.0
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 60.0
	p.gravity = Vector2(-8, -14)
	p.damping_min = 30.0
	p.damping_max = 60.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.34
	p.angle_max = 360.0
	p.color_ramp = _fade(Color(0.58, 0.49, 0.42, 0.42))


## A hit: hot sparks that fall, and a flash.
func sparks(at: Vector2, dir: float, tint: Color, size := 1.0) -> void:
	var p := _burst(at, int(16 * size), 0.45, GLOW, true)
	p.direction = Vector2(dir, -0.35)
	p.spread = 42.0
	p.initial_velocity_min = 120.0
	p.initial_velocity_max = 520.0
	p.gravity = Vector2(0, 900)
	p.damping_min = 100.0
	p.damping_max = 300.0
	p.scale_amount_min = 0.015
	p.scale_amount_max = 0.05
	p.color = tint
	p.color_ramp = _fade(Color(1.0, 0.75, 0.45), 0.02)
	var f := _burst(at, 1, 0.14, GLOW, true)
	f.scale_amount_min = 0.55 * size
	f.scale_amount_max = 0.7 * size
	f.gravity = Vector2.ZERO
	f.color = Color(tint, 0.7)
	f.color_ramp = _fade(Color(1, 1, 1, 0.9), 0.05)


## A body falls to ash.
func ash(at: Vector2) -> void:
	for add: bool in [false, true]:
		var p := _burst(at + Vector2(0, -10), 26 if add else 18, 2.2, GLOW if add else PUFF, add)
		p.explosiveness = 0.35
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(46, 7)
		p.direction = Vector2(0.3, -1)
		p.spread = 30.0
		p.initial_velocity_min = 14.0
		p.initial_velocity_max = 62.0
		p.gravity = Vector2(18, -22)
		p.angle_max = 360.0
		p.scale_amount_min = 0.012 if add else 0.1
		p.scale_amount_max = 0.03 if add else 0.26
		p.color_ramp = _fade(Color(1.0, 0.5, 0.18) if add else Color(0.2, 0.17, 0.16, 0.5))
