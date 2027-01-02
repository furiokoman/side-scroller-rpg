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
const Coop := preload("res://scripts/net/coop.gd")
const VersusMatch := preload("res://scripts/versus/match.gd")
const Ending := preload("res://scripts/ui/ending.gd")
const Tutorial := preload("res://scripts/ui/tutorial.gd")
const Prologue := preload("res://scripts/world/prologue.gd")
const Village := preload("res://scripts/world/village.gd")
const RescueOwl := preload("res://scripts/world/rescue_owl.gd")

## Co-op: seconds until a fallen player comes back next to the partner.
const COOP_WIPE_DELAY := 2.5   # all players down: pause before the stage restarts

## HP restored after each beaten group of enemies.
const WAVE_CLEAR_HEAL := 20

var mode := GameMode.PLAYING
var _mode_time := 0.0
var _mode_before_tree := GameMode.PLAYING
var _tree_closed_at := 0
var coop: Node   # scripts/net/coop.gd
var ending: CanvasLayer   # scripts/ui/ending.gd
var _ending_due := false   # last boss just fell, the ending is about to open
var tutorial: CanvasLayer   # scripts/ui/tutorial.gd
var prologue: Node2D   # scripts/world/prologue.gd, null outside of it
var village: Node2D   # scripts/world/village.gd, null outside of it
var _pick_stage := 1      # game over: stage the next run starts at
var _game_over_title := "GAME OVER"
var _daily_end: Array = []   # daily stage over: [choice of the confirm button, the other one]
var _after_difficulty := Callable()   # what the chosen difficulty was asked for
var _coop_down := false   # knocked out in co-op, waiting for a group to be beaten
var _wiping := false


func _enter_tree() -> void:
	FotoWorld.begin()
	FotoBank.prepare([])


func _ready() -> void:
	Engine.time_scale = 1.0
	GameFeel.fx_root = fx
	GameFeel.camera = camera
	hud.player = player
	hud.director = director
	director.player = player
	director.camera = camera
	var lay: Dictionary = StageData.layout(GameState.stage)
	camera.limit_right = int(lay.length) + 40
	# Players start on the map's first piece of ground, at its height.
	player.global_position = Vector2(lay.start)
	camera.global_position = player.global_position

	if not VersusData.on():
		Challenges.begin_stage(player, director)
		player.died.connect(_on_player_died)
	player.hit_landed.connect(_on_hit_landed)
	director.group_met.connect(_on_group_met)
	director.group_beaten.connect(_on_group_beaten)
	director.boss_warning.connect(_on_boss_warning)
	director.boss_spawned.connect(_on_boss_spawned)
	director.enemy_killed.connect(_on_enemy_killed)
	tree.closed.connect(_close_tree)
	GameState.build_changed.connect(func() -> void: player.refresh_stats())
	GameState.prof_up.connect(_on_prof_up)
	GameState.skill_learned.connect(_on_skill_learned)
	coop = VersusMatch.new() if VersusData.on() else Coop.new()
	coop.name = "Coop"
	coop.main = self
	add_child(coop)
	director.enemy_killed.connect(coop.on_enemy_killed)
	tutorial = Tutorial.new()
	tutorial.name = "Tutorial"
	tutorial.main = self
	add_child(tutorial)
	menu.tutorial_pressed.connect(func() -> void:
		tutorial.toggle()
		_set_paused(false))
	ending = Ending.new()
	ending.name = "Ending"
	add_child(ending)
	ending.finished.connect(_on_ending_finished)
	menu.ending_requested.connect(func() -> void: ending.open(true))
	menu.prologue_requested.connect(_start_prologue)
	menu.coop_host_pressed.connect(func() -> void: Net.host())
	menu.coop_leave_pressed.connect(func() -> void:
		Net.leave()
		restart_stage_solo())
	menu.versus_leave_pressed.connect(func() -> void:
		Versus.leave()
		Versus.end())
	menu.versus_end_pressed.connect(func() -> void: coop.stop())
	Net.partner_changed.connect(_on_partner_for_menu)
	Net.message.connect(_on_message_for_menu)
	menu.tree_requested.connect(func() -> void:
		_set_paused(false)
		_open_tree())
	menu.start_pressed.connect(_on_start_pressed)
	# Behind a menu the HUD, story card and touch buttons would only make it
	# hard to read.
	menu.screen_changed.connect(func(which: String) -> void:
		hud.visible = which == ""
		touch.set_shown(which == "")
		if village:
			village.show_prompt(which == ""))
	menu.resume_pressed.connect(func() -> void: _set_paused(false))
	menu.restart_pressed.connect(func() -> void:
		# Pause menu "Neuer Run": same stage picker as after a death.
		# (Not in co-op: the host's stage is everyone's stage.)
		if Net.is_coop():
			return
		if StageData.prologue:
			_finish_prologue(false)
			return
		if StageData.village:
			_leave_village()
			return
		if Challenges.daily_running():
			_leave_daily()
			return
		menu.close()
		_freeze_world(false)
		player.invulnerable = true
		player.process_mode = Node.PROCESS_MODE_DISABLED
		_set_mode(GameMode.GAME_OVER)
		_mode_time = 1.5
		_pick_stage = GameState.stage
		_game_over_title = "NEUER RUN"
		_show_game_over())
	menu.title_pressed.connect(func() -> void:
		if Net.in_room():
			Net.leave()
		Challenges.stop_daily()
		GameState.stop_prologue()   # (and the village) the story stage is the one to save
		GameState.save_progress()
		_to_title())
	menu.wipe_pressed.connect(func() -> void:
		GameState.reset()
		_to_title())
	menu.slot_chosen.connect(func(slot: int) -> void:
		GameState.use_slot(slot)
		GameState.ask_difficulty = GameState.difficulty == ""
		_to_title())
	menu.difficulty_chosen.connect(func(id: String) -> void:
		GameState.set_difficulty(id)
		_after_difficulty.call())
	menu.daily_pressed.connect(func() -> void: _with_difficulty(_start_daily))
	menu.stage_pressed.connect(func(stage: int) -> void:
		_with_difficulty(func() -> void:
			Challenges.stop_daily()
			GameState.stop_village()
			GameState.show_title = false
			if GameState.prologue_due():
				_start_prologue()   # the story begins with it
			else:
				_restart(false, stage)))
	menu.village_pressed.connect(_enter_village)
	menu.village_changed.connect(func() -> void:
		player.refresh_stats()
		if village:
			village.refresh())
	menu.quick_restart_pressed.connect(func() -> void: _restart(false))
	menu.save_replaced.connect(_on_save_replaced)
	Gamepad.ui = self
	menu.pause_requested.connect(func() -> void: _set_paused(true))
	if GameState.show_title:
		_set_mode(GameMode.MENU)
		get_tree().paused = true
		Music.play("title")
		if Versus.open:
			menu.open("versus")
		elif Net.url_room != "" and not Net.in_room() and not Demo.on():
			# Opened through a friend's invite link: join their room.
			if Net.url_versus:
				Versus.enter()
			menu.open("versus" if Net.url_versus else "coop")
			Net.join(Net.url_room)
		else:
			menu.open("title")
			if GameState.ask_difficulty:
				_on_start_pressed()
		GameState.ask_difficulty = false
		return
	if not StageData.prologue:
		GameState.learn_all()
	if StageData.village:
		Music.play("title")
	else:
		Music.play_stage(GameState.stage)
	player.skills.mode_started.connect(func(n: String) -> void: hud.banner(n, "Evolution aktiviert!"))
	if VersusData.on():
		return   # match.gd takes it from here
	if StageData.prologue:
		prologue = Prologue.new()
		prologue.main = self
		prologue.finished.connect(_finish_prologue.bind(true))
		add_child(prologue)
		return
	if StageData.village:
		village = Village.new()
		village.main = self
		village.talk.connect(_on_village_talk)
		village.leave.connect(_leave_village)
		add_child(village)
		hud.banner("ASCHEHEIM", VillageData.arrival(), 4.0)
		return
	_story_intro()


