extends Node2D
## The pictures of the landscape, far to near. Each follows the camera at its
## own speed (0 = fixed to the sky, 1 = part of the stage), that gives depth.
##   file, speed, game pixels per picture pixel, x and y of the upper left corner
const LAYERS: Array = preload("res://foto/art/layers.gd").LAYERS

var camera: Camera2D
var _nodes: Array[Node2D] = []


func _ready() -> void:
	for i in LAYERS.size():
		var l: Dictionary = LAYERS[i]
		var n := Node2D.new()
		n.z_index = int(l.z)
		var x := 0.0
		for f: String in l.files:
			var s := Sprite2D.new()
			s.texture = load("res://foto/art/" + f)
			s.centered = false
			s.scale = Vector2.ONE * float(l.scale)
			s.position.x = x
			x += s.texture.get_width() * float(l.scale)
			n.add_child(s)
		add_child(n)
		_nodes.append(n)
	RenderingServer.frame_pre_draw.connect(_follow)


func _follow() -> void:
	if not is_instance_valid(camera) or not camera.is_inside_tree():
		return
	var c := camera.get_screen_center_position()
	for i in LAYERS.size():
		var l: Dictionary = LAYERS[i]
		var s: float = l.speed
		_nodes[i].position = Vector2(float(l.x) * 1.0 + c.x * (1.0 - s), float(l.y) + (c.y + 100.0) * (1.0 - s))
