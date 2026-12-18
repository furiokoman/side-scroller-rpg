extends Node2D
## Main scene: wires the level, player, camera, FX layer and UI together.

@onready var player: CharacterBody2D = $Player
@onready var camera: Camera2D = $Camera
@onready var fx: Node2D = $FX
@onready var hud: CanvasLayer = $HUD


func _ready() -> void:
	GameFeel.fx_root = fx
	GameFeel.camera = camera
	player.hit_landed.connect(_on_hit_landed)


func _on_hit_landed(_target: Node, damage: int, crit: bool) -> void:
	hud.register_hit(damage, crit)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		Engine.time_scale = 1.0
		get_tree().reload_current_scene()