func _process(delta: float) -> void:
	_mode_time += delta
	if mode in [GameMode.PLAYING, GameMode.BOSS_WARNING]:
		GameState.stats.time += delta
	# Polled (not an event) so the touch "BAUM" button works too. Short guard
	# so the key that closed the tree doesn't reopen it in the same frame.
	if not VersusData.on() and Input.is_action_just_pressed("skill_tree") and Time.get_ticks_msec() - _tree_closed_at > 300:
		_open_tree()
	hud.tree_news = tree.news != ""
	touch.tree_news = hud.tree_news


## Runs `then`, but asks for the difficulty first if this save has none yet.
## Guests play the host's difficulty; they are asked when they start alone.
func _with_difficulty(then: Callable) -> void:
	if GameState.difficulty != "" or Net.is_guest():
		then.call()
		return
	_after_difficulty = then
	menu.open("difficulty")


## Another save (or none): back to the title screen.
func _to_title() -> void:
	GameState.stop_prologue()
	GameState.show_title = true
	_reload()


func _on_start_pressed() -> void:
	_with_difficulty(_start_game)


func _start_game() -> void:
	GameState.show_title = false
	if GameState.prologue_due() and not Net.in_room():
		_start_prologue()
		return
	GameState.learn_all()
	menu.close()
	get_tree().paused = false
	_set_mode(GameMode.PLAYING)
	Music.play_stage(GameState.stage)
	Sfx.play("levelup", 1.0)
	_story_intro()


## The prologue has its own map: everything starts over on it.
func _start_prologue() -> void:
	GameState.start_prologue()
	_reload()


func _finish_prologue(played: bool) -> void:
	GameState.finish_prologue(played)
	_reload()


## Off to the village: after a stage, after a fall or from the world map.
func _enter_village() -> void:
	if Net.in_room() or StageData.village or GameState.prologue_due() or _ending_due:
		return
	if mode == GameMode.GAME_OVER:
		GameState.new_run(_pick_stage)
	elif mode == GameMode.VICTORY and not Demo.is_last_stage(GameState.stage):
		GameState.next_stage()
	GameState.show_title = false
	GameState.learn_all()
	GameState.start_village()
	_reload()


