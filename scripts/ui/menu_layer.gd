extends CanvasLayer
## Title screen and pause menu. Runs while the game is paused.
##   title : shown on first start, tap / J / Space / Enter starts
##   pause : Esc or the "II" button (top right); buttons for
##           what one needs in a run, a new run and the title screen; shows
##           the current build. See _pause_entries()
##   progress : opened from the pause menu: challenges, Errungenschaften, Chronik
##   controls : opened from the options (versus: pause menu), two tabs: mouse and keyboard (on
##           phones the touch buttons) and controller
##   chronicle : opened from "progress", memories found (chronicle.gd)
##   save : take the save to another device as a code (ui/save_transfer.gd)
##   slots : save slots (ui/slot_screen.gd), from the title
##   difficulty : asked before a new game (ui/difficulty_screen.gd)
##   confirm_run : the restart key asks before it ends the run
##   confirm_title : "Hauptmenü" asks before it leaves the stage
##   achievements : opened from "progress" (prologue: pause menu), all Errungenschaften in pages
##   options : see options_screen.gd, opened from title, pause and controls
##   friends : from the title: co-op, versus or join (ui/friends_screen.gd)
##   join : window for a friend's room number (same file)
##   versus : room of the versus mode (ui/versus_screen.gd)
##   village : talking and trading in the village (ui/village_screen.gd)
##   reports : saved error reports (core/crash_log.gd), from title or options
## Controller: main.gd passes menu commands on to pad_command().

signal start_pressed
signal resume_pressed
signal restart_pressed
signal title_pressed
signal pause_requested
signal tree_requested
signal wipe_pressed
signal slot_chosen(slot: int)
signal difficulty_chosen(id: String)
signal ending_requested
signal prologue_requested
signal quick_restart_pressed
signal save_replaced
signal tutorial_pressed
signal coop_host_pressed
signal coop_leave_pressed
signal versus_leave_pressed
signal versus_end_pressed
## Challenge screen: today's random stage / a story stage from its start.
signal daily_pressed
signal stage_pressed(stage: int)
## The village: walk there (ui/world_map.gd), something was bought or built.
signal village_pressed
signal village_changed
signal screen_changed(which: String)

const Toast := preload("res://scripts/ui/achievement_toast.gd")
const ChallengeScreen := preload("res://scripts/ui/challenge_screen.gd")
const SlotScreen := preload("res://scripts/ui/slot_screen.gd")
const DifficultyScreen := preload("res://scripts/ui/difficulty_screen.gd")
const TouchControls := preload("res://scripts/ui/touch_controls.gd")
const Chronicle := preload("res://scripts/ui/chronicle.gd")
const SaveTransfer := preload("res://scripts/ui/save_transfer.gd")
const OptionsScreen := preload("res://scripts/ui/options_screen.gd")
const WorldMap := preload("res://scripts/ui/world_map.gd")
const VersusScreen := preload("res://scripts/ui/versus_screen.gd")
const VillageScreen := preload("res://scripts/ui/village_screen.gd")
const FriendsScreen := preload("res://scripts/ui/friends_screen.gd")

var screen := "":          # "", "title", "pause", "controls", "achievements", "coop", "chronicle", "save", "confirm_run", "options", "reports", "slots", "difficulty", "map", "versus", "friends", "join", "village"
	set(value):
		screen = value
		screen_changed.emit(value)
var _challenges := ChallengeScreen.new(self)
var _challenges_from := "title"
var _map := WorldMap.new(self)
var _map_from := "title"      # "" = the game over screen
var _slots := SlotScreen.new(self)
var _slots_from := "title"
var _difficulty := DifficultyScreen.new(self)
var _versus := VersusScreen.new(self)
var _friends := FriendsScreen.new(self)
var _village := VillageScreen.new(self)
var _chronicle := Chronicle.new()
var _coop_from := "title"   # where the coop screen was opened from
var _save_from := "title"   # where the save screen was opened from
var _transfer := SaveTransfer.new()
var options := OptionsScreen.new()
var _reports_from := "title"
var _report_i := 0
var _copied_t := 0.0
var _shared_t := 0.0
## Note under the room code after "Link einfügen" (app only), and how long it shows.
var _paste_note := ""
var _paste_t := 0.0
var _t := 0.0
var _canvas: Control
var _buttons := {}          # id -> Rect2 (rebuilt every draw)
var _controls_tab := "keys"  # controls screen: "keys" or "pad"
var _page := 0               # achievements screen
## Pause menu, for the controller: the list from top to bottom, the small
## buttons below it from left to right.
var _pause_list: Array[String] = []
var _controls_from := "pause"
var _achievements_from := "progress"
var _focus := ""             # button the controller has selected
var _focus_rect := Rect2()   # where it was, in case it goes away
var _pause_btn := Rect2()
## Set by main while the skill tree is open. In co-op the tree doesn't pause
## the game, so this (not get_tree().paused) hides the pause button.
var overlay_open := false


const CALM := Color(0.7, 0.8, 1.0)          # buttons of the pause menu, see _pause_entries()
const QUIT_COLOR := Color(1.0, 0.45, 0.4)
const LIST_GAP := 18.0


func _ready() -> void:
	layer = 30
	options.menu = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)
	_transfer.menu = self


func open(which: String) -> void:
	if which == "coop" and screen != "coop":
		_coop_from = screen if screen != "" else "title"
	if which == "challenges" and screen != "challenges":
		_challenges_from = screen if screen != "" else "title"
		_challenges.opened()
	if which == "map" and screen != "map":
		_map_from = screen
		_map.opened()
	if which == "save" and screen != "save":
		_save_from = screen
		_transfer.reset()
	if which == "slots":
		if screen != "slots":
			_slots_from = screen if screen != "" else "title"
		_slots.opened()
	if which == "difficulty":
		_difficulty.opened()
	if which == "versus":
		_versus.opened()
	if which == "join":
		_friends.opened()
	if which == "achievements" and screen != "achievements":
		_achievements_from = screen
	if which == "controls":
		if screen != "options" or options.from != "controls":   # else: back from "Tasten ändern"
			_controls_from = screen
		_controls_tab = "pad" if Gamepad.active else "keys"
	if which == "reports":
		_reports_from = screen
		_report_i = 0
	screen = which
	_focus_rect = Rect2()
	_t = 0.0
	_focus = {"title": "start", "pause": "resume", "controls": "controls_back", "achievements": "ach_next", "challenges": "ch_daily", "coop": "coop_go",
		"save": "save_copy", "confirm_run": "confirm_no", "confirm_title": "confirm_no", "chronicle": "chronicle_back", "reports": "reports_back",
		"slots": "slot_use_%d" % SaveSlots.current(), "difficulty": "diff_" + DifficultyData.NORMAL, "versus": "vs_start",
		"friends": "coop", "join": "join_key_1", "village": "vi_ask_0"}.get(which, "")


func open_village(who: Dictionary) -> void:
	_village.talk_to(who)
	open("village")


## Options screen; "Zurück" leads to the screen it was opened from.
func open_options(tab := "") -> void:
	options.open(screen, tab)
	open("options")


## Back to the options as they were left (their "Zurück" keeps its target).
func _return_to_options(tab := "") -> void:
	options.resume(tab)
	screen = "options"
	_t = 0.0


func close() -> void:
	options.stop_capture()
	_village.closed()
	screen = ""


func map_back() -> void:
	if _map_from == "":
		close()
	else:
		open(_map_from)


