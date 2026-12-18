extends Node2D
## Main scene: wires level, player, stage director, camera, FX and UI, and
## runs the game state machine.

enum GameMode { MENU, PLAYING, LEVEL_UP, BOSS_WARNING, GAME_OVER, VICTORY }

@onready var player: CharacterBody2D = $Player
@onready var camera: Camera2D = $Camera
@onready var fx: Node2D = $FX
@onready var hud: CanvasLayer = $HUD
@onready var director: Node2D = $Director
@onready var level_up: CanvasLayer = $LevelUp
@onready var touch: CanvasLayer = $TouchControls
@onready var menu: CanvasLayer = $Menu

const XpOrb := preload("res://scripts/fx/xp_orb.gd")

## HP restored after each cleared wave.
const WAVE_CLEAR_HEAL := 20

var mode := GameMode.PLAYING
var _mode_time := 0.0
var _mode_before_level_up := GameMode.PLAYING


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
	level_up.card_chosen.connect(_on_card_chosen)
	menu.start_pressed.connect(_on_start_pressed)
	menu.resume_pressed.connect(func() -> void: _set_paused(false))
	menu.restart_pressed.connect(func() -> void: _restart(false))
	menu.pause_requested.connect(func() -> void: _set_paused(true))
	if GameState.show_title:
		_set_mode(GameMode.MENU)
		menu.open("title")
		get_tree().paused = true
		return
	player.skills.mode_started.connect(func(n: String) -> void: hud.banner(n, "Evolution aktiviert!"))

	hud.banner("STAGE %d" % GameState.stage, "Lauf nach rechts!")
	if GameState.pending_levels > 0:
		# Level-ups earned at the end of the last stage.
		await get_tree().create_timer(0.5).timeout
		_open_level_up()


func _process(delta: float) -> void:
	_mode_time += delta


func _on_start_pressed() -> void:
	GameState.show_title = false
	menu.close()
	get_tree().paused = false
	_set_mode(GameMode.PLAYING)
	Sfx.play("levelup", 1.0)
	hud.banner("STAGE %d" % GameState.stage, "Lauf nach rechts!")


## Pause menu (Esc / P / II button). Only while actually playing.
func _set_paused(on: bool) -> void:
	if on:
		if mode not in [GameMode.PLAYING, GameMode.BOSS_WARNING] or get_tree().paused:
			return
		touch.release_all()
		_release_actions()
		Engine.time_scale = 1.0
		get_tree().paused = true
		menu.open("pause")
		Sfx.play("pick", 1.0)
	else:
		if menu.screen != "pause":
			return
		menu.close()
		get_tree().paused = false


func _release_actions() -> void:
	for a in ["move_left", "move_right", "attack", "jump", "dash", "special_1", "special_2", "ultimate"]:
		Input.action_release(a)


func _set_mode(m: GameMode) -> void:
	mode = m
	_mode_time = 0.0


# ---------------------------------------------------------------------------
# Events
# ---------------------------------------------------------------------------

func _on_hit_landed(_target: Node, damage: int, crit: bool) -> void:
	hud.register_hit(damage, crit)


func _on_enemy_killed(e: Enemy) -> void:
	GameState.kills += 1
	Sfx.play("enemy_die")
	player.add_overdrive(player.stats.overdrive_per_kill)
	_drop_xp(e.global_position + Vector2(0, -40), int(e.data.xp))
	if e.type_key == "boss":
		_on_boss_defeated()


func _on_wave_started(index: int, total: int) -> void:
	hud.banner("WELLE %d / %d" % [index, total], "")


func _on_wave_cleared(_index: int) -> void:
	_vacuum_orbs()
	player.heal(WAVE_CLEAR_HEAL)
	hud.banner("GESCHAFFT", "+%d HP  ·  Weiter nach rechts →" % WAVE_CLEAR_HEAL)


func _on_boss_warning() -> void:
	_set_mode(GameMode.BOSS_WARNING)
	hud.warning()
	Sfx.play("warning", 1.0)
	GameFeel.shake(4.0)


func _on_boss_spawned(boss: Enemy) -> void:
	_set_mode(GameMode.PLAYING)
	hud.boss = boss
	boss.phase_changed.connect(func(_p: int) -> void: hud.banner("PHASE 2", "Er wird wütend!"))


func _on_boss_defeated() -> void:
	_set_mode(GameMode.VICTORY)
	hud.boss = null
	_vacuum_orbs()
	GameFeel.shake(16.0)
	# Dramatic slow motion
	Engine.time_scale = 0.3
	await get_tree().create_timer(1.0, true, false, true).timeout
	Engine.time_scale = 1.0
	Sfx.play("victory", 1.0)
	hud.overlay("STAGE %d GESCHAFFT!" % GameState.stage, "Level %d  ·  %d Gegner besiegt  ·  Tippen oder J: nächste Stage" % [GameState.level, GameState.kills])


func _on_player_died() -> void:
	_set_mode(GameMode.GAME_OVER)
	Sfx.play("gameover", 1.0)
	await get_tree().create_timer(0.8).timeout
	hud.overlay("GAME OVER", "Stage %d  ·  Level %d  ·  %d Gegner  ·  Tippen oder J: nochmal" % [GameState.stage, GameState.level, GameState.kills])


# ---------------------------------------------------------------------------
# XP & level-up
# ---------------------------------------------------------------------------

func _drop_xp(pos: Vector2, total: int) -> void:
	var count := clampi(total / 3, 1, 6)
	for i in count:
		var orb := XpOrb.new()
		orb.amount = total / count + (1 if i < total % count else 0)
		orb.position = pos
		orb.collected.connect(_on_xp_collected)
		fx.add_child(orb)


## Pulls every orb on the field to the player (after a wave / the boss).
func _vacuum_orbs() -> void:
	for orb in fx.get_children():
		if orb.has_signal("collected"):
			orb.pull()


func _on_xp_collected(amount: int) -> void:
	Sfx.play("orb")
	GameState.pending_levels += GameState.add_xp(amount)
	if GameState.pending_levels > 0 and mode in [GameMode.PLAYING, GameMode.BOSS_WARNING]:
		_open_level_up()


func _open_level_up() -> void:
	_mode_before_level_up = mode
	_set_mode(GameMode.LEVEL_UP)
	touch.release_all()
	_release_actions()
	Engine.time_scale = 1.0
	get_tree().paused = true
	Sfx.play("levelup", 1.0)
	GameInput.vibrate(60)
	level_up.show_cards(GameState.roll_cards())


func _on_card_chosen(card: Dictionary) -> void:
	Sfx.play("pick", 1.0)
	GameState.apply_card(card)
	if card.kind == "heal":
		player.heal(40.0)
	player.refresh_stats()
	GameFeel.text_popup(player.global_position + Vector2(0, -120), card.name, Color(1.0, 0.9, 0.5))
	GameState.pending_levels -= 1
	if GameState.pending_levels > 0:
		level_up.show_cards(GameState.roll_cards())
		return
	get_tree().paused = false
	_set_mode(_mode_before_level_up)


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_set_paused(true)
		return
	if event.is_action_pressed("mute"):
		Sfx.toggle_mute()
		return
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
	get_tree().paused = false
	if next_stage:
		GameState.stage += 1
	else:
		GameState.reset()
	get_tree().reload_current_scene()
