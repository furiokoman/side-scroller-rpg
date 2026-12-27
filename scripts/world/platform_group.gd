extends Node2D
## Platforms that come and go together (MapGen `groups`): the structures on a
## slab that breaks, one of two worlds, the furniture of a hall that changes.
## Places switch them with show_all(); they are found by the tree group
## "plats_<id>".

var id := 0
var members: Array = []      # indices into the platforms of the map
var art: RegionArt
var on := true

var _body: StaticBody2D
var _goal := 1.0
var _layers: Array[Node2D] = []
## Drawn faintly while it is away (another world shining through).
var ghost := 0.0


func _ready() -> void:
	add_to_group("plats_%d" % id)
	_body = StaticBody2D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	for i: int in members:
		var r: Rect2 = art.platforms[i]
		var s := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = r.size
		s.shape = box
		s.position = r.get_center()
		s.one_way_collision = true
		_body.add_child(s)
	add_child(_body)
	for front in [false, true]:
		var n := Node2D.new()
		n.z_index = -1 if front else -2
		n.draw.connect(func() -> void:
			var b := MeshBrush.new()
			art.draw_group(b, members, front)
			b.commit(n))
		add_child(n)
		_layers.append(n)


func show_all(now: bool, at_once := false) -> void:
	if on == now and not at_once:
		return
	on = now
	_goal = 1.0 if now else ghost
	for s: CollisionShape2D in _body.get_children():
		s.set_deferred("disabled", not now)
	if now:
		MapGen.hidden.erase(id)
	else:
		MapGen.hidden[id] = true
	if at_once:
		modulate.a = _goal
		visible = _goal > 0.0


func _process(delta: float) -> void:
	if modulate.a == _goal:
		return
	modulate.a = move_toward(modulate.a, _goal, delta * 3.0)
	visible = modulate.a > 0.0