func _process(delta: float) -> void:
	_slots.process(delta)
	_map.process(delta)
	_shared_t = maxf(0.0, _shared_t - delta)
	_paste_t = maxf(0.0, _paste_t - delta)
	_copied_t = maxf(0.0, _copied_t - delta)
	_t += delta
	if screen == "save":
		_transfer.process(delta)
	if screen == "join":
		_friends.process(delta)
	options.process(delta)
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	var tap_pos := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		tap_pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap_pos = event.position

	match screen:
		"title":
			if _t < 0.3:
				return
			if tap_pos.x >= 0.0:
				for id: String in _buttons:
					if _buttons[id].has_point(tap_pos):
						get_viewport().set_input_as_handled()
						_press(id)
						return
			if event is InputEventKey and event.pressed and event.physical_keycode == KEY_O:
				get_viewport().set_input_as_handled()
				_press("options")
				return
			if event is InputEventKey and event.pressed and event.physical_keycode == KEY_C:
				get_viewport().set_input_as_handled()
				_press("friends")
				return
			if event is InputEventKey and event.pressed and event.physical_keycode == KEY_H:
				get_viewport().set_input_as_handled()
				_press("challenges")
				return
			if event is InputEventKey and event.pressed and event.physical_keycode == KEY_M:
				get_viewport().set_input_as_handled()
				_press("map")
				return
			var go: bool = tap_pos.x >= 0.0 or event.is_action_pressed("attack") or event.is_action_pressed("jump") \
				or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_ENTER)
			if go:
				get_viewport().set_input_as_handled()
				start_pressed.emit()
		"pause":
			if event.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				resume_pressed.emit()
				return
			if event.is_action_pressed("mute"):
				Sfx.toggle_mute()
			# Short guard: one tap can arrive twice (touch + emulated mouse),
			# and "Zurück" in a submenu sits where its button was.
			if tap_pos.x >= 0.0 and _t >= 0.2:
				for id: String in _buttons:
					if _buttons[id].has_point(tap_pos):
						get_viewport().set_input_as_handled()
						_press(id)
						return
		"controls":
			if event.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				_press("controls_back")
				return
			if event.is_action_pressed("move_left") or event.is_action_pressed("move_right") or event.is_action_pressed("skill_tree"):
				get_viewport().set_input_as_handled()
				_press("tab_keys" if _controls_tab == "pad" else "tab_pad")
				return
			if tap_pos.x >= 0.0 and _t >= 0.2:
				for id: String in _buttons:
					if _buttons[id].has_point(tap_pos):
						get_viewport().set_input_as_handled()
						_press(id)
						return
		"achievements":
			if event.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				_press("ach_back")
			elif event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
				get_viewport().set_input_as_handled()
				_press("ach_prev" if event.is_action_pressed("move_left") else "ach_next")
			elif tap_pos.x >= 0.0 and _t >= 0.2:
				for id: String in _buttons:
					if _buttons[id].has_point(tap_pos):
						get_viewport().set_input_as_handled()
						_press(id)
						return
		"challenges":
			if _t < 0.2:
				return
			var id := _challenges.key_choice(event)
			for b: String in _buttons:
				if tap_pos.x >= 0.0 and _buttons[b].has_point(tap_pos):
					id = b
			if id != "":
				get_viewport().set_input_as_handled()
				_press(id)
		"slots", "difficulty", "map", "versus", "friends", "join", "village":
			if _t < 0.2:
				return
			var id: String = {"slots": _slots, "difficulty": _difficulty, "map": _map, "versus": _versus, "friends": _friends, "join": _friends, "village": _village}[screen].key_choice(event)
			for b: String in _buttons:
				if tap_pos.x >= 0.0 and _buttons[b].has_point(tap_pos):
					id = b
			if id != "":
				get_viewport().set_input_as_handled()
				if tap_pos.x >= 0.0:
					_t = 0.1 if screen in ["versus", "join", "village"] else 0.0   # one tap can arrive twice (touch + mouse)
				_press(id)
		"chronicle":
			if event.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				_press("chronicle_back")
				return
			if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
				_chronicle.turn(-1 if event.is_action_pressed("move_left") else 1)
				Sfx.play("pick", 1.2)
				return
			if tap_pos.x >= 0.0 and _t >= 0.2:
				for id: String in _buttons:
					if _buttons[id].has_point(tap_pos):
						get_viewport().set_input_as_handled()
						_press(id)
						return
		"options":
			options.input(event, tap_pos)
		"reports":
			if _t < 0.2:
				return
			for step: Array in [["pause", "reports_back"], ["move_left", "report_prev"], ["move_right", "report_next"]]:
				if event.is_action_pressed(step[0]):
					get_viewport().set_input_as_handled()
					_press(step[1])
					return
			if tap_pos.x >= 0.0:
				for id: String in _buttons:
					if _buttons[id].has_point(tap_pos):
						get_viewport().set_input_as_handled()
						_t = 0.0   # one tap can arrive twice (touch + mouse)
						_press(id)
						return
		"coop":
			if _t < 0.2:
				return
			if event.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				_press("coop_back")
				return
			if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ENTER and Net.in_room():
				get_viewport().set_input_as_handled()
				_press("coop_go")
				return
			if tap_pos.x >= 0.0:
				for id: String in _buttons:
					if _buttons[id].has_point(tap_pos):
						get_viewport().set_input_as_handled()
						_press(id)
						return
		"progress":
			if event.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				_press("progress_back")
				return
			if tap_pos.x >= 0.0 and _t >= 0.2:
				for id: String in _buttons:
					if _buttons[id].has_point(tap_pos):
						get_viewport().set_input_as_handled()
						_press(id)
						return
		"save", "confirm_run", "confirm_title":
			if _t < 0.2:
				return
			if event.is_action_pressed("pause"):
				get_viewport().set_input_as_handled()
				_press(_back_button())
				return
			# Enter and not J or Leertaste: those are being hammered in a fight.
			if screen != "save" and event is InputEventKey and event.pressed and event.physical_keycode == KEY_ENTER:
				get_viewport().set_input_as_handled()
				_press("confirm_yes" if screen == "confirm_run" else "title_yes")
				return
			if tap_pos.x >= 0.0:
				for id: String in _buttons:
					if _buttons[id].has_point(tap_pos):
						get_viewport().set_input_as_handled()
						_press(id)
						return
		"":
			if tap_pos.x >= 0.0 and not get_tree().paused and not overlay_open and _pause_btn.grow(10).has_point(tap_pos):
				get_viewport().set_input_as_handled()
				pause_requested.emit()


## Menu command from the controller (see core/gamepad.gd).
func pad_command(cmd: String) -> void:
	if _t < 0.2:
		return
	if screen == "options":
		options.pad_command(cmd)
		return
	if screen == "map":
		_map.pad_command(cmd)
		return
	match cmd:
		"up", "down", "left", "right":
			var next := _pause_step(cmd) if screen in ["pause", "progress"] else Gamepad.neighbor(_buttons, _pad_focus(), cmd)
			if next != _focus:
				_focus = next
				Sfx.play("orb", 1.4)
		"ok":
			var id := _pad_focus()
			if id != "":
				_press(id)
		"alt":
			if Updater.visible:
				Updater.start_update()
		"prev", "next":
			if screen == "controls":
				_press("tab_keys" if _controls_tab == "pad" else "tab_pad")
		"back", "start":
			match screen:
				"title":
					if cmd == "start":
						_press("start")
				"pause":
					_press("resume")
				"controls":
					_press("controls_back")
				"progress":
					_press("progress_back")
				"achievements":
					_press("ach_back")
				"coop":
					_press("coop_back")
				"challenges":
					_press("ch_back")
				"slots":
					_press("slot_back")
				"difficulty":
					_press("diff_go" if cmd == "start" else "diff_back")
				"versus":
					_press("vs_start" if cmd == "start" and _buttons.has("vs_start") else "vs_back")
				"friends":
					_press("fr_back")
				"village":
					_press("vi_back")
				"join":
					_press("join_go" if cmd == "start" else "join_back")
				"chronicle":
					_press("chronicle_back")
				"save", "confirm_run", "confirm_title":
					_press(_back_button())
				"reports":
					_press("reports_back")