## ... and on to the stage of the story.
func _leave_village() -> void:
	GameState.stop_village()
	GameState.save_progress()
	_reload()


func _on_village_talk(who: Dictionary) -> void:
	if mode != GameMode.PLAYING or get_tree().paused or menu.screen != "":
		return
	touch.release_all()
	_release_actions()
	_freeze_world(true)
	menu.open_village(who)
	Sfx.play("pick", 1.1)


## A full-screen scene of the story covers the game: nothing to play or press.
func hide_for_scene() -> void:
	touch.release_all()
	_release_actions()
	hud.visible = false
	touch.set_shown(false)
	menu.overlay_open = true
	player.process_mode = Node.PROCESS_MODE_DISABLED


## Chapter card at the start of a stage (same for everyone in co-op).
func _story_intro() -> void:
	if Challenges.daily_running():
		var d: Dictionary = StageData.daily
		var rules := []
		for rule: Dictionary in [ChallengeData.HARD[d.hard], ChallengeData.TWIST[d.twist]]:
			rules.append("%s: %s" % [Lang.t(rule.name), Lang.t(rule.desc)])
		if SealData.hint_line() != "":
			rules.append(Lang.t(SealData.hint_line()))
		hud.story(Lang.t("Tagesstage %s  ·  %s") % [ChallengeData.day_text(d.day), Lang.t(StageData.theme(GameState.stage).name)], rules + [director.start_text()], 9.0)
		return
	var hint := [] if SealData.hint_line() == "" else [Lang.t(SealData.hint_line())]
	hud.story(StageData.chapter_title(GameState.stage), StageData.story_intro(GameState.stage) + hint + [Lang.t(director.start_text())], 9.0)


## Erinnerungssplitter from a Leerenkristall. Only the player who took the
## crystal sees it (crystals are per player). Nothing if all are found.
func show_memory() -> void:
	var m := GameState.find_memory()
	if m.is_empty():
		return
	var list := StoryData.memory_list(m[0])
	var lines := [String(list[m[1]][1])]
	if GameState.memories.size() == 1:
		lines.append("Nachzulesen im Pausenmenü unter Fortschritt")
	hud.story("%s %d / %d  ·  %s" % [Lang.t("Erinnerungssplitter"), m[1] + 1, list.size(), Lang.t(list[m[1]][0])], lines, 7.0)


## Pause menu (Esc / II button). Only while actually playing.
func _set_paused(on: bool) -> void:
	if on:
		if prologue != null and prologue.night != null:
			return
		if mode not in [GameMode.PLAYING, GameMode.BOSS_WARNING] or get_tree().paused or menu.screen != "":
			return
		touch.release_all()
		_release_actions()
		Engine.time_scale = 1.0
		_freeze_world(true)
		menu.open("pause")
		Sfx.play("pick", 1.0)
	else:
		if menu.screen not in ["pause", "controls", "achievements", "coop", "challenges", "chronicle", "save", "confirm_run", "confirm_title", "progress", "options", "slots", "versus", "village"]:
			return
		menu.close()
		_freeze_world(false)
		if village:
			village.resume()


func _release_actions() -> void:
	for a in ["move_left", "move_right", "attack", "jump", "dash", "guard", "ultimate", "switch_style"] + _skill_actions():
		Input.action_release(a)
	Gamepad.release_all()


func _set_mode(m: GameMode) -> void:
	mode = m
	_mode_time = 0.0


# ---------------------------------------------------------------------------
# Events
# ---------------------------------------------------------------------------

## Mastery level up: popup, and a banner for everything it unlocks.
func _on_prof_up(id: String, new_level: int) -> void:
	if not is_instance_valid(player):
		return
	GameFeel.text_popup(player.global_position + Vector2(0, -135), Lang.t("%s  Meisterung %d") % [MasteryData.discipline_name(id, new_level), new_level], Color(0.6, 0.9, 1.0))
	Sfx.play("pick", 1.6)
	player.refresh_stats()
	var from := Lang.t("%s Stufe %d: %s")
	for i in MasteryData.PERKS[id].size():
		var m: Dictionary = MasteryData.PERKS[id][i]
		if m.has("element") and new_level > int(m.lvl) and new_level in MasteryData.element_levels(int(m.lvl)):
			hud.banner(Lang.t(m.name).to_upper(), Lang.t("Stufe %d von 3") % GameState.ras_element_rank(m.element), 4.0)
			tree.announce(tree.perk_id(id, i))
		if int(m.lvl) != new_level:
			continue
		var text: String = m.desc
		if id == "flight" and new_level == MasteryData.FLIGHT_LEVEL:
			text = "Neue Tasten links: ↑ / ↓" if GameInput.touch_ui() else Lang.t("%s = hoch, %s = runter") % [SkillData.key_label("fly_up"), SkillData.key_label("fly_down")]
		if m.has("evo") and GameState.evolution != m.evo:
			text = Lang.t("Neue Evolution, wähle sie im Skilltree")
		hud.banner(Lang.t(m.name).to_upper(), from % [MasteryData.discipline_name(id, new_level), new_level, Lang.t(text)], 4.0)
		tree.announce(tree.perk_id(id, i))
	for i in WeaveData.CROSSINGS.size():
		var c: Array = WeaveData.CROSSINGS[i]
		var needs := {WeaveData.STRANDS[c[0]]: int(c[2]), WeaveData.STRANDS[c[1]]: int(c[3])}
		if needs.get(id, -1) == new_level and GameState.crossing_open(i):
			_announce_crossing(i)


