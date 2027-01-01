extends Node2D
## What moves in the air: drifting smoke, glowing embers, the flicker of the
## fires, and the darkening towards the edge of the picture.

const PUFF := preload("res://foto/art/puff.png")
const GLOW := preload("res://foto/art/glow.png")
const FLAME := preload("res://foto/flame.gd")
const FIRES: Array = preload("res://foto/art/layers.gd").FIRES

var camera: Camera2D
var _follow: Array[Node2D] = []


func _ready() -> void:
	z_index = 15
	for i in 2:
		# Smoke: behind the figures and in front of them
		var s := CPUParticles2D.new()
		s.texture = PUFF
		s.amount = 16 if i == 0 else 7
		s.lifetime = 16.0
		s.preprocess = 16.0
		s.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		s.emission_rect_extents = Vector2(820, 90)
		s.direction = Vector2(-1, -0.1)
		s.spread = 12.0
		s.gravity = Vector2.ZERO
		s.initial_velocity_min = 10.0
		s.initial_velocity_max = 26.0
		s.angle_max = 360.0
		s.angular_velocity_min = -5.0
		s.angular_velocity_max = 5.0
		s.scale_amount_min = 1.1
		s.scale_amount_max = 2.3
		s.local_coords = false
		s.color_ramp = _ramp(Color(0.66, 0.53, 0.44, 0.15 if i == 0 else 0.07))
		s.z_index = -14 if i == 0 else 4
		add_child(s)
		_follow.append(s)
	var e := CPUParticles2D.new()
	e.texture = GLOW
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	e.material = m
	e.amount = 46
	e.lifetime = 7.0
	e.preprocess = 7.0
	e.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	e.emission_rect_extents = Vector2(620, 150)
	e.direction = Vector2(-0.7, -0.6)
	e.spread = 50.0
	e.gravity = Vector2(-6, -7)
	e.initial_velocity_min = 8.0
	e.initial_velocity_max = 46.0
	e.scale_amount_min = 0.008
	e.scale_amount_max = 0.026
	e.local_coords = false
	e.color_ramp = _ramp(Color(1.0, 0.48, 0.14, 1.0))
	add_child(e)
	_follow.append(e)
	for f: Array in FIRES:
		var fl: Node2D = FLAME.new()
		fl.position = Vector2(f[0], f[1])
		fl.size = f[2]
		fl.z_index = -15 - 6
		add_child(fl)
	var top := CanvasLayer.new()
	top.layer = 1
	var v := TextureRect.new()
	v.texture = preload("res://foto/art/vignette.png")
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.stretch_mode = TextureRect.STRETCH_SCALE
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(v)
	add_child(top)


static func _ramp(c: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	g.colors = PackedColorArray([Color(c, 0.0), c, c, Color(c, 0.0)])
	return g


func _process(_d: float) -> void:
	var c := camera.get_screen_center_position()
	for n in _follow:
		n.position = Vector2(c.x + 60.0, -60.0)