## Pause menu: up / down go through the list one by one, then start over.
func _pause_step(cmd: String) -> String:
	var at := _pad_focus()
	var i := _pause_list.find(at)
	if i >= 0 and cmd in ["up", "down"]:
		return _pause_list[posmod(i + (1 if cmd == "down" else -1), _pause_list.size())]
	return Gamepad.neighbor(_buttons, at, cmd)


## The button that leaves the save screen or the question on it.
func _back_button() -> String:
	if screen != "save":
		return "confirm_no"
	return "save_cancel" if _transfer.pending else "save_back"


## The selected button; falls back to the first one if it is gone (the co-op
## screen changes its buttons with the connection).
func _pad_focus() -> String:
	if _buttons.has(_focus):
		_focus_rect = _buttons[_focus]
		return _focus
	if _buttons.is_empty():
		return _focus
	if screen == "versus" and _focus_rect.has_area():
		# "−" goes away at 0 %: stay there instead of jumping to the top.
		for id: String in _buttons:
			if not _buttons.has(_focus) or _focus_rect.get_center().distance_to(_buttons[id].get_center()) < _focus_rect.get_center().distance_to(_buttons[_focus].get_center()):
				_focus = id
		return _focus
	return "coop_back" if _buttons.has("coop_back") else String(_buttons.keys()[0])


func _press(id: String) -> void:
	if id in ["friends", "coop", "versus", "join"] and (Demo.on() or Challenges.daily_running() or StageData.peaceful()):
		return   # co-op is part of the full version
	Sfx.play("pick", 1.0)
	if id.begins_with("ch_"):
		_challenges.press(id)
		return
	if id.begins_with("map_"):
		_map.press(id)
		return
	if id.begins_with("slot_"):
		_slots.press(id)
		return
	if id.begins_with("vs_"):
		_versus.press(id)
		return
	if id.begins_with("fr_") or id.begins_with("join_"):
		_friends.press(id)
		return
	if id.begins_with("vi_"):
		_village.press(id)
		return
	if id.begins_with("diff_"):
		_difficulty.press(id)
		return
	if _transfer.press(id):
		return
	match id:
		"challenges":
			open("challenges")
		"map":
			open("map")
		"slots":
			open("slots")
		"start":
			start_pressed.emit()
		"resume":
			resume_pressed.emit()
		"restart":
			restart_pressed.emit()
		"sound":
			Sfx.toggle_mute()
		"language":
			Lang.next()
			_t = 0.0   # one tap can arrive twice, see _input
		"tree":
			tree_requested.emit()
		"controls":
			open("controls")
		"tab_keys", "tab_pad":
			_controls_tab = id.trim_prefix("tab_")
		"achievements":
			_page = 0
			open("achievements")
		"ach_prev":
			_page -= 1   # wraps around when drawn
		"ach_next":
			_page += 1
		"quit":
			Desktop.quit()
		"controls_back":
			if _controls_from == "options":
				_return_to_options()
			else:
				open("pause")
		"progress":
			open("progress")
		"progress_back":
			open("pause")
		"ach_back":
			open("progress" if _achievements_from == "progress" else "pause")
		"chronicle_back":
			open("progress")
		"to_title":
			open("confirm_title")
		"title_yes":
			title_pressed.emit()
		"chronicle":
			_chronicle.opened()
			open("chronicle")
		"ending":
			ending_requested.emit()
		"prologue":
			prologue_requested.emit()
		"save":
			open("save")
		"save_back":
			open(_save_from)
		"confirm_yes":
			quick_restart_pressed.emit()
		"confirm_no":
			resume_pressed.emit()
		"options":
			open_options()
		"rebind":
			if _controls_from == "options":
				_return_to_options(_controls_tab)
			else:
				open_options(_controls_tab)
		"tutorial":
			tutorial_pressed.emit()
		"reports":
			open("reports")
			CrashLog.mark_read()
		"reports_back":
			if _reports_from == "options":
				_return_to_options()
			else:
				open(_reports_from)
		"report_prev", "report_next":
			_report_i = clampi(_report_i + (1 if id == "report_next" else -1), 0, maxi(0, CrashLog.reports.size() - 1))
			_copied_t = 0.0
		"report_copy":
			CrashLog.copy(_report_i)
			_copied_t = 3.0
		"report_delete":
			CrashLog.remove(_report_i)
			_report_i = clampi(_report_i, 0, maxi(0, CrashLog.reports.size() - 1))
			_copied_t = 0.0
		"friends", "join":
			open(id)
		"versus":
			# The room is open for friends at once. Without a connection one
			# can still play against bots.
			Versus.enter()
			if Net.in_room():
				Net.leave()
			Net.host()
			open("versus")
		"coop":
			if not Net.in_room() and Net.state != Net.State.CONNECTING:
				coop_host_pressed.emit()
			open("coop")
		"coop_share":
			_share()
		"coop_paste":
			_join_from_clipboard()
		"coop_go":
			if _coop_from != "pause":
				start_pressed.emit()
			else:
				resume_pressed.emit()
		"coop_retry":
			if Net.url_room != "":
				Net.join(Net.url_room)
			else:
				coop_host_pressed.emit()
		"coop_back":
			# Before the game starts, going back closes the room.
			if _coop_from != "pause" or Net.state in [Net.State.CONNECTING, Net.State.ERROR]:
				Net.leave()
			open(_coop_from)
		"coop_leave":
			coop_leave_pressed.emit()
		_:
			if id.begins_with("act_"):
				_chronicle.act = int(id.trim_prefix("act_"))


func _text(pos: Vector2, text: String, size: int, color: Color, outline := 6) -> void:
	text = Lang.t(text)
	var font := ThemeDB.fallback_font
	# Translations can be longer than the German text: never wider than the screen.
	var room := _canvas.get_viewport_rect().size.x - 24.0
	while size > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
		size -= 1
	var p := pos - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5, 0)
	if outline > 0:
		_canvas.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, color.a * 0.8))
	_canvas.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _button(id: String, rect: Rect2, label: String, color: Color) -> void:
	label = Lang.t(label)
	_buttons[id] = rect
	_canvas.draw_rect(rect, Color(color, 0.25))
	_canvas.draw_rect(rect, Color(color, 0.9), false, 3.0)
	var size := 22
	while size > 12 and ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > rect.size.x - 16.0:
		size -= 1
	_text(Vector2(rect.get_center().x, rect.get_center().y + size * 0.36), label, size, Color.WHITE, 4)


func _on_draw() -> void:
	var vp := _canvas.get_viewport_rect().size
	_buttons.clear()

	# Small pause button (top right) while playing
	if screen == "":
		if get_tree().paused or overlay_open:   # e.g. skill tree open
			return
		_pause_btn = Rect2(vp.x - 62, 14, 44, 44)
		_canvas.draw_rect(_pause_btn, Color(0, 0, 0, 0.35))
		_canvas.draw_rect(Rect2(_pause_btn.position + Vector2(13, 11), Vector2(6, 22)), Color(1, 1, 1, 0.8))
		_canvas.draw_rect(Rect2(_pause_btn.position + Vector2(25, 11), Vector2(6, 22)), Color(1, 1, 1, 0.8))
		return

	if screen == "title":
		_draw_title(vp)
	elif screen == "pause":
		_draw_pause(vp)
	elif screen == "controls":
		_draw_controls(vp)
	elif screen == "achievements":
		_draw_achievements(vp)
	elif screen == "coop":
		_draw_coop(vp)
	elif screen == "challenges":
		_challenges.draw(_canvas, vp)
	elif screen == "slots":
		_slots.draw(_canvas, vp)
	elif screen == "difficulty":
		_difficulty.draw(_canvas, vp)
	elif screen == "map":
		_map.draw(_canvas, vp)
	elif screen == "versus":
		_versus.draw(_canvas, vp)
	elif screen == "village":
		_village.draw(_canvas, vp)
	elif screen in ["friends", "join"]:
		_friends.draw(_canvas, vp)
	elif screen == "chronicle":
		_chronicle.draw(self, _canvas, vp)
	elif screen == "save":
		_transfer.draw(vp)
	elif screen == "confirm_run":
		_draw_confirm_run(vp)
	elif screen == "confirm_title":
		_draw_confirm_title(vp)
	elif screen == "progress":
		_draw_progress(vp)
	elif screen == "options":
		options.draw(_canvas, vp)
	elif screen == "reports":
		_draw_reports(vp)
	if Gamepad.active and screen != "map" and _buttons.has(_pad_focus()):
		Gamepad.draw_focus(_canvas, _buttons[_pad_focus()])