## A crossing of the Skilltree has opened.
func _announce_crossing(i: int) -> void:
	var c: Array = WeaveData.CROSSINGS[i]
	hud.banner(Lang.t(c[5]).to_upper(), "Neue Fusion, lege sie im Skilltree auf eine Taste" if WeaveData.is_fusion(i) else c[6], 4.0)
	tree.announce("cross:%d" % i)


## A base skill was learned.
func _on_skill_learned(id: String) -> void:
	if not is_instance_valid(player):
		return
	for b: Array in SkillData.SKILL_BUTTONS:
		if b[1] == id:
			hud.banner(Lang.t(SkillData.SKILLS[id].name).to_upper(), Lang.t("Neuer Skill, %s") % (Lang.t("neue Taste rechts") if GameInput.touch_ui() else Lang.t("Taste %s") % SkillData.key_label(b[0])), 4.0)
	Sfx.play("levelup", 0.9)
	tree.announce("base:" + id)


func _on_hit_landed(_target: Node, damage: int, crit: bool) -> void:
	hud.register_hit(damage, crit)
	if StageData.peaceful() or VersusData.on():
		return   # straw puppets make no records
	GameState.stats.combo = maxi(GameState.stats.combo, hud.hits())
	Achievements.best("combo", hud.hits())


func _on_enemy_killed(e: Enemy) -> void:
	GameState.kills += 1
	GameState.stats.kills += 1
	Achievements.add("kills")
	Sfx.play("enemy_die")
	player.add_overdrive(player.stats.overdrive_per_kill)
	player.skills.on_kill(e.global_position)
	if int(e.data.xp) > 0:
		_drop_xp(e.global_position + Vector2(0, -40), int(e.data.xp))
		if Economy.counts():
			_drop_embers(e.global_position + Vector2(0, -40), Economy.ember_drop(int(e.data.xp)))
			if e.elite or e.type_key == "boss":
				give_material(EconomyData.MATS_BOSS if e.type_key == "boss" else EconomyData.MATS_ELITE, e.global_position + Vector2(0, -110))
	if e.type_key == "boss":
		_on_boss_defeated()


func _on_group_met(index: int) -> void:
	show_group(index)
	coop.host_event({"t": "met", "i": index})


## The line of the story that belongs to a group. Also called on a guest, so
## everyone reads it in their own language.
func show_group(index: int) -> void:
	if not Challenges.daily_running() and mode == GameMode.PLAYING and not is_instance_valid(hud.boss):
		hud.banner(StageData.wave_line(GameState.stage, index, director.groups.layout.arenas.size()), "", 3.0)


## On the host and on every guest.
func _on_group_beaten(index: int) -> void:
	Achievements.add("waves")
	var ready := Economy.work(1)
	coop.host_event({"t": "beaten", "i": index})
	_coop_revive()
	_vacuum_orbs()
	var healed := int(WAVE_CLEAR_HEAL * DifficultyData.val("heal") * StageData.mod("wave_heal"))
	player.heal(healed)
	if not director.in_arena():
		hud.banner("GESCHAFFT", Lang.t("+%d HP  ·  %s") % [healed, Lang.t(director.way_text())] if healed > 0 else director.way_text())
	_weapon_ready(ready)
	# Proficiency XP only saves on level-ups otherwise; don't lose a
	# group's worth of training when the browser tab is closed.
	GameState.save_progress()


## The Schmelzofen has finished one. Kept off the banner, that tells the way.
func _weapon_ready(weapon: String) -> void:
	if weapon != "":
		GameFeel.text_popup(player.global_position + Vector2(0, -150), Lang.t("Im Dorf fertig: %s") % Lang.t(weapon), EconomyData.EMBER)


func _on_boss_warning() -> void:
	coop.host_event({"t": "bwarn"})
	_set_mode(GameMode.BOSS_WARNING)
	hud.warning()
	Sfx.play("warning", 1.0)
	Music.play_boss(GameState.stage)
	GameFeel.shake(4.0)


func _on_boss_spawned(boss: Enemy) -> void:
	_set_mode(GameMode.PLAYING)
	hud.boss = boss
	SealData.boss_bar(0, boss.bars.size())
	hud.banner(Lang.t(boss.display_name).to_upper(), Lang.t(boss.title) + "  ·  " + Lang.t(boss.def.line), 4.0)
	boss.bar_changed.connect(func(i: int) -> void:
		SealData.boss_bar(i, boss.bars.size())
		var bar: Dictionary = boss.bars[i]
		hud.banner(String(bar.get("label", "NÄCHSTE LEBENSLEISTE")), String(bar.get("line", "")), 3.2))


