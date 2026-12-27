extends "res://scripts/world/places/place.gd"
## A stretch where the world stands on its head. Only the picture is turned
## (camera, backdrop) and up and down on the controls with it, so the fight
## itself stays the same.


func _process(_delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node2D
	if p == null:
		return
	var here := p.global_position.x > x0 and p.global_position.x < x1 and absf(p.global_position.y - y) < 1500.0
	if here == (MapGen.upside == self):
		return
	if here:
		MapGen.upside = self
	else:
		MapGen.upside = null
	Sfx.play("dash", 0.5)
	var main := get_tree().current_scene
	if main and main.get("hud") and main.hud.has_method("blink"):
		main.hud.blink()


func _exit_tree() -> void:
	if MapGen.upside == self:
		MapGen.upside = null