func _draw_title(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.03, 0.02, 0.08, 0.72))
	# Five path colors as light beams behind the title
	var i := 0
	for p: String in SkillData.PATHS:
		var c: Color = SkillData.PATHS[p].color
		var x := vp.x * (0.1 + 0.2 * i) + sin(_t * 1.5 + i) * 30.0
		_canvas.draw_rect(Rect2(x - 40, 0, 80, vp.y), Color(c, 0.08 + 0.04 * sin(_t * 3.0 + i)))
		i += 1
	var cy := vp.y * 0.32
	var bob := sin(_t * 2.0) * 4.0
	_text(Vector2(vp.x * 0.5, cy - 24 + bob), "AUREM", 100, Color(1.0, 0.85, 0.35), 12)
	_text(Vector2(vp.x * 0.5, cy + 18 + bob), "WATCH OF THE FIVE PATHS", 32, Color(1.0, 0.85, 0.35), 8)
	_text(Vector2(vp.x * 0.5, cy + 52), "Der Riss der Leere", 22, Color(0.9, 0.9, 1.0), 5)

	if Demo.on():
		_text(Vector2(vp.x * 0.5, cy - 116), "DEMO", 26, Color(0.6, 0.9, 1.0), 6)
	if GameState.has_progress() or GameState.difficulty != "":
		_text(Vector2(vp.x * 0.5, cy + 84), _difficulty_prefix() + Lang.t("Run %d  ·  Level %d  ·  Rekord: Stage %d") % [GameState.runs, GameState.level, GameState.best_stage], 20, Color(0.6, 1.0, 0.7), 4)
	var a := 0.55 + 0.45 * sin(_t * 4.0)
	var touch := GameInput.touch_ui()
	var start_text := "Tippen zum Starten (Vollbild)" if touch else Lang.t("%s / %s / Klick zum Starten") % [SkillData.key_label("attack"), SkillData.key_label("jump")]
	if Gamepad.active:
		start_text = Lang.t("%s zum Starten") % Gamepad.command_label("ok")
	_buttons["start"] = Rect2(vp.x * 0.5 - 260.0, vp.y * 0.62 - 34.0, 520.0, 46.0)   # selected by the controller
	_text(Vector2(vp.x * 0.5, vp.y * 0.62), start_text, 30, Color(1, 1, 1, a), 6)

	var lines := [
		Lang.t("Laufen %s/%s  ·  Springen %s  ·  Dash %s  ·  Kombo %s") % ["move_left", "move_right", "jump", "dash", "attack"].map(SkillData.key_label),
		Lang.t("Skills %s %s %s %s %s  ·  Evolution %s  ·  Skilltree %s  ·  Pause Esc") % ["skill_1", "skill_2", "skill_3", "skill_4", "skill_5", "ultimate", "skill_tree"].map(SkillData.key_label),
	] if not touch else [
		"Links: laufen  ·  Rechts: ATK, JUMP, DASH, Skills, U",
		"BAUM oben rechts = Skilltree  ·  II = Pause",
	]
	if Gamepad.active:
		lines = [
			Lang.t("Laufen Stick  ·  Springen %s  ·  Dash %s  ·  Kombo %s") % ["jump", "dash", "attack"].map(SkillData.key_label),
			Lang.t("Evolution %s  ·  Skilltree %s  ·  Pause %s  ·  alle Tasten: Optionen, dann Steuerung") % ["ultimate", "skill_tree", "pause"].map(SkillData.key_label),
		]
	for k in lines.size():
		_text(Vector2(vp.x * 0.5, vp.y * 0.81 + k * 26), lines[k], 18, Color(0.85, 0.85, 0.95, 0.85), 4)
	# Online co-op and challenges
	var count := 2.0 if Demo.on() else 3.0
	var ow := minf(190.0, (vp.x - 60.0) * 0.21)
	var cw := minf(300.0, (vp.x - 40.0 - ow) / count - 12.0)
	_button("language", Rect2(16, 16, 190, 40), Lang.button_label(), Color(0.85, 0.85, 1.0))
	var wide := cw + 12.0
	var bx := vp.x * 0.5 - (wide * count + ow) * 0.5
	_button("map", Rect2(bx, vp.y * 0.66, cw, 48), Lang.t("Weltkarte") + ("" if touch or Gamepad.active else " (M)"), Color(0.6, 1.0, 0.75))
	bx += wide
	_button("challenges", Rect2(bx, vp.y * 0.66, cw, 48), Lang.t("Herausforderungen") + ("" if touch or Gamepad.active else " (H)"), Color(1.0, 0.85, 0.35))
	bx += wide
	if not Demo.on():   # no co-op in the demo
		_button("friends", Rect2(bx, vp.y * 0.66, cw, 48), Lang.t("Mit Freunden spielen") + ("" if touch or Gamepad.active else " (C)"), Color(0.5, 0.8, 1.0))
		bx += wide
	_button("options", Rect2(bx, vp.y * 0.66, ow, 48), Lang.t("Optionen") + ("" if touch or Gamepad.active else " (O)"), Color(0.85, 0.85, 1.0))
	_save_button(16.0)
	_slots_button(242.0)
	if Gamepad.steam_sends_keys():
		_draw_steam_hint(vp.x, 60.0)
	if SaveFile.restored:
		_text(Vector2(vp.x * 0.5, 34.0), "Der Spielstand war beschädigt. Die letzte Sicherung ist geladen.", 17, Color(1.0, 0.8, 0.45), 4)
	if CrashLog.has_unread():
		_button("reports", Rect2(16, 66, 300, 44), "Neuer Fehlerbericht: ansehen", Color(1.0, 0.6, 0.4))
	if Desktop.on:
		_button("quit", Rect2(vp.x - 166.0, vp.y - 56.0, 150, 40), "Beenden", Color(1.0, 0.45, 0.4))


## "Take the save with me", at the bottom of the title.
func _save_button(x: float, w := 214.0) -> void:
	var r := Rect2(x, _canvas.get_viewport_rect().size.y - 50.0, w, 36.0)
	_buttons["save"] = r
	_canvas.draw_rect(r, Color(0.6, 0.8, 1.0, 0.15))
	_canvas.draw_rect(r, Color(0.6, 0.8, 1.0, 0.6), false, 2.0)
	_fit_text_centered(Vector2(r.get_center().x, r.position.y + 24.0), "Spielstand mitnehmen", 15, w - 12.0, Color(0.88, 0.94, 1.0, 0.9))


## Save slots, next to it.
func _slots_button(x: float, w := 214.0) -> void:
	var r := Rect2(x, _canvas.get_viewport_rect().size.y - 50.0, w, 36.0)
	_buttons["slots"] = r
	_canvas.draw_rect(r, Color(1.0, 0.85, 0.35, 0.15))
	_canvas.draw_rect(r, Color(1.0, 0.85, 0.35, 0.6), false, 2.0)
	var label := Lang.t("Spielstände") + ("" if Demo.on() else "  (%d)" % SaveSlots.current())
	_text(Vector2(r.get_center().x, r.position.y + 24.0), label, 15, Color(1.0, 0.95, 0.85, 0.9), 3)