func _on_boss_defeated() -> void:
	_coop_revive()
	var daily := Challenges.finish_daily() if Challenges.daily_running() else {}
	var results := Challenges.finish_stage()
	Achievements.add("bosses")
	_weapon_ready(Economy.work(EconomyData.BOSS_STEPS))
	if daily.is_empty():
		Achievements.best("beaten", GameState.stage)
	if Net.is_coop():
		Achievements.add("coop_bosses")
	_set_mode(GameMode.VICTORY)
	GameState.stats.bosses += 1
	GameState.save_progress()
	hud.boss = null
	_vacuum_orbs()
	Music.stop(0.8)
	GameFeel.shake(16.0)
	# Dramatic slow motion
	Engine.time_scale = 0.3
	await get_tree().create_timer(1.0, true, false, true).timeout
	Engine.time_scale = 1.0
	Sfx.play("victory", 1.0)
	get_tree().call_group("watchfire", "light")
	if not daily.is_empty():
		_show_daily_won(daily)
		return
	_show_challenges(results)
	if GameState.stage == EndingData.STAGE and not GameState.ending_seen:
		_start_ending()
		return
	var story := StageData.victory_line(GameState.stage)
	if Demo.is_last_stage(GameState.stage):
		GameState.finish_demo()
		_show_demo_end()
		return
	var sub := story + Lang.t("  ·  Level %d  ·  %d Gegner besiegt") % [GameState.level, GameState.kills]
	if Net.is_guest():
		# One line, no wrapping: the story line and the hint have to fit.
		hud.overlay(Lang.t("STAGE %d GESCHAFFT!") % GameState.stage, story + Lang.t("  ·  Der Gastgeber startet die nächste Stage"), [])
	else:
		hud.overlay(Lang.t("STAGE %d GESCHAFFT!") % GameState.stage, sub, [["next", Lang.t("Nächste Stage") + _key("attack"), Color(0.4, 1.0, 0.6)]] + _village_button())


## The stage's challenges under the victory screen, and the XP for new ones.
func _show_challenges(results: Array) -> void:
	var rows := []
	var xp := 0
	for r: Dictionary in results:
		var gain := Challenges.reward(GameState.stage) if r.new else 0
		xp += gain
		rows.append([r.ok, r.name, r.desc, "+%d XP" % gain if gain > 0 else ""])
	hud.overlay_rows = rows
	if xp > 0:
		_on_xp_collected(xp)


## Daily stage won: time, days in a row, XP for the first win of the day.
func _show_daily_won(r: Dictionary) -> void:
	hud.overlay_rows = []
	if int(r.xp) > 0:
		_on_xp_collected(int(r.xp))
	var parts := [Lang.t("Zeit %s") % ChallengeData.time_text(r.time)]
	parts.append(Lang.t("Neue Bestzeit!") if r.record else Lang.t("Bestzeit %s") % ChallengeData.time_text(r.best))
	if int(r.streak) > 1:
		parts.append(Lang.t("%d Tage in Folge") % r.streak)
	if int(r.xp) > 0:
		parts.append("+%d XP" % r.xp)
	_daily_end = ["daily_back", "daily_again"]
	hud.overlay("TAGESSTAGE GESCHAFFT!", "  ·  ".join(parts), _daily_buttons())


## Daily stage over: back to the story or once more. The first button is the
## one J / the controller's confirm button presses.
func _daily_buttons() -> Array:
	var labels := {"daily_back": ["Zur Story", Color(0.6, 0.8, 1.0)], "daily_again": ["Nochmal", Color(0.4, 1.0, 0.6)]}
	var other := ""
	if Gamepad.active:
		other = "  (%s)" % Gamepad.command_label("back")
	elif not GameInput.touch_ui():
		other = "  (Esc)"
	return [
		[_daily_end[0], Lang.t(labels[_daily_end[0]][0]) + _key("attack"), labels[_daily_end[0]][1]],
		[_daily_end[1], Lang.t(labels[_daily_end[1]][0]) + other, labels[_daily_end[1]][1]],
	]


## Starts today's random stage (from the challenge screen, or once more).
func _start_daily() -> void:
	if not Challenges.start_daily():
		return
	GameState.show_title = false
	_reload()


func _leave_daily() -> void:
	Challenges.stop_daily()
	if GameState.prologue_due():
		_start_prologue()
	else:
		_reload()


func _reload() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


## Stage 20 beaten for the first time: a moment to see the boss fall, then
## the ending instead of the usual "geschafft" screen.
func _start_ending() -> void:
	_ending_due = true
	hud.banner(Lang.t("STAGE %d GESCHAFFT!") % GameState.stage, StageData.victory_line(GameState.stage), 3.0)
	await get_tree().create_timer(3.0).timeout
	GameState.ending_seen = true
	GameState.save_progress()
	touch.release_all()
	_release_actions()
	_freeze_world(true)
	ending.open()
	_ending_due = false


