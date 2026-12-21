extends Node2D
## Main scene: wires level, player, stage director, camera, FX and UI, and
## runs the game state machine.

enum GameMode { MENU, PLAYING, SKILL_TREE, BOSS_WARNING, GAME_OVER, VICTORY }

@onready var player: CharacterBody2D = $Player
@onready var camera: Camera2D = $Camera
@onready var fx: Node2D = $FX
@onready var hud: CanvasLayer = $HUD
@onready var director: Node2D = $Director
@onready var tree: CanvasLayer = $SkillTree
@onready var touch: CanvasLayer = $TouchControls
@onready var menu: CanvasLayer = $Menu

const XpOrb := preload("res://scripts/fx/xp_orb.gd")

## HP restored after each cleared wave.
const WAVE_CLEAR_HEAL := 20

var mode := GameMode.PLAYING
var _mode_time := 0.0
var _mode_before_tree := GameMode.PLAYING
var _tree_closed_at := 0


func _ready() -> void:
	Engine.time_scale = 1.0
	GameFeel.fx_root = fx
	GameFeel.camera = camera
	hud.player = player
	director.player = player
	director.camera = camera
	camera.limit_right = int(EnemyData.layout(GameState.stage).length) + 40

	player.hit_landed.connect(_on_hit_landed)
	player.died.connect(_on_player_died)
	director.wave_started.connect(_on_wave_started)
	director.wave_cleared.connect(_on_wave_cleared)
	director.boss_warning.connect(_on_boss_warning)
	director.boss_spawned.connect(_on_boss_spawned)
	director.enemy_killed.connect(_on_enemy_killed)
	tree.closed.connect(_close_tree)
	GameState.build_changed.connect(func() -> void: player.refresh_stats())
	GameState.prof_up.connect(_on_prof_up)
	menu.tree_requested.connect(func() -> void:
		_set_paused(false)
		_open_tree())
	menu.start_pressed.connect(_on_start_pressed)
	menu.resume_pressed.connect(func() -> void: _set_paused(false))
	menu.restart_pressed.connect(func() -> void: _restart(false))
	menu.wipe_pressed.connect(func() -> void:
		GameState.reset()
		_restart(false))
	menu.pause_requested.connect(func() -> void: _set_paused(true))
	if GameState.show_title:
		_set_mode(GameMode.MENU)
		menu.open("title")
		get_tree().paused = true
		Music.play("title")
		return
	Music.play_stage(GameState.stage)
	player.skills.mode_started.connect(func(n: String) -> void: hud.banner(n, "Evolution aktiviert!"))

	hud.banner("STAGE %d" % GameState.stage, EnemyData.theme(GameState.stage).name + "  ·  Lauf nach rechts!")


func _process(delta: float) -> void:
	_mode_time += delta
	# Polled (not an event) so the touch "BAUM" button works too. Short guard
	# so the key that closed the tree doesn't reopen it in the same frame.
	if Input.is_action_just_pressed("skill_tree") and Time.get_ticks_msec() - _tree_closed_at > 300:
		_open_tree()


func _on_start_pressed() -> void:
	GameState.show_title = false
	menu.close()
	get_tree().paused = false
	_set_mode(GameMode.PLAYING)
	Music.play_stage(GameState.stage)
	Sfx.play("levelup", 1.0)
	hud.banner("STAGE %d" % GameState.stage, EnemyData.theme(GameState.stage).name + "  ·  Lauf nach rechts!")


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
	for a in ["move_left", "move_right", "attack", "jump", "dash", "ultimate", "switch_style", "skill_6", "skill_7"] + _skill_actions():
		Input.action_release(a)


func _set_mode(m: GameMode) -> void:
	mode = m
	_mode_time = 0.0


# ---------------------------------------------------------------------------
# Events
# ---------------------------------------------------------------------------

## Proficiency level up: popup + newly unlockable skills hint.
func _on_prof_up(id: String, new_level: int) -> void:
	if not is_instance_valid(player):
		return
	GameFeel.text_popup(player.global_position + Vector2(0, -135), "%s  Meisterung %d" % [SkillData.discipline_name(id), new_level], Color(0.6, 0.9, 1.0))
	Sfx.play("pick", 1.6)
	for u: Dictionary in SkillData.UPGRADES:
		var req: Dictionary = u.get("prof", {})
		if req.get(id, -1) == new_level and GameState.tier_open(u) and GameState.prof_ok(u) and GameState.rank(u.id) == 0:
			hud.banner("NEUER SKILL", "%s ist jetzt im Skillbaum" % u.name)
	if id == "flight":
		if new_level == SkillData.FLIGHT_LEVEL:
			hud.banner("FLIEGEN", "Sprung in der Luft halten = fliegen")
		elif new_level in SkillData.FLIGHT_AIR_JUMP_LEVELS:
			hud.banner("+1 LUFTSPRUNG", "Sprung & Flug Meisterung %d" % new_level)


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
	# Proficiency XP only saves on level-ups otherwise; don't lose a
	# wave's worth of training when the browser tab is closed.
	GameState.save_progress()


func _on_boss_warning() -> void:
	_set_mode(GameMode.BOSS_WARNING)
	hud.warning()
	Sfx.play("warning", 1.0)
	Music.play_boss(GameState.stage)
	GameFeel.shake(4.0)