## "Schwer  ·  ", empty before the choice.
func _difficulty_prefix() -> String:
	var level := DifficultyData.name_of(DifficultyData.current() if Net.is_guest() else GameState.difficulty)
	return level + "  ·  " if level != "" else ""


func _draw_confirm_run(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.01, 0.01, 0.03, 0.85))
	var daily := Challenges.daily_running()
	var y := vp.y * 0.36
	_text(Vector2(vp.x * 0.5, y), "TAGESSTAGE NEU STARTEN?" if daily else "NEUEN RUN STARTEN?", 44, Color(1, 0.85, 0.4), 10)
	_text(Vector2(vp.x * 0.5, y + 44.0), "Sie beginnt wieder ganz von vorne." if daily else Lang.t("Stage %d endet hier, los geht es wieder ab Stage %d. Level und Skilltree bleiben.") % [GameState.stage, GameState.checkpoint()], 20, Color.WHITE, 4)
	var keys := not GameInput.touch_ui() and not Gamepad.active
	var bw := 260.0
	_button("confirm_no", Rect2(vp.x * 0.5 - bw - 8.0, y + 84.0, bw, 54), Lang.t("Weiterspielen") + ("  (%s)" % "Esc" if keys else ""), Color(0.4, 1.0, 0.6))
	_button("confirm_yes", Rect2(vp.x * 0.5 + 8.0, y + 84.0, bw, 54), Lang.t("Nochmal" if daily else "Neuer Run") + ("  (%s)" % "Enter" if keys else ""), Color(1.0, 0.45, 0.4))


## Back to the title screen: asks first, because the stage starts over.
func _draw_confirm_title(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.01, 0.01, 0.03, 0.85))
	var y := vp.y * 0.36
	_text(Vector2(vp.x * 0.5, y), "ZUM HAUPTMENÜ?", 44, Color(1, 0.85, 0.4), 10)
	var line := Lang.t("Level und Skilltree sind gespeichert. Stage %d beginnt danach wieder von vorne.") % GameState.saved_stage()
	if StageData.prologue:
		line = Lang.t("Dein Fortschritt ist gespeichert.")
	elif StageData.village:
		line = Lang.t("Dein Fortschritt ist gespeichert. Danach geht es mit Stage %d weiter.") % GameState.saved_stage()
	elif Challenges.daily_running():
		line = Lang.t("Dein Fortschritt ist gespeichert. Die Tagesstage endet hier.")
	_text(Vector2(vp.x * 0.5, y + 44.0), line, 20, Color.WHITE, 4)
	if Net.in_room():
		_text(Vector2(vp.x * 0.5, y + 70.0), "Du verlässt damit auch den Koop-Raum.", 18, Color(1.0, 0.75, 0.4), 4)
	var keys := not GameInput.touch_ui() and not Gamepad.active
	var bw := 260.0
	_button("confirm_no", Rect2(vp.x * 0.5 - bw - 8.0, y + 88.0, bw, 54), Lang.t("Weiterspielen") + ("  (Esc)" if keys else ""), Color(0.4, 1.0, 0.6))
	_button("title_yes", Rect2(vp.x * 0.5 + 8.0, y + 88.0, bw, 54), Lang.t("Hauptmenü") + ("  (Enter)" if keys else ""), QUIT_COLOR)


## Left the menu, one button per line; right of it how the run stands.
func _draw_pause(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.01, 0.01, 0.03, 0.85))
	if VersusData.on():
		_draw_list(Rect2(vp.x * 0.06, 12.0, minf(250.0, vp.x * 0.245), vp.y - 24.0), _versus.pause_list())
		_versus.draw_pause(_canvas, vp)
		return
	var daily := Challenges.daily_running()
	var col_w := minf(280.0, vp.x * 0.27)
	var side_w := minf(760.0, vp.x - col_w - 80.0)
	var left := (vp.x - col_w - 48.0 - side_w) * 0.5
	var cx := left + col_w + 48.0 + side_w * 0.5
	_draw_list(Rect2(left, 12.0, col_w, vp.y - 24.0), _pause_entries(daily))

	var y := vp.y * 0.5 - 150.0
	_text(Vector2(cx, y + 30.0), "PAUSE", 52, Color(1, 0.85, 0.4), 10)
	var where := Lang.t("Prolog") if StageData.prologue else Lang.t("Dorf") if StageData.village else Lang.t("Tagesstage") if daily else Lang.t("Stage %d") % GameState.stage
	_fit_text_centered(Vector2(cx, y + 74.0), where + "  ·  " + _difficulty_prefix() + Lang.t("Level %d") % GameState.level, 24, side_w, Color.WHITE)
	_fit_text_centered(Vector2(cx, y + 102.0), Lang.t("Run %d  ·  Rekord: Stage %d") % [GameState.runs, GameState.best_stage], 17, side_w, Color(0.75, 0.78, 0.9))

	# How far the five paths are trained
	var gap := 10.0
	var w := (side_w + gap) / SkillData.PATHS.size() - gap
	var x := cx - side_w * 0.5
	for p: String in SkillData.PATHS:
		var info: Dictionary = SkillData.PATHS[p]
		var r := Rect2(x, y + 130.0, w, 72.0)
		_canvas.draw_rect(r, Color(info.color, 0.18))
		_canvas.draw_rect(Rect2(r.position, Vector2(w, 5.0)), info.color)
		_fit_text_centered(Vector2(r.get_center().x, r.position.y + 32.0), info.short, 18, w - 8.0, Color.WHITE)
		_text(Vector2(r.get_center().x, r.position.y + 58.0), Lang.t("Lv %d") % GameState.path_level(p), 20, info.color.lightened(0.3), 3)
		x += w + gap

	# Only the best three: all of them are in the Skilltree.
	var best: Array = GameState.disciplines().duplicate()
	best.sort_custom(func(a: String, b: String) -> bool: return GameState.prof_level(a) > GameState.prof_level(b))
	var names := best.slice(0, 3).map(func(id: String) -> String:
		var lvl := GameState.prof_level(id)
		return "%s %d" % [MasteryData.discipline_name(id, lvl), lvl])
	if not names.is_empty():
		_text(Vector2(cx, y + 240.0), "Stärkste Meisterungen", 15, Color(0.75, 0.78, 0.9), 3)
		_fit_text_centered(Vector2(cx, y + 266.0), "  ·  ".join(names), 20, side_w, Color.WHITE)
	# Version, so players can compare builds.
	_text(Vector2(cx, vp.y - 16.0), Updater.version_text(), 13, Color(0.8, 0.85, 1.0, 0.6), 2)


## Buttons of the pause menu: [id, text, color]. Color only for what matters:
## green goes on, red ends the stage. An empty entry is a gap.
func _pause_entries(daily: bool) -> Array:
	var prologue := StageData.prologue
	var list := [["resume", "Weiter", Color(0.4, 1.0, 0.6)], ["tree", "Skilltree", Color(1.0, 0.85, 0.35)]]
	if prologue:   # world map, challenges and Chronik belong to the story after it
		list.append(["achievements", "Errungenschaften", CALM])
	else:
		list.append_array([["map", "Weltkarte", CALM], ["progress", "Fortschritt", CALM]])
	if not Demo.on() and not daily and not StageData.peaceful():   # none of them has co-op
		list.append(["coop", Lang.t("Koop") + (" ✓" if Net.is_coop() else ""), CALM])
	list.append_array([["options", "Optionen", CALM], []])
	if not Net.is_coop():   # the host's stage is everyone's stage
		list.append(["restart", "Überspringen" if prologue else VillageData.GATE_TEXT if StageData.village else "Zur Story" if daily else "Neuer Run", QUIT_COLOR])
	list.append(["to_title", "Hauptmenü", QUIT_COLOR])
	return list


