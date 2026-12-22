extends Node
## Autoload "GameInput": registers all input actions in code.
##
## Keeping the key map here (instead of the editor's Input Map) makes it easy to
## read, diff and extend. Touch buttons (see ui/touch_button.gd) press the very
## same actions, so gameplay code never needs to know where input came from.

## action name -> list of keys / mouse buttons
const BINDINGS := {
	"move_left":  [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump":       [KEY_W, KEY_SPACE],
	# Flying (once unlocked): up / down. Jump stays jump.
	"fly_up":     [KEY_UP, KEY_I],
	"fly_down":   [KEY_DOWN, KEY_S],
	"dash":       [KEY_SHIFT],
	"attack":     [KEY_J, MOUSE_BUTTON_LEFT],
	# One key per skill (see SkillData.SKILL_BUTTONS)
	"skill_1":    [KEY_1, KEY_K],
	"skill_2":    [KEY_2, KEY_L],
	"skill_3":    [KEY_3],
	"skill_4":    [KEY_4],
	"skill_5":    [KEY_5],
	"skill_6":    [KEY_6],         # skill fusion slot 1
	"skill_7":    [KEY_7],         # skill fusion slot 2
	"switch_style": [KEY_Q],       # sword <-> fist
	"clones_dismiss": [KEY_X],     # all shadow clones vanish
	"ultimate":   [KEY_U],
	"skill_tree": [KEY_TAB, KEY_B],
	"restart":    [KEY_R],
	"pause":      [KEY_ESCAPE, KEY_P],
	"mute":       [KEY_M],
}


## On phones/tablets the game renders at this (smaller) base height, so
## characters, text and buttons appear ~1.5x larger than on desktop.
const TOUCH_VIEW_HEIGHT := 480


func _ready() -> void:
	if DisplayServer.is_touchscreen_available():
		var root := get_tree().root
		root.content_scale_size = Vector2i(854, TOUCH_VIEW_HEIGHT)


## Short rumble on phones (ignored where unsupported).
func vibrate(ms: int) -> void:
	if DisplayServer.is_touchscreen_available():
		Input.vibrate_handheld(ms)


func _enter_tree() -> void:
	for action: String in BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for code: int in BINDINGS[action]:
			var ev: InputEvent
			if action == "attack" and code == MOUSE_BUTTON_LEFT:
				var mb := InputEventMouseButton.new()
				mb.button_index = MOUSE_BUTTON_LEFT
				ev = mb
			else:
				var key := InputEventKey.new()
				key.physical_keycode = code
				ev = key
			InputMap.action_add_event(action, ev)
