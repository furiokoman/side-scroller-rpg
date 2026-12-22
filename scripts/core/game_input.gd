extends Node
## Autoload "GameInput": registers all input actions in code.
##
## Keeping the key map here (instead of the editor's Input Map) makes it easy to
## read, diff and extend. Touch buttons (see ui/touch_button.gd) and the
## controller (see core/gamepad.gd) press the very same actions, so gameplay code never needs to know where input came from.

const GamepadScript := preload("res://scripts/core/gamepad.gd")

## action name -> list of keys
const BINDINGS := {
	"move_left":  [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump":       [KEY_SPACE],
	# Up / down: flying (once unlocked), up also aims skills.
	"fly_up":     [KEY_W, KEY_UP],
	"fly_down":   [KEY_S, KEY_DOWN],   # on a platform: drop through it
	"dash":       [KEY_SHIFT],
	"attack":     [KEY_J],
	# One key per skill (shown via SkillData.key_label)
	"skill_1":    [KEY_K],
	"skill_2":    [KEY_L],
	"skill_3":    [KEY_I],
	"skill_4":    [KEY_O],
	"skill_5":    [KEY_P],
	"skill_6":    [KEY_N],         # skill fusion slot 1
	"skill_7":    [KEY_M],         # skill fusion slot 2
	"switch_style": [KEY_Q],       # sword <-> fist
	"clones_dismiss": [KEY_X],     # all shadow clones vanish
	"ultimate":   [KEY_U],
	"skill_tree": [KEY_TAB],
	"restart":    [KEY_R],
	"pause":      [KEY_ESCAPE],
	"mute":       [KEY_T],
}


## Key names for the controls screen. Letters and digits need none.
const KEY_NAMES := {
	KEY_LEFT: "←", KEY_RIGHT: "→", KEY_UP: "↑", KEY_DOWN: "↓",
	KEY_SPACE: "Leertaste", KEY_SHIFT: "Shift", KEY_TAB: "Tab",
	KEY_ESCAPE: "Esc",
}


## What the touch buttons are called where it isn't the end of the action name.
const TOUCH_NAMES := {"ultimate": "U", "skill_tree": "BAUM"}


## Is the player using the touch buttons right now? (A phone or Steam Deck
## with a controller has a touchscreen too, but shows the controller buttons.)
static func touch_ui() -> bool:
	return DisplayServer.is_touchscreen_available() and not GamepadScript.active


## What the button of an action is called on the device in use: controller
## button, touch button or key. Use this in every text that names a button.
static func button_name(action: String) -> String:
	if GamepadScript.active:
		return GamepadScript.label(action)
	if touch_ui():
		return TOUCH_NAMES.get(action, action.trim_prefix("skill_"))
	var code: int = BINDINGS[action][0]
	return KEY_NAMES.get(code, OS.get_keycode_string(code))


## Names of the keys bound to these actions, straight from BINDINGS: first
## every action's main key, then the alternatives (A, D, ←, →).
func key_names(actions: Array) -> Array[String]:
	var out: Array[String] = []
	for i in 2:
		for a: String in actions:
			if i < BINDINGS[a].size():
				var code: int = BINDINGS[a][i]
				out.append(Lang.t(KEY_NAMES.get(code, OS.get_keycode_string(code))))
	return out


## On phones/tablets the game renders at this (smaller) base height, so
## characters, text and buttons appear ~1.5x larger than on desktop.
const TOUCH_VIEW_HEIGHT := 480


func _ready() -> void:
	if DisplayServer.is_touchscreen_available():
		var root := get_tree().root
		root.content_scale_size = Vector2i(854, TOUCH_VIEW_HEIGHT)


## Short rumble on phones and controllers (ignored where unsupported).
func vibrate(ms: int) -> void:
	if GamepadScript.active:
		Gamepad.vibrate(ms)
		return
	if DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(ms)


func _enter_tree() -> void:
	for action: String in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for code: int in BINDINGS[action]:
			var key := InputEventKey.new()
			key.physical_keycode = code as Key
			InputMap.action_add_event(action, key)