## Buttons one below the other in the middle of `area`. On phones they fill
## its whole height. Also sets the controller's way through them.
func _draw_list(area: Rect2, list: Array) -> void:
	var gaps := list.count([])
	var step := minf((area.size.y - LIST_GAP * gaps) / (list.size() - gaps), 62.0)
	var margin := minf(12.0, step * 0.16)
	var y := area.get_center().y - (step * (list.size() - gaps) + LIST_GAP * gaps) * 0.5
	_pause_list.clear()
	for b: Array in list:
		if b.is_empty():
			y += LIST_GAP
			continue
		_pause_list.append(b[0])
		_button(b[0], Rect2(area.position.x, y + margin * 0.5, area.size.x, step - margin), b[1], b[2])
		y += step


## Submenu of the pause menu: everything one collects.
func _draw_progress(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.01, 0.01, 0.03, 0.85))
	_text(Vector2(vp.x * 0.5, vp.y * 0.5 - 150.0), "FORTSCHRITT", 46, Color(1, 0.85, 0.4), 10)
	var list := [["achievements", "Errungenschaften", CALM], ["chronicle", "Chronik", CALM], ["progress_back", "Zurück", Color(0.4, 1.0, 0.6)]]
	if not StageData.village:
		list.push_front(["challenges", "Herausforderungen", CALM])
	_draw_list(Rect2(vp.x * 0.5 - 170.0, vp.y * 0.5 - 124.0, 340.0, 248.0), list)


## Steam Deck set to a keyboard layout: how to get the real buttons.
func _draw_steam_hint(width: float, y: float) -> void:
	_text(Vector2(width * 0.5, y), "Steam schickt gerade Tasten statt Gamepad-Knöpfe.", 17, Color(1.0, 0.8, 0.45), 4)
	_text(Vector2(width * 0.5, y + 22.0), "STEAM-Taste, Controller-Einstellungen, Vorlage „Gamepad“ wählen.", 17, Color(1.0, 0.8, 0.45), 4)


## Rows of the controls screen: [key / button labels, title, description].
## Only lists what the player can already do, so nothing gets spoiled.
func _control_rows(tab: String) -> Array:
	var pad := tab == "pad"
	var touch := not pad and GameInput.touch_device()
	var rows := []
	var add := func(actions: Array, touch_label: String, title: String, desc: String) -> void:
		var caps: Array = [touch_label] if touch else GameInput.key_names(actions).slice(0, 4)   # room for 4 keys
		if pad:
			caps = ["Stick"] if actions[0] == "move_left" else ["Stick ↑↓"] if actions.size() > 1 else [Gamepad.label(actions[0])]
		rows.append([caps, title, desc])
	var can_fly := GameState.prof_level("flight") >= MasteryData.FLIGHT_LEVEL
	add.call(["move_left", "move_right"], "<  >", "Laufen", "Links und rechts")
	add.call(["jump"], "JUMP", "Springen", "Länger drücken = höher, in der Luft nochmal")
	add.call(["fly_down"], "↓", "Herunterfallen", "Auf einer Plattform drücken")
	if can_fly:
		add.call(["fly_up", "fly_down"], "↑  ↓", "Fliegen", "Hoch und runter, Landen beendet den Flug")
	add.call(["dash"], "DASH", "Dash", "Schnell ausweichen, auch in der Luft")
	add.call(["guard"], "BLOCK", "Blocken", "Halten, im letzten Moment drücken = Parade")
	add.call(["potion"], "TRANK", "Heiltrank", "Heilt die Hälfte, im Dorf gibt es mehr")
	add.call(["use"], "GEHEN", "Durchgehen", "Vor einer offenen Tür oder einem Riss drücken")
	add.call(["attack"], "ATK", "Kombo", "Mehrmals drücken für die 3er-Kombo")
	add.call(["switch_style"], "STIL", "Stil wechseln", "Schwert oder Faust")

	var descs := {
		"getsuga": "Riss durch alle Gegner, halten = aufladen",
		"kamehameha": "Antippen = Lichtpfeil, halten = aufladen",
		"rasengan": "Kugel schiebt Gegner, halten = aufladen",
		"clones": "Klone kämpfen mit",
		"haoshoku": "Schaltet Schwache aus, betäubt Ebenbürtige",
	}
	for b: Array in SkillData.SKILL_BUTTONS:
		if GameState.has_skill(b[1]):
			add.call([b[0]], GameInput.touch_name(b[0]), SkillData.SKILLS[b[1]].name, descs[b[1]])
	if TouchControls.can_aim_skill():
		add.call(["fly_up", "fly_down"], "↑  ↓", "Zielen",
			"Zum Skill halten, Daumen seitlich = schräg" if touch else "Zum Skill halten, auch schräg" if pad else Lang.t("Zum Skill halten, mit %s / %s schräg") % ["move_left", "move_right"].map(func(a: String) -> String: return GameInput.key_name(GameInput.keys[a][0])))
	if GameState.has_skill("clones"):
		add.call(["clones_dismiss"], "AUF", "Klone auflösen", "Alle Klone verschwinden")
	if GameState.evolution != "":
		var ud := "Verwandeln, wenn der Balken voll ist"
		if "super_saiyan" in SkillData.evo_parts(GameState.evolution):
			ud = "Verwandeln, im Modus halten = abschalten"
			if MasteryData.ssj_max_stage(GameState.prof_level("super_saiyan")) > 1:
				ud = "Halten = Stufe wählen, im Modus: abschalten"
		add.call(["ultimate"], "U", "Evolution", ud)

	add.call(["skill_tree"], "BAUM", "Skilltree", "Sehen, was als Nächstes kommt")
	add.call(["pause"], "II", "Pause", "Menü öffnen")
	if not touch and not pad:   # controller: both are in the pause menu
		add.call(["mute"], "", "Ton", "An und aus")
		add.call(["restart"], "", "Neuer Run", "Ab dem letzten Checkpoint, fragt vorher nach")
	return rows


## Tabs of the controls screen: whatever the player holds is open at first.
func _draw_controls_tabs(vp: Vector2) -> void:
	var w := 200.0
	var x := vp.x * 0.5 - w
	for t: Array in [["keys", "Touch" if GameInput.touch_device() else "Maus & Tastatur"], ["pad", "Gamepad"]]:
		var r := Rect2(x + 3.0, 50, w - 6.0, 32)
		_buttons["tab_" + t[0]] = r
		var on: bool = t[0] == _controls_tab
		_canvas.draw_rect(r, Color(0.6, 0.8, 1.0, 0.3 if on else 0.08))
		if on:
			_canvas.draw_rect(Rect2(r.position + Vector2(0, 29), Vector2(r.size.x, 3)), Color(1.0, 0.85, 0.4))
		_fit_text_centered(Vector2(r.get_center().x, 72), t[1], 17, r.size.x - 12.0, Color(1, 1, 1, 1.0 if on else 0.7))
		x += w
	if Gamepad.active:
		_text(Vector2(vp.x * 0.5 - w - 28.0, 72), Gamepad.command_label("prev"), 17, Color(1, 1, 1, 0.8), 3)
		_text(Vector2(vp.x * 0.5 + w + 28.0, 72), Gamepad.command_label("next"), 17, Color(1, 1, 1, 0.8), 3)