func _on_ending_finished(replay: bool) -> void:
	if not replay:
		_end_choice("next")
		return
	ending.close()
	menu.open("chronicle")   # again: its tap guard starts over
	if mode == GameMode.BOSS_WARNING or is_instance_valid(hud.boss):
		Music.play_boss(GameState.stage)
	else:
		Music.play_stage(GameState.stage)


## End of the demo: what the full version adds, and on with the demo stages.
func _show_demo_end() -> void:
	var buttons := []
	if Demo.STORE_URL != "":
		buttons.append(["store", Lang.t("Zur Vollversion") + ("  (%s)" % Gamepad.command_label("alt") if Gamepad.active else ""), Color(1.0, 0.85, 0.35)])
	buttons.append(["next", Lang.t("Weiterspielen") + _key("attack"), Color(0.4, 1.0, 0.6)])
	hud.overlay("DEMO GESCHAFFT!", "Die Vollversion: 25 Bosse, fünf Verwandlungen und Koop. Dein Fortschritt kommt mit.", buttons)


func _on_player_died() -> void:
	GameState.stats.deaths += 1
	if Net.is_coop():
		_coop_knockout()
		return
	_set_mode(GameMode.GAME_OVER)
	Music.stop(1.5)
	Sfx.play("gameover", 1.0)
	_mode_time = -RescueOwl.TIME   # no choice before the overlay is there
	_sweep_embers()
	GameState.save_progress()
	await get_tree().create_timer(0.8).timeout
	var owl := RescueOwl.new()
	owl.player = player
	add_child(owl)
	await owl.done
	if Challenges.daily_running():
		_daily_end = ["daily_again", "daily_back"]
		hud.overlay("GAME OVER", "Die Tagesstage bleibt bis Mitternacht  ·  Level und Skilltree bleiben", _daily_buttons())
		return
	GameState.best_stage = maxi(GameState.best_stage, GameState.stage)
	_pick_stage = GameState.stage
	_game_over_title = "GAME OVER"
	_show_game_over()


## "Ins Dorf" on the screens after a stage. Not in a co-op room: the host's
## stage is everyone's stage.
func _village_button() -> Array:
	if Net.in_room() or GameState.prologue_due():
		return []
	return [["village", Lang.t("Ins Dorf") + ("  (↑)" if Gamepad.active else _key("fly_up")), EconomyData.EMBER, 210.0]]


## Game over: on from the same stage, or choose another one on the world map.
func _show_game_over() -> void:
	var buttons := []
	if GameState.best_stage > 1:
		buttons.append(["pick_go", Lang.t("Ab Stage %d") % _pick_stage + _key("attack"), Color(0.4, 1.0, 0.6), 260.0])
		buttons.append(["pick_map", Lang.t("Weltkarte") + _key("move_right"), Color(0.6, 0.8, 1.0), 260.0])
	else:
		buttons.append(["pick_go", Lang.t("Neuer Run") + _key("attack"), Color(0.4, 1.0, 0.6)])
	buttons.append_array(_village_button())
	hud.overlay(_game_over_title, Lang.t("Stage %d erreicht  ·  Level %d und Skilltree bleiben  ·  Start: %s") % [GameState.best_stage, GameState.level, StageData.stage_title(_pick_stage)], buttons)


# ---------------------------------------------------------------------------
# Online co-op
# ---------------------------------------------------------------------------

## The world keeps running in co-op (the partner is still playing): menus
## only freeze and protect your own character.
func _freeze_world(on: bool) -> void:
	if VersusData.on() and Net.is_coop():
		return   # match.gd holds the own figure still, and it can be hit
	if Net.is_coop():
		get_tree().paused = false
		player.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
		player.invulnerable = on
	else:
		get_tree().paused = on
		player.process_mode = Node.PROCESS_MODE_INHERIT


## Co-op knock-out: you stay down until the partner beats a group
## of enemies (or the boss). If everyone is down, the stage starts over.
func _coop_knockout() -> void:
	_coop_down = true
	hud.banner("K.O.", "Zurück, sobald eine Gruppe besiegt ist")
	Sfx.play("gameover", 1.3)
	check_coop_wipe()


## Host only: everyone down -> restart the stage for all.
func check_coop_wipe() -> void:
	if _wiping or not Net.is_host() or not _coop_down:
		return
	if not coop.all_remotes_dead():
		return
	coop.host_event({"t": "wipe"})
	coop_wipe()


func coop_wipe() -> void:
	if _wiping:
		return
	_wiping = true
	hud.banner("ALLE K.O.", "Die Stage startet neu")
	Economy.refill()
	Sfx.play("gameover", 0.9)
	await get_tree().create_timer(COOP_WIPE_DELAY).timeout
	restart_stage_solo()


