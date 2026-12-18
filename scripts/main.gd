extends Node2D
## Main scene: wires level, player, stage director, camera, FX and UI, and
## runs the game state machine.

enum GameMode { MENU, PLAYING, LEVEL_UP, BOSS_WARNING, GAME_OVER, VICTORY }

@onready var player: CharacterBody2D = $Player
@onready var camera: Camera2D = $Camera
@onready var fx: Node2D = $FX
@onready var hud: CanvasLayer = $HUD
@onready var director: Node2D = $Director

## HP restored after each cleared wave.
const WAVE_CLEAR_HEAL := 20

var mode := GameMode.PLAYING
var _mode_time := 0.0


func _ready() -> void:
	Engine.time_scale = 1.0
	GameFeel.fx_root = fx
	GameFeel.camera = camera
	hud.player = player
	director.player = player
	director.camera = camera

	player.hit_landed.connect(_on_hit_landed)
	player.died.connect(_on_player_died)
	director.wave_started.connect(_on_wave_started)
	director.wave_cleared.connect(_on_wave_cleared)
	director.boss_warning.connect(_on_boss_warning)
	director.boss_spawned.connect(_on_boss_spawned)
	director.enemy_killed.connect(_on_enemy_killed)

	hud.banner("STAGE %d" % GameState.stage, "Lauf nach rechts!")


func _process(delta: float) -> void:
	_mode_time += delta


func _set_mode(m: GameMode) -> void:
	mode = m
	_mode_time = 0.0


# ---------------------------------------------------------------------------
# Events
# ---------------------------------------------------------------------------

func _on_hit_landed(_target: Node, damage: int, crit: bool) -> void:
	hud.register_hit(damage, crit)


func _on_enemy_killed(e: Enemy) -> void:
	player.add_overdrive(player.stats.overdrive_per_kill)
	if e.type_key == "boss":
		_on_boss_defeated()


func _on_wave_started(index: int, total: int) -> void:
	hud.banner("WELLE %d / %d" % [index, total], "")


func _on_wave_cleared(_index: int) -> void:
	player.heal(WAVE_CLEAR_HEAL)
	hud.banner("GESCHAFFT", "+%d HP  ·  Weiter nach rechts →" % WAVE_CLEAR_HEAL)


func _on_boss_warning() -> void:
	_set_mode(GameMode.BOSS_WARNING)
	hud.warning()
	GameFeel.shake(4.0)


func _on_boss_spawned(boss: Enemy) -> void:
	_set_mode(GameMode.PLAYING)
	hud.boss = boss
	boss.phase_changed.connect(func(_p: int) -> void: hud.banner("PHASE 2", "Er wird wütend!"))


func _on_boss_defeated() -> void:
	_set_mode(GameMode.VICTORY)
	hud.boss = null
	GameFeel.shake(16.0)
	# Dramatic slow motion
	Engine.time_scale = 0.3
	await get_tree().create_timer(1.0, true, false, true).timeout
	Engine.time_scale = 1.0
	hud.overlay("STAGE %d GESCHAFFT!" % GameState.stage, "Tippen oder J: nächste Stage (stärkere Gegner)")


func _on_player_died() -> void:
	_set_mode(GameMode.GAME_OVER)
	await get_tree().create_timer(0.8).timeout
	hud.overlay("GAME OVER", "Stage %d  ·  Tippen oder J: nochmal" % GameState.stage)


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		_restart(false)
		return
	if mode in [GameMode.GAME_OVER, GameMode.VICTORY] and _mode_time > 1.5:
		var confirm: bool = event.is_action_pressed("attack") or event.is_action_pressed("jump") \
			or (event is InputEventScreenTouch and event.pressed)
		if confirm:
			_restart(mode == GameMode.VICTORY)


func _restart(next_stage: bool) -> void:
	Engine.time_scale = 1.0
	if next_stage:
		GameState.stage += 1
	else:
		GameState.reset()
	get_tree().reload_current_scene()