## Controls screen: two columns, key caps on the left of each row.
func _draw_controls(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, 0.9))
	_text(Vector2(vp.x * 0.5, 38), "STEUERUNG", 30, Color(1, 0.85, 0.4), 8)
	_draw_controls_tabs(vp)
	var pad := _controls_tab == "pad"
	var touch := not pad and GameInput.touch_device()
	var rows := _control_rows(_controls_tab)
	var per_col := ceili(rows.size() / 2.0)
	var top := 92.0
	if Gamepad.steam_sends_keys():
		_draw_steam_hint(vp.x, 104.0)
		top += 44.0
	var bottom := vp.y - 92.0
	var row_h := minf((bottom - top) / per_col, 56.0)
	var col_w := minf((vp.x - 48.0) * 0.5, 480.0)
	var x0 := vp.x * 0.5 - col_w
	for i in rows.size():
		var pos := Vector2(x0 + col_w * (i / per_col) + 8.0, top + row_h * (i % per_col))
		_draw_control_row(pos, col_w - 16.0, row_h, rows[i], 94.0 if pad else 84.0 if touch else 146.0)
	_text(Vector2(vp.x * 0.5, vp.y - 72), "Neue Fähigkeiten stehen hier, sobald du sie kannst.", 14, Color(0.8, 0.85, 1.0, 0.75), 3)
	# Touch buttons can't be rebound, so there is one button less.
	var bw := 200.0
	var bx := vp.x * 0.5 - (bw * 2.0 + 12.0) * 0.5
	if not touch:
		bx -= (bw + 12.0) * 0.5
		_button("rebind", Rect2(bx + bw + 12.0, vp.y - 60.0, bw, 46), "Knöpfe ändern" if pad else "Tasten ändern", Color(0.85, 0.85, 1.0))
	_button("controls_back", Rect2(bx, vp.y - 60.0, bw, 46), "Zurück", Color(0.6, 0.8, 1.0))
	var tut := "Tutorial überspringen" if GameState.tutorial_running() else "Tutorial wiederholen"
	if not GameState.show_title:   # it needs a running game
		_button("tutorial", Rect2(bx + (bw + 12.0) * (1.0 if touch else 2.0), vp.y - 60.0, bw, 46), tut, Color(0.5, 1.0, 0.7))


func _draw_control_row(pos: Vector2, width: float, height: float, row: Array, caps_w: float) -> void:
	# Touch rows have one short label, keyboard rows up to four keys.
	var font := ThemeDB.fallback_font
	var cap_h := minf(height - 6.0, 30.0)
	var cy := pos.y + height * 0.5
	var x := pos.x
	for cap: String in row[0].map(Lang.t):
		var tw := font.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var r := Rect2(x, cy - cap_h * 0.5, maxf(tw + 14.0, cap_h), cap_h)
		_canvas.draw_rect(r, Color(1, 1, 1, 0.12))
		_canvas.draw_rect(r, Color(1, 1, 1, 0.55), false, 2.0)
		_text(Vector2(r.get_center().x, cy + 5.5), cap, 15, Color.WHITE, 0)
		x += r.size.x + 5.0
	var tx := pos.x + caps_w
	var max_w := width - caps_w
	_fit_text(Vector2(tx, cy - 2.0), row[1], 17, max_w, Color.WHITE)
	_fit_text(Vector2(tx, cy + 14.0), row[2], 13, max_w, Color(0.8, 0.85, 0.95))


## Left-aligned text that shrinks until it fits `max_w`.
func _fit_text(pos: Vector2, text: String, size: int, max_w: float, color: Color) -> void:
	text = Lang.t(text)
	var font := ThemeDB.fallback_font
	while size > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w:
		size -= 1
	_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## The same, centered on `pos`.
func _fit_text_centered(pos: Vector2, text: String, size: int, max_w: float, color: Color) -> void:
	text = Lang.t(text)
	var font := ThemeDB.fallback_font
	while size > 9 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w:
		size -= 1
	_text(pos, text, size, color, 0)


## All achievements in two columns, as many per page as fit.
func _draw_achievements(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, 0.92))
	var list := AchievementData.LIST
	_text(Vector2(vp.x * 0.5, 44), "ERRUNGENSCHAFTEN", 34, Color(1, 0.85, 0.4), 8)
	var got := list.filter(func(a: Dictionary) -> bool: return Achievements.is_done(a.id)).size()
	_text(Vector2(vp.x * 0.5, 66), Lang.t("%d von %d") % [got, list.size()], 15, Color(0.85, 0.88, 1.0), 3)
	var top := 78.0
	var row_h := 58.0
	var rows := maxi(1, int((vp.y - 72.0 - top) / row_h))
	var pages := ceili(list.size() / float(rows * 2))
	_page = wrapi(_page, 0, pages)
	var col_w := minf((vp.x - 40.0) * 0.5, 520.0)
	for i in mini(rows * 2, list.size() - _page * rows * 2):
		var at := Vector2(vp.x * 0.5 - col_w + col_w * (i / rows), top + row_h * (i % rows))
		_draw_achievement(Rect2(at + Vector2(5, 3), Vector2(col_w - 10.0, row_h - 6.0)), list[_page * rows * 2 + i])
	var by := vp.y - 60.0
	if pages > 1:
		_button("ach_prev", Rect2(vp.x * 0.5 - 240.0, by, 120, 46), "◀", Color(0.6, 0.8, 1.0))
		_button("ach_next", Rect2(vp.x * 0.5 + 120.0, by, 120, 46), "▶", Color(0.6, 0.8, 1.0))
		_text(Vector2(vp.x * 0.5 + 300.0, by + 29.0), Lang.t("Seite %d / %d") % [_page + 1, pages], 15, Color(0.85, 0.88, 1.0), 3)
	_button("ach_back", Rect2(vp.x * 0.5 - 100.0, by, 200, 46), "Zurück", Color(0.6, 0.8, 1.0))


func _draw_achievement(r: Rect2, a: Dictionary) -> void:
	var got := Achievements.is_done(a.id)
	var secret: bool = not got and a.get("hidden", false)
	_canvas.draw_rect(r, Color(Toast.GOLD, 0.13) if got else Color(1, 1, 1, 0.04))
	_canvas.draw_rect(r, Color(Toast.GOLD, 0.7) if got else Color(1, 1, 1, 0.16), false, 1.5)
	Toast.draw_medal(_canvas, Vector2(r.position.x + 27.0, r.get_center().y), got, 16.0)
	var x := r.position.x + 52.0
	var w := r.size.x - 62.0
	var p := Achievements.progress(a)
	if not got and not secret and p.y > 1:
		# How far along: number and thin bar.
		var t := "%d / %d" % [mini(p.x, p.y), p.y]
		var tw := ThemeDB.fallback_font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_text(Vector2(r.end.x - 10.0 - tw * 0.5, r.position.y + 21.0), t, 14, Color(0.8, 0.85, 0.95), 0)
		_canvas.draw_rect(Rect2(x, r.end.y - 6.0, w, 3), Color(1, 1, 1, 0.12))
		_canvas.draw_rect(Rect2(x, r.end.y - 6.0, w * clampf(float(p.x) / p.y, 0.0, 1.0), 3), Color(0.6, 0.8, 1.0))
		w -= tw + 10.0
	_fit_text(Vector2(x, r.position.y + 21.0), "???" if secret else String(a.name), 17, w, Color.WHITE if got else Color(0.78, 0.8, 0.88))
	_fit_text(Vector2(x, r.position.y + 39.0), "Noch geheim" if secret else String(a.desc), 13, r.size.x - 62.0, Color(0.8, 0.85, 0.95, 1.0 if got else 0.7))


