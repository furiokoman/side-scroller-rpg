extends "res://scripts/world/places/place.gd"
## A memory that can't hold still: while it is fought in, the structures jump
## back and forth between two days (`groups`). The old day shines through
## faintly, so one sees where the next step will be.

const EVERY := 8.0

var _k := -1
var _flash := 0.0
var _art: Node2D


func _build() -> void:
	_art = _layer(8, _paint)
	_start.call_deferred()


func _start() -> void:
	for id: int in place.groups:
		for g in get_tree().get_nodes_in_group("plats_%d" % id):
			g.ghost = 0.16
	_turn(0, true)


func _turn(k: int, quiet := false) -> void:
	if k == _k:
		return
	_k = k
	for i in 2:
		get_tree().call_group("plats_%d" % place.groups[i], "show_all", i == k, quiet)
	if not quiet:
		_flash = 1.0
		Sfx.play("dash", 0.5)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or not _awake():
		return
	MapClock.tick(delta)
	var d := get_tree().current_scene.get("director") as Node
	if d and d.in_arena() and _me() != null:
		_turn(int(MapClock.now() / EVERY) % 2)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.0)
		_art.queue_redraw()


func _paint(b: MeshBrush) -> void:
	if _flash <= 0.0:
		return
	var a := 0.3 * _flash if not Settings.reduce_flashes else 0.1 * _flash
	b.draw_rect(Rect2(x0, y - 900, x1 - x0, 1000), Color(0.95, 0.85, 0.65, a))