## Group/boss beaten: a downed player gets back up next to the partner.
func _coop_revive() -> void:
	if not _coop_down or _wiping or not is_instance_valid(player):
		return
	_coop_down = false
	var pos: Vector2 = player.global_position
	var best_d := INF
	for r in coop.living_remotes():   # next to the nearest living player
		var d: float = r.global_position.distance_to(pos)
		if d < best_d:
			best_d = d
			pos = r.global_position + Vector2(-60.0 * r.facing, -60.0)
	player.revive(pos, 0.5)
	hud.banner("ZURÜCK!", "")


## Partner gone while we're down: no one left to beat a group.
func coop_partner_lost() -> void:
	if _coop_down and not _wiping:
		_coop_down = false
		_on_player_died()


## Host sends us to its stage.
func join_stage(st: int) -> void:
	Challenges.stop_daily()
	GameState.stop_prologue()
	GameState.stage = maxi(1, st)
	GameState.show_title = false
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


## Partner left as guest, or we left the room: run this stage on our own.
func restart_stage_solo() -> void:
	GameState.show_title = false
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


## Another save was loaded: start over with it, on the title screen if the
## player was there.
func _on_save_replaced() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func next_stage_remote() -> void:
	_restart(true)


func on_boss_spawned_remote(boss: Enemy) -> void:
	_on_boss_spawned(boss)


func on_boss_warning_remote() -> void:
	_on_boss_warning()


## Guest via invite link: start playing as soon as the room is joined.
func _on_partner_for_menu(present: bool) -> void:
	if present and mode == GameMode.MENU and menu.screen == "coop" and not Versus.open:
		_on_start_pressed()


## Joined with the room number: a co-op host answers our hello with this
## (a versus host with its lobby, see versus.gd).
func _on_message_for_menu(m: Dictionary) -> void:
	if not is_inside_tree():
		return   # the host plays another stage: coop.gd is loading it already
	if m.get("t") == "welcome" and int(m.get("von", 0)) == Net.host_id and mode == GameMode.MENU and menu.screen == "join":
		_on_start_pressed()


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


func _drop_embers(pos: Vector2, total: int) -> void:
	var count := clampi(total / 4, 1, 3)
	for i in count:
		var orb := XpOrb.new()
		orb.ember = true
		orb.amount = total / count + (1 if i < total % count else 0)
		orb.position = pos
		orb.collected.connect(_on_embers_collected)
		fx.add_child(orb)


func _on_embers_collected(amount: int) -> void:
	Sfx.play("orb", 1.35)
	Economy.add_embers(amount)


## Mira leaves nothing behind.
func _sweep_embers() -> void:
	for orb in fx.get_children():
		if orb is XpOrb and orb.ember:
			Economy.add_embers(orb.amount)
			orb.queue_free()


## Material of this region: strong enemies, bosses, treasures.
func give_material(n: int, at: Vector2) -> void:
	if not Economy.counts():
		return
	var region := (GameState.stage - 1) % EconomyData.MATERIALS.size()
	Economy.add_material(region, n)
	var m: Dictionary = EconomyData.MATERIALS[region]
	GameFeel.text_popup(at, "+%d %s" % [n, Lang.t(m.name)], m.color)


## Pulls every orb on the field to the player (after a group / the boss).
func _vacuum_orbs() -> void:
	for orb in fx.get_children():
		if orb.has_signal("collected"):
			orb.pull()


func _on_xp_collected(amount: int) -> void:
	Sfx.play("orb")
	var gained := GameState.add_xp(amount)
	if gained <= 0:
		return
	Sfx.play("levelup", 1.0)
	GameInput.vibrate(60)
	player.heal(10.0 * gained)
	hud.banner(Lang.t("LEVEL %d") % GameState.level, "Mehr Schaden und Leben")
	GameFeel.text_popup(player.global_position + Vector2(0, -120), "LEVEL UP!", Color(0.6, 1.0, 0.7))


func _skill_actions() -> Array:
	var out := []
	for b: Array in SkillData.SKILL_BUTTONS:
		out.append(b[0])
	return out


## Skilltree overlay (pauses the game). Allowed any time while playing.
func _open_tree() -> void:
	if VersusData.on() or mode not in [GameMode.PLAYING, GameMode.BOSS_WARNING] or get_tree().paused or menu.screen != "" or menu.overlay_open:
		return
	_mode_before_tree = mode
	_set_mode(GameMode.SKILL_TREE)
	touch.release_all()
	_release_actions()
	Engine.time_scale = 1.0
	_freeze_world(true)
	menu.overlay_open = true
	Sfx.play("pick", 1.2)
	tree.open()


func _close_tree() -> void:
	_tree_closed_at = Time.get_ticks_msec()
	Input.action_release("skill_tree")
	menu.overlay_open = false
	_freeze_world(false)
	_set_mode(_mode_before_tree)
	player.refresh_stats()


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if not _daily_end.is_empty() and _mode_time > 1.5:
			_end_choice(_daily_end[1])
			return
		_set_paused(true)
		return
	if event.is_action_pressed("mute"):
		Sfx.toggle_mute()
		return
	if event.is_action_pressed("restart"):
		_ask_new_run()
		return
	if mode in [GameMode.GAME_OVER, GameMode.VICTORY] and _mode_time > 1.5:
		_end_screen_input(event)