func _on_boss_spawned(boss: Enemy) -> void:
	_set_mode(GameMode.PLAYING)
	hud.boss = boss
	hud.banner(boss.display_name.to_upper(), boss.title)
	boss.phase_changed.connect(func(_p: int) -> void: hud.banner("PHASE 2", "Er wird wütend!"))


func _on_boss_defeated() -> void:
	_set_mode(GameMode.VICTORY)
	hud.boss = null
	_vacuum_orbs()
	Music.stop(0.8)
	GameFeel.shake(16.0)
	# Dramatic slow motion
	Engine.time_scale = 0.3
	await get_tree().create_timer(1.0, true, false, true).timeout
	Engine.time_scale = 1.0
	Sfx.play("victory", 1.0)
	var sub := "Level %d  ·  %d Gegner besiegt" % [GameState.level, GameState.kills]
	if GameState.stage % GameState.CHECKPOINT_EVERY == 0 and GameState.stage >= GameState.best_stage:
		sub += "  ·  Neuer Checkpoint: Stage %d" % (GameState.stage + 1)
	hud.overlay("STAGE %d GESCHAFFT!" % GameState.stage, sub, [["next", "Nächste Stage" + _key("J"), Color(0.4, 1.0, 0.6)]])


func _on_player_died() -> void:
	_set_mode(GameMode.GAME_OVER)
	Music.stop(1.5)
	Sfx.play("gameover", 1.0)
	await get_tree().create_timer(0.8).timeout
	GameState.best_stage = maxi(GameState.best_stage, GameState.stage)
	var cp := GameState.checkpoint()
	var buttons := []
	if cp > 1:
		buttons.append(["checkpoint", "Ab Stage %d" % cp + _key("J"), Color(0.4, 1.0, 0.6)])
		buttons.append(["stage1", "Ab Stage 1" + _key("K"), Color(0.6, 0.8, 1.0)])
	else:
		buttons.append(["stage1", "Neuer Run" + _key("J"), Color(0.4, 1.0, 0.6)])
	hud.overlay("GAME OVER", "Stage %d  ·  %d Gegner  ·  Level %d und Skillbaum bleiben" % [GameState.stage, GameState.kills, GameState.level], buttons)


# ---------------------------------------------------------------------------
# XP & level-up
# ---------------------------------------------------------------------------

func _drop_xp(pos: Vector2, base_xp: int) -> void:
	# Later stages give more XP, so the tree keeps filling up.
	var total := int(round(base_xp * GameState.enemy_mult()))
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
	var pts_before := GameState.skill_points
	var gained := GameState.add_xp(amount)
	var new_pts := GameState.skill_points - pts_before
	if gained <= 0:
		return
	Sfx.play("levelup", 1.0)
	GameInput.vibrate(60)
	player.heal(10.0 * gained)
	var sub := "Skillbaum: Tab / B" if not DisplayServer.is_touchscreen_available() else "Skillbaum: Taste BAUM"
	if GameState.tree_complete():
		hud.banner("LEVEL %d" % GameState.level, "Meisterschaft +%d  ·  mehr Schaden und HP" % gained)
	else:
		hud.banner("LEVEL %d" % GameState.level, "+%d Skillpunkte  ·  %s" % [new_pts, sub])
	GameFeel.text_popup(player.global_position + Vector2(0, -120), "LEVEL UP!", Color(0.6, 1.0, 0.7))


func _skill_actions() -> Array:
	var out := []
	for b: Array in SkillData.SKILL_BUTTONS:
		out.append(b[0])
	return out


## Skill tree overlay (pauses the game). Allowed any time while playing.
func _open_tree() -> void:
	if mode not in [GameMode.PLAYING, GameMode.BOSS_WARNING] or get_tree().paused:
		return
	_mode_before_tree = mode
	_set_mode(GameMode.SKILL_TREE)
	touch.release_all()
	_release_actions()
	Engine.time_scale = 1.0
	get_tree().paused = true
	Sfx.play("pick", 1.2)
	tree.open()


func _close_tree() -> void:
	_tree_closed_at = Time.get_ticks_msec()
	Input.action_release("skill_tree")
	get_tree().paused = false
	_set_mode(_mode_before_tree)
	player.refresh_stats()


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
		_end_screen_input(event)


## Key hint for overlay buttons (keyboard only).
func _key(k: String) -> String:
	return "" if DisplayServer.is_touchscreen_available() else "  (%s)" % k


## Game over / stage clear: tap a button, or J (default) / K (stage 1).
func _end_screen_input(event: InputEvent) -> void:
	var tap := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		tap = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = event.position
	var choice := ""
	if tap.x >= 0.0:
		choice = hud.button_at(tap)
		if choice == "" and mode == GameMode.VICTORY:
			choice = "next"   # stage clear: tapping anywhere goes on
	elif event.is_action_pressed("attack") or event.is_action_pressed("jump"):
		choice = "next" if mode == GameMode.VICTORY else "checkpoint"
	elif event.is_action_pressed("skill_1") and mode == GameMode.GAME_OVER:
		choice = "stage1"
	match choice:
		"next":
			_restart(true)
		"checkpoint":
			_restart(false, GameState.checkpoint())
		"stage1":
			_restart(false, 1)


## next_stage = stage cleared. Otherwise a new run from `start_stage`
## (-1 = the latest checkpoint).
func _restart(next_stage: bool, start_stage := -1) -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	if next_stage:
		GameState.next_stage()
	else:
		GameState.new_run(GameState.checkpoint() if start_stage < 0 else start_stage)
	get_tree().reload_current_scene()
