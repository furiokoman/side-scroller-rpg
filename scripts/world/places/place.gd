extends Node2D
## Base of the big places of a map (MapGen `places`): one per map, with its
## own art and its own rule. Collision comes from the map data, so every
## player of a co-op game stands on the same ground.

const MapObject := preload("res://scripts/world/objects/map_object.gd")

var place := {}
var ground := Color(0.3, 0.3, 0.3)
var edge := Color(0.6, 0.6, 0.6)
var x0 := 0.0
var x1 := 0.0
var y := 0.0
var _t := 0.0


func _ready() -> void:
	x0 = place.x0
	x1 = place.x1
	y = place.y
	_build()


## Fills the place: _layer() calls.
func _build() -> void:
	pass


## One layer of the picture, one mesh. Still layers are painted once; keep the
## returned node and call queue_redraw() on those that move.
func _layer(z: int, painter: Callable) -> Node2D:
	var n := Node2D.new()
	n.z_index = z
	n.draw.connect(func() -> void:
		var b := MeshBrush.new()
		painter.call(b)
		b.commit(n))
	add_child(n)
	return n


## Is the camera close?
func _awake() -> bool:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return true
	var x := cam.get_screen_center_position().x
	return x > x0 - 1000.0 and x < x1 + 1000.0


## The player here, null while dead or elsewhere.
func _me(margin := 0.0) -> Node2D:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p and p.is_alive() and p.global_position.x > x0 - margin and p.global_position.x < x1 + margin:
		return p
	return null


## Is a fight going on around the player here (or the boss)?
func _fight() -> bool:
	var d := get_tree().current_scene.get("director") as Node
	return d != null and d.fighting()


## Is any player of the game here?
func _anyone(margin := 0.0) -> bool:
	return (get_tree().get_nodes_in_group("player") + get_tree().get_nodes_in_group("remote_player")).any(func(p: Node2D) -> bool:
		return p.is_alive() and p.global_position.x > x0 - margin and p.global_position.x < x1 + margin and absf(p.global_position.y - y) < 700.0)


## Takes a share of the player's full life, never the last bit.
func _sting(p: Node, share: float) -> void:
	p.hp = maxf(1.0, p.hp - p.stats.max_hp * share)


## Fire, water or light that belongs to nothing solid.
static func _flame(b: MeshBrush, at: Vector2, w: float, h: float, c: Color, lean: float) -> void:
	b.draw_polygon(PackedVector2Array([at + Vector2(-w, 0), at + Vector2(w, 0), at + Vector2(lean, -h)]),
		PackedColorArray([c, c, Color(c, 0.0)]))