## Restart key: asks first, a slip of the finger must not end the run.
## (Not in co-op: the host's stage is everyone's stage.)
func _ask_new_run() -> void:
	if Net.is_coop() or VersusData.on():
		return
	_set_paused(true)
	if StageData.peaceful():
		return
	if menu.screen == "pause":
		menu.open("confirm_run")


## Is a menu open, so the controller moves through it instead of playing?
func pad_menu_open() -> bool:
	return ending.is_open() or (prologue != null and prologue.night != null) or tree.is_open or menu.screen != "" or mode == GameMode.GAME_OVER or not _daily_end.is_empty()


## Menu command from the controller (core/gamepad.gd). true = used here,
## false = the button does its normal job in the fight.
func pad_command(cmd: String) -> bool:
	if ending.is_open():
		ending.pad_command(cmd)
	elif prologue != null and prologue.night != null:
		if cmd in ["ok", "start"]:
			prologue.night.advance()
	elif tree.is_open:
		tree.pad_command(cmd)
	elif menu.screen != "":
		menu.pad_command(cmd)
	elif not _daily_end.is_empty():
		if _mode_time > 1.5:
			_end_choice({"ok": _daily_end[0], "start": _daily_end[0], "back": _daily_end[1]}.get(cmd, ""))
	elif mode == GameMode.GAME_OVER:
		if _mode_time > 1.5:
			_end_choice({"left": "pick_map", "right": "pick_map", "up": "village", "ok": "pick_go", "start": "pick_go"}.get(cmd, ""))
	elif mode == GameMode.VICTORY and _mode_time > 1.5 and cmd in ["ok", "start"]:
		_end_choice("next")
	elif mode == GameMode.VICTORY and cmd == "alt" and hud.has_button("store"):
		_end_choice("store")
	elif mode == GameMode.VICTORY and _mode_time > 1.5 and cmd == "up" and hud.has_button("village"):
		_end_choice("village")
	elif VersusData.on() and coop.hud.pad_command(cmd):
		pass
	elif cmd == "start":
		_set_paused(true)
	elif cmd == "tree":
		_open_tree()
	else:
		return false
	return true


## Key hint for overlay buttons (keyboard; controller: only the confirm button).
func _key(action: String) -> String:
	if GameInput.touch_ui():
		return ""
	if Gamepad.active:
		return "  (%s)" % Gamepad.command_label("ok") if action == "attack" else ""
	return "  (%s)" % SkillData.key_label(action)


## Game over / stage clear: tap a button, or J / Leertaste; A / D open the world map.
func _end_screen_input(event: InputEvent) -> void:
	var tap := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		tap = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap = event.position
	var choice := ""
	if tap.x >= 0.0:
		choice = hud.button_at(tap)
		if choice == "" and mode == GameMode.VICTORY and not Demo.is_last_stage(GameState.stage) and not Challenges.daily_running():
			choice = "next"   # stage clear: tapping anywhere goes on
	elif Challenges.daily_running():
		if not _daily_end.is_empty() and (event.is_action_pressed("attack") or event.is_action_pressed("jump")):
			choice = _daily_end[0]
	elif event.is_action_pressed("attack") or event.is_action_pressed("jump"):
		choice = "next" if mode == GameMode.VICTORY else "pick_go"
	elif mode == GameMode.GAME_OVER and (event.is_action_pressed("move_left") or event.is_action_pressed("move_right")):
		choice = "pick_map"
	elif event.is_action_pressed("fly_up") and hud.has_button("village"):
		choice = "village"
	_end_choice(choice)


func _end_choice(choice: String) -> void:
	match choice:
		"daily_back":
			_leave_daily()
		"daily_again":
			_start_daily()
		"next":
			if Net.is_guest() or _ending_due:
				return   # guests: the host decides when the next stage starts
			if Demo.is_last_stage(GameState.stage):
				# Nothing comes after it: pick one of the demo stages again.
				_set_mode(GameMode.GAME_OVER)
				_pick_stage = GameState.stage
				_game_over_title = "NEUER RUN"
				_show_game_over()
				return
			coop.host_event({"t": "next"})
			_restart(true)
		"store":
			OS.shell_open(Demo.STORE_URL)
		"village":
			_enter_village()
		"pick_map":
			if GameState.best_stage > 1:
				Sfx.play("pick", 1.2)
				menu.open("map")
		"pick_go":
			_restart(false, _pick_stage)


## next_stage = stage cleared. Otherwise a new run from `start_stage`
## (-1 = the latest checkpoint).
func _restart(next_stage: bool, start_stage := -1) -> void:
	if Challenges.daily_running():
		_start_daily()   # the same daily stage from its start
		return
	Engine.time_scale = 1.0
	get_tree().paused = false
	if next_stage:
		GameState.next_stage()
	else:
		GameState.new_run(GameState.checkpoint() if start_stage < 0 else start_stage)
	get_tree().reload_current_scene()