## Co-op screen: room code, invite link, share button, connection state.
func _draw_coop(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.08, 0.85))
	_text(Vector2(vp.x * 0.5, 70), Lang.t("KOOP  ·  BIS %d SPIELER") % Net.COOP_PLAYERS, 46, Color(0.6, 0.85, 1.0), 8)
	var st := Net.status_text()
	_text(Vector2(vp.x * 0.5, 108), st, 20, Color(1, 1, 1, 0.9), 4)
	var bw := 220.0
	var by := vp.y - 90.0
	if Net.in_room():
		_text(Vector2(vp.x * 0.5, 160), Lang.t("Freunde geben bei „Join“ diese Raumnummer ein (Spieler %d von max. %d):") % [Net.spieler, Net.COOP_PLAYERS], 20, Color(0.85, 0.85, 0.95), 4)
		_text(Vector2(vp.x * 0.5, 214), Net.code, 54, Color(1.0, 0.85, 0.35), 8)
		var link := Net.invite_link()
		var fs := 18
		while fs > 10 and ThemeDB.fallback_font.get_string_size(link, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > vp.x - 40:
			fs -= 1
		_text(Vector2(vp.x * 0.5, 252), link, fs, Color(0.7, 0.9, 1.0), 3)
		if _paste_t > 0.0:
			_text(Vector2(vp.x * 0.5, 284), _paste_note, 18, Color(1.0, 0.75, 0.4), 3)
		elif _shared_t > 0.0:
			_text(Vector2(vp.x * 0.5, 284), "Link kopiert / geteilt", 18, Color(0.5, 1.0, 0.6), 3)
		_text(Vector2(vp.x * 0.5, 316), "Jeder behält seinen eigenen Fortschritt. Wer fällt, steht nach der nächsten besiegten Gruppe wieder auf. Alle K.O. = Stage neu.", 15, Color(0.85, 0.85, 0.95, 0.8), 3)
		var go_label := "Weiter spielen" if _coop_from == "pause" else "Spiel starten"
		# In the middle of a run the app can also join the room of a copied
		# link from here (before it: "Join").
		var paste := _coop_from == "pause" and not OS.has_feature("web") and not Net.partner
		var n := 4.0 if paste else 3.0
		var x0 := vp.x * 0.5 - (bw * n + 12.0 * (n - 1.0)) * 0.5
		_button("coop_share", Rect2(x0, by, bw, 54), "Link teilen", Color(1.0, 0.85, 0.35))
		_button("coop_go", Rect2(x0 + bw + 12.0, by, bw, 54), go_label, Color(0.4, 1.0, 0.6))
		if _coop_from == "pause":
			_button("coop_leave", Rect2(x0 + (bw + 12.0) * 2.0, by, bw, 54), "Koop verlassen", Color(1.0, 0.45, 0.4))
		else:
			_button("coop_back", Rect2(x0 + (bw + 12.0) * 2.0, by, bw, 54), "Zurück", Color(0.6, 0.8, 1.0))
		if paste:
			_button("coop_paste", Rect2(x0 + (bw + 12.0) * 3.0, by, bw, 54), "Link einfügen", Color(0.6, 0.8, 1.0))
	else:
		var x0 := vp.x * 0.5 - (bw * 2.0 + 12.0) * 0.5
		if Net.state == Net.State.ERROR:
			_button("coop_retry", Rect2(x0, by, bw, 54), "Nochmal", Color(0.4, 1.0, 0.6))
		_button("coop_back", Rect2(x0 + bw + 12.0, by, bw, 54), "Zurück", Color(0.6, 0.8, 1.0))


## Saved error reports, one at a time, newest first.
func _draw_reports(vp: Vector2) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, 0.92))
	var n := CrashLog.reports.size()
	_text(Vector2(vp.x * 0.5, 48), Lang.t("FEHLERBERICHTE") + ("  %d / %d" % [_report_i + 1, n] if n > 1 else ""), 36, Color(1, 0.7, 0.5), 8)
	_text(Vector2(vp.x * 0.5, 76), "Nur auf diesem Gerät gespeichert. Es wird nichts verschickt.", 16, Color(0.8, 0.85, 1.0, 0.85), 3)
	var by := vp.y - 66.0
	if n == 0:
		_text(vp * 0.5, "Keine Fehlerberichte", 22, Color.WHITE, 4)
		_button("reports_back", Rect2(vp.x * 0.5 - 90.0, by, 180, 50), "Zurück", Color(0.6, 0.8, 1.0))
		return
	var box := Rect2(vp.x * 0.5 - minf(vp.x - 48.0, 1100.0) * 0.5, 92.0, minf(vp.x - 48.0, 1100.0), by - 108.0)
	_canvas.draw_rect(box, Color(1, 1, 1, 0.06))
	_canvas.draw_rect(box, Color(1, 1, 1, 0.3), false, 2.0)
	# Smaller text until it fits; what still doesn't is cut off (copying takes all of it).
	var text := CrashLog.as_text(CrashLog.reports[_report_i])
	var font := ThemeDB.fallback_font
	var inner := box.grow(-14.0)
	var fs := 18
	while fs > 12 and font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, inner.size.x, fs).y > inner.size.y:
		fs -= 1
	_canvas.draw_multiline_string(font, inner.position + Vector2(0, font.get_ascent(fs)), text, HORIZONTAL_ALIGNMENT_LEFT, inner.size.x, fs,
		int(inner.size.y / font.get_height(fs)), Color(0.92, 0.92, 1.0))
	var x := vp.x * 0.5 - 399.0
	if _report_i > 0:
		_button("report_prev", Rect2(x, by, 90, 50), "◀", Color(0.6, 0.8, 1.0))
	if _report_i < n - 1:
		_button("report_next", Rect2(x + 708.0, by, 90, 50), "▶", Color(0.6, 0.8, 1.0))
	_button("report_copy", Rect2(x + 102.0, by, 190, 50), "Kopiert ✓" if _copied_t > 0.0 else "Kopieren", Color(1.0, 0.85, 0.35))
	_button("report_delete", Rect2(x + 304.0, by, 190, 50), "Löschen", Color(1.0, 0.45, 0.4))
	_button("reports_back", Rect2(x + 506.0, by, 190, 50), "Zurück", Color(0.4, 1.0, 0.6))


## Opens the phone's share sheet (WhatsApp etc.). Browsers only allow
## navigator.share inside a user-activation event (touchend/click/keyup), but
## Godot handles our tap one frame later on touchstart, which doesn't count.
## So the share runs right away if activation is still active, otherwise on
## the finger lifting (the same tap). No share API: copy the link instead.
const SHARE_JS := """(function(u){
  var data = {title: %s, text: %s, url: u};
  function copy(){ try { navigator.clipboard && navigator.clipboard.writeText(u); } catch(e){} }
  if (!navigator.share) { copy(); return; }
  var done = false;
  function go(){
    if (done) return; done = true;
    ['touchend','click','keyup','pointerup'].forEach(function(t){ document.removeEventListener(t, go, true); });
    try { navigator.share(data).catch(function(e){ if (e && e.name !== 'AbortError') copy(); }); } catch(e){ copy(); }
  }
  if (navigator.userActivation && navigator.userActivation.isActive) { go(); return; }
  ['touchend','click','keyup','pointerup'].forEach(function(t){ document.addEventListener(t, go, true); });
})(%s)"""


## App only: joins the room of an invite link (or bare code) that the
## player copied, e.g. from WhatsApp.
func _join_from_clipboard() -> void:
	var room := Net.room_from_text(DisplayServer.clipboard_get())
	_paste_t = 3.0
	if room == "":
		_paste_note = "Kein Einladungslink in der Zwischenablage. Link kopieren, dann nochmal."
		return
	if room == Net.code:
		_paste_note = "Das ist dein eigener Raum."
		return
	_paste_t = 0.0
	Net.leave()
	Net.url_room = room   # "Nochmal" retries this room
	Net.join(room)


func _share() -> void:
	var link := Net.invite_link()
	if OS.has_feature("web"):
		JavaScriptBridge.eval(SHARE_JS % [JSON.stringify(Lang.t("Aurem Koop")), JSON.stringify(Lang.t("Spiel mit mir Aurem!")), JSON.stringify(link)], true)
	else:
		DisplayServer.clipboard_set(link)
	_shared_t = 3.0
