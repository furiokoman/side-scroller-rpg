extends Node
## Autoload "GameInput": registers all input actions in code.
##
## Keeping the key map here (instead of the editor's Input Map) makes it easy to
## read, diff and extend. Touch buttons (see ui/touch_button.gd) and the
## controller (see core/gamepad.gd) press the very same actions, so gameplay code never needs to know where input came from.

const GamepadScript := preload("res://scripts/core/gamepad.gd")

## action name -> list of keys, as the game ships. The player can change them on
## the options screen: `keys` holds what is really in use.
const BINDINGS := {
	"move_left":  [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump":       [KEY_SPACE],
	# Up / down: flying (once unlocked), up also aims skills.
	"fly_up":     [KEY_W, KEY_UP],
	"fly_down":   [KEY_S, KEY_DOWN],   # on a platform: drop through it
	"dash":       [KEY_SHIFT],
	"attack":     [KEY_J],
	"guard":      [KEY_E],         # block and parry
	# One key per skill (shown via SkillData.key_label)
	"skill_1":    [KEY_K],
	"skill_2":    [KEY_L],
	"skill_3":    [KEY_I],
	"skill_4":    [KEY_O],
	"skill_5":    [KEY_P],
	"potion":     [KEY_F],         # a Heiltrank from the belt
	"use":        [KEY_V],         # through a door (places/portal.gd)
	"switch_style": [KEY_Q],       # sword <-> fist
	"clones_dismiss": [KEY_X],     # all shadow clones vanish
	"ultimate":   [KEY_U],
	"skill_tree": [KEY_TAB],
	"restart":    [KEY_R],
	"pause":      [KEY_ESCAPE],
	"mute":       [KEY_T],
}


## Keys in use (same form as BINDINGS), changed by rebind() and Settings.
static var keys: Dictionary = BINDINGS.duplicate(true)
## Key code -> what is printed on it, for keys the player picked. The codes are
## positions on a US keyboard; on a German one KEY_Y is the key that says Z.
static var key_labels := {}


## Key names for the controls screen. Letters and digits need none.
const KEY_NAMES := {
	KEY_LEFT: "←", KEY_RIGHT: "→", KEY_UP: "↑", KEY_DOWN: "↓",
	KEY_SPACE: "Leertaste", KEY_SHIFT: "Shift", KEY_TAB: "Tab",
	KEY_ESCAPE: "Esc",
}


## What the touch buttons are called where it isn't the end of the action name.
const TOUCH_NAMES := {"ultimate": "U", "skill_tree": "BAUM", "guard": "BLOCK", "potion": "TRANK", "use": "GEHEN"}


## Is the player using the touch buttons right now? (A phone or Steam Deck
## with a controller has a touchscreen too, but shows the controller buttons.)
static func touch_ui() -> bool:
	return touch_device() and not GamepadScript.active


## Is this a phone or tablet, played with touch buttons instead of keys?
static func touch_device() -> bool:
	return DisplayServer.is_touchscreen_available() and not GamepadScript.on_deck


## What the button of an action is called on the device in use: controller
## button, touch button or key. Use this in every text that names a button.
static func button_name(action: String) -> String:
	if GamepadScript.active:
		return GamepadScript.label(action)
	if touch_ui():
		return touch_name(action)
	return key_name(keys[action][0])


static func touch_name(action: String) -> String:
	return TOUCH_NAMES.get(action, action.trim_prefix("skill_"))


static func key_name(code: int) -> String:
	if KEY_NAMES.has(code):
		return Lang.t(KEY_NAMES[code])
	var label: int = key_labels.get(code, KEY_NONE)
	if label == KEY_NONE and OS.has_feature("pc") and not OS.has_feature("web") and DisplayServer.get_name() != "headless":
		label = DisplayServer.keyboard_get_label_from_physical(code as Key)   # e.g. a French keyboard
	return OS.get_keycode_string(label if label != KEY_NONE else code)


## Names of the keys bound to these actions, straight from `keys`: first
## every action's main key, then the alternatives (A, D, ←, →).
func key_names(actions: Array) -> Array[String]:
	var out: Array[String] = []
	for i in 2:
		for a: String in actions:
			if i < keys[a].size():
				out.append(key_name(keys[a][i]))
	return out


## Short rumble on phones and controllers (ignored where unsupported).
func vibrate(ms: int) -> void:
	if not Settings.vibration:
		return
	if GamepadScript.active:
		Gamepad.vibrate(ms)
		return
	if DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(ms)


func _enter_tree() -> void:
	_register()


## Puts `keys` into Godot's input map.
static func _register() -> void:
	for action: String in keys:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action, 0.2)
		for code: int in keys[action]:
			var key := InputEventKey.new()
			key.physical_keycode = code as Key
			InputMap.action_add_event(action, key)


## Binds a key to an action. An action that had this key gets the old one in
## return, so no action ever loses its key.
static func rebind(action: String, slot: int, code: int, label := KEY_NONE) -> void:
	var old: int = keys[action][slot]
	for other: String in keys:
		var i: int = keys[other].find(code)
		if i >= 0:
			keys[other][i] = old
	keys[action][slot] = code
	if label != KEY_NONE:
		key_labels[code] = label
	_register()


static func reset_keys() -> void:
	keys = BINDINGS.duplicate(true)
	key_labels = {}
	_register()


## Saved keys: action -> list. Takes them only if they fit the actions of
## this version and no key is used twice; otherwise the standard stays.
static func load_keys(saved: Dictionary) -> void:
	var out: Dictionary = BINDINGS.duplicate(true)
	for action: String in saved:
		if out.has(action) and saved[action] is Array and saved[action].size() == out[action].size():
			out[action] = saved[action]
	# Saved before there were these keys: they take a free one.
	for late: Array in [["potion", KEY_F], ["use", KEY_V]]:
		if saved.is_empty() or saved.has(late[0]):
			continue
		out.erase(late[0])
		for code: int in [late[1], KEY_H, KEY_G, KEY_C, KEY_N]:
			if not out.values().any(func(l: Variant) -> bool: return l is Array and l.has(code)):
				out[late[0]] = [code]
				break
	var used := {}
	for action: String in out:
		for code: Variant in out[action]:
			if not code is int or used.has(code):
				return
			used[code] = true
	keys = out
