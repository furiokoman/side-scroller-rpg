extends Node
## Autoload "Gamepad": controller support (Xbox, PlayStation, Switch, Steam Deck).
##
## While playing, buttons and the left stick press the very same actions as
## the keyboard (see BUTTONS and GameInput.BINDINGS), so gameplay code never
## knows where input came from. While a menu is open they become menu commands
## instead ("up", "ok", "back", ...) and go to `ui` (main.gd), so confirming a
## menu never makes the character jump as well.
##
## `active` is true while the controller is the last device used. Texts then
## name its buttons (label) and the touch buttons hide.
##
## Steam Deck: its built-in controls are a controller like any other, with the
## same layout. It counts as the device in use from the start, and only a real
## key changes that: its trackpads and screen send clicks and touches too.
## Steam can be set to send keys instead of buttons; the game then sees no
## controller at all and can only say so (steam_sends_keys).

signal device_changed

## Triggers are axes; here they get button codes of their own.
const TRIGGER_L := 100
const TRIGGER_R := 101

## button -> [action while playing ("" = free), command in menus]. The actions are how the
## game ships; `actions` holds what the player made of them.
const BUTTONS := {
	JOY_BUTTON_A: ["jump", "ok"],
	JOY_BUTTON_B: ["dash", "back"],
	JOY_BUTTON_X: ["attack", ""],
	JOY_BUTTON_Y: ["ultimate", "alt"],
	JOY_BUTTON_RIGHT_SHOULDER: ["skill_1", "next"],
	TRIGGER_R: ["skill_2", ""],
	JOY_BUTTON_LEFT_SHOULDER: ["skill_3", "prev"],
	TRIGGER_L: ["guard", ""],
	JOY_BUTTON_DPAD_UP: ["skill_4", "up"],
	JOY_BUTTON_DPAD_LEFT: ["potion", "left"],
	JOY_BUTTON_DPAD_RIGHT: ["use", "right"],
	JOY_BUTTON_DPAD_DOWN: ["clones_dismiss", "down"],
	JOY_BUTTON_RIGHT_STICK: ["switch_style", ""],
	JOY_BUTTON_LEFT_STICK: ["skill_5", ""],
	JOY_BUTTON_BACK: ["skill_tree", "tree"],
	JOY_BUTTON_START: ["pause", "start"],
}

## These keep their job: without them no menu could be reached.
const FIXED := [JOY_BUTTON_BACK, JOY_BUTTON_START]
## button -> action in use, changed by rebind() and Settings.
static var actions: Dictionary = default_actions()

## What the buttons are called, per controller family. A / B / X / Y are
## positions in Godot (A = bottom), so Nintendo's swapped letters differ.
const NAMES := {
	"xbox": {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", TRIGGER_L: "LT", TRIGGER_R: "RT",
		JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS", JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu"},
	"playstation": {JOY_BUTTON_A: "✕", JOY_BUTTON_B: "○", JOY_BUTTON_X: "□", JOY_BUTTON_Y: "△",
		JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1", TRIGGER_L: "L2", TRIGGER_R: "R2",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_BACK: "Share", JOY_BUTTON_START: "Options"},
	"nintendo": {JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X",
		JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R", TRIGGER_L: "ZL", TRIGGER_R: "ZR",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_BACK: "-", JOY_BUTTON_START: "+"},
	"deck": {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1", TRIGGER_L: "L2", TRIGGER_R: "R2",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu"},
}
const DPAD_NAMES := {
	JOY_BUTTON_DPAD_UP: "✚↑", JOY_BUTTON_DPAD_DOWN: "✚↓",
	JOY_BUTTON_DPAD_LEFT: "✚←", JOY_BUTTON_DPAD_RIGHT: "✚→",
}
## Actions on the left stick.
const STICK_NAMES := {
	"move_left": "Stick ←", "move_right": "Stick →", "fly_up": "Stick ↑", "fly_down": "Stick ↓",
}

const STICK_ON := 0.45       # how far the stick must tilt ...
const STICK_OFF := 0.32      # ... and where it counts as let go
## Share of the tilt that must point sideways / up or down. Up and down need
## more, so running with a sloppy thumb doesn't drop through platforms.
const SIDE_SHARE := 0.38
const VERTICAL_SHARE := 0.5
const TRIGGER_ON := 0.4
const TRIGGER_OFF := 0.25
## Held direction in menus: first repeat after, then every (seconds).
const REPEAT_FIRST := 0.4
const REPEAT_NEXT := 0.11

## Static, so data scripts can read them without the autoload.
static var active := false
static var family := "xbox"
static var on_deck := is_steam_deck()

var device := 0
var _button_seen := false    # any controller input since the start
var _key_seen := false
## Gets the menu commands: pad_menu_open() -> bool, pad_command(cmd) -> bool
## (false = not for a menu). Set by main.gd.
var ui: Node

## While set, the next button goes here (code) instead of doing its job:
## the options screen waits for the button to bind.
var capture := Callable()

var _held := {}              # button code -> action it presses
var _stick := {}             # device -> Vector2
var _stick_acts: Array[String] = []
var _stick_on := false
var _triggers := {}          # [device, code] -> true while pressed
var _nav := ""               # held menu direction
var _nav_button := false     # ... held on the D-pad (else the stick)
var _nav_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_connection_changed)
	if on_deck:
		active = true
		family = "deck"


## Steam sets the variable for what it starts; the board name also works for
## a game started from the desktop.
static func is_steam_deck() -> bool:
	if not OS.has_feature("linux"):
		return false
	if OS.get_environment("SteamDeck") == "1":
		return true
	var board := FileAccess.open("/sys/devices/virtual/dmi/id/product_name", FileAccess.READ)
	return board != null and board.get_line().strip_edges() in ["Jupiter", "Galileo"]


## Steam Deck set to a keyboard layout: keys arrive, but never a button.
func steam_sends_keys() -> bool:
	return on_deck and _key_seen and not _button_seen


## Name of the button for an action on the current controller.
static func label(action: String) -> String:
	if STICK_NAMES.has(action):
		return STICK_NAMES[action]
	for code: int in actions:
		if actions[code] == action:
			return _button_name(code)
	return ""


static func default_actions() -> Dictionary:
	var out := {}
	for code: int in BUTTONS:
		out[code] = BUTTONS[code][0]
	return out


## Button an action is on (-1 = none).
static func button_of(action: String) -> int:
	var code: Variant = actions.find_key(action)
	return -1 if code == null else int(code)


## Puts an action on a button; the action that was there moves to the old one.
static func rebind(action: String, code: int) -> void:
	var old := button_of(action)
	if old < 0 or code in FIXED or old in FIXED or not actions.has(code):
		return
	actions[old] = actions[code]
	actions[code] = action


## Saved buttons: code -> action. Only a complete swap is taken over.
static func load_actions(saved: Dictionary) -> void:
	var out := default_actions()
	for code: int in saved:
		if out.has(code) and code not in FIXED:
			# (An action that is gone leaves its button free.)
			out[code] = saved[code] if GameInput.BINDINGS.has(saved[code]) else ""
	# Saved before there were these: they take a button that is free.
	for late: Array in [["potion", JOY_BUTTON_DPAD_LEFT], ["use", JOY_BUTTON_DPAD_RIGHT]]:
		if saved.is_empty() or saved.values().has(late[0]):
			continue
		out[late[1]] = out[late[1]] if saved.has(late[1]) else ""
		for code: int in [late[1]] + out.keys():
			if not GameInput.BINDINGS.has(out[code]):
				out[code] = late[0]
				break
	var want := default_actions().values()
	var got := out.values()
	want.sort()
	got.sort()
	if want == got:
		actions = out


## Buttons saved before blocking came to the story: until then Wille der Wacht
## was on the left trigger and blocking on the stick. Whoever left those two
## alone gets the new places, the rest stays as the player had it.
static func from_old_layout(saved: Dictionary) -> Dictionary:
	if saved.is_empty():
		return saved
	var out := {TRIGGER_L: "skill_5", JOY_BUTTON_LEFT_STICK: "guard"}
	out.merge(saved, true)
	if out[TRIGGER_L] == "skill_5" and out[JOY_BUTTON_LEFT_STICK] == "guard":
		out[TRIGGER_L] = "guard"
		out[JOY_BUTTON_LEFT_STICK] = "skill_5"
	return out


## Name of the button for a menu command ("ok", "back", ...).
static func command_label(cmd: String) -> String:
	for code: int in BUTTONS:
		if BUTTONS[code][1] == cmd:
			return _button_name(code)
	return ""


static func _button_name(code: int) -> String:
	return DPAD_NAMES[code] if DPAD_NAMES.has(code) else NAMES[family][code]


static func family_of(joy_name: String) -> String:
	var n := joy_name.to_lower()
	# On the Deck, Steam can pass its controls on as a virtual Xbox controller.
	if n.contains("steam deck") or (on_deck and (n == "" or n.contains("steam") or n.contains("x-box 360 pad"))):
		return "deck"
	for key: String in ["playstation", "dualshock", "dualsense", "sony", "ps3", "ps4", "ps5"]:
		if n.contains(key):
			return "playstation"
	# Browsers report "Wireless Controller (... Vendor: 054c ...)" for Sony.
	if n.contains("054c") or n == "wireless controller":
		return "playstation"
	for key: String in ["nintendo", "switch", "joy-con", "joycon", "057e"]:
		if n.contains(key):
			return "nintendo"
	return "xbox"


func vibrate(ms: int) -> void:
	Input.start_joy_vibration(device, 0.35, 0.6, ms / 1000.0)


## Lets go of everything (when the game pauses). A stick that is still tilted
## presses again once the game goes on.
func release_all() -> void:
	for code: int in _held:
		Input.action_release(_held[code])
	_held.clear()
	_set_stick_actions([])


func _menu_open() -> bool:
	return is_instance_valid(ui) and ui.pad_menu_open()


func _set_active(on: bool, from_device := 0) -> void:
	if on:
		_button_seen = true
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		var fam := family_of(Input.get_joy_name(from_device))
		device = from_device
		if active and fam == family:
			return
		family = fam
	elif not active:
		return
	active = on
	device_changed.emit()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		if event.pressed:
			_set_active(true, event.device)
			_down(event.button_index)
		else:
			_up(event.button_index)
	elif event is InputEventJoypadMotion:
		match event.axis:
			JOY_AXIS_TRIGGER_LEFT:
				_trigger(event, TRIGGER_L)
			JOY_AXIS_TRIGGER_RIGHT:
				_trigger(event, TRIGGER_R)
			JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
				var v: Vector2 = _stick.get(event.device, Vector2.ZERO)
				v[0 if event.axis == JOY_AXIS_LEFT_X else 1] = event.axis_value
				_stick[event.device] = v
				if v.length() > STICK_ON:
					_set_active(true, event.device)
	elif event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN and event.relative.length() > 2.0:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_key_seen = _key_seen or event is InputEventKey
		if event is InputEventKey or not on_deck:
			_set_active(false)


func _trigger(event: InputEventJoypadMotion, code: int) -> void:
	var key := [event.device, code]
	if not _triggers.has(key) and event.axis_value > TRIGGER_ON:
		_triggers[key] = true
		_set_active(true, event.device)
		_down(code)
	elif _triggers.has(key) and event.axis_value < TRIGGER_OFF:
		_triggers.erase(key)
		_up(code)


func _down(code: int) -> void:
	if not BUTTONS.has(code):
		return
	if capture.is_valid():
		capture.call(code)
		return
	var cmd: String = BUTTONS[code][1]
	if is_instance_valid(ui) and ui.pad_command(cmd):
		if cmd in ["up", "down", "left", "right"]:
			_nav = cmd
			_nav_button = true
			_nav_t = REPEAT_FIRST
		return
	if actions[code] == "":
		return
	_held[code] = actions[code]
	Input.action_press(_held[code])


func _up(code: int) -> void:
	if _held.has(code):
		Input.action_release(_held[code])
		_held.erase(code)
	if _nav_button and BUTTONS.has(code) and BUTTONS[code][1] == _nav:
		_nav = ""


func _process(delta: float) -> void:
	# Several controllers: the one tilted furthest counts.
	var v := Vector2.ZERO
	for d: int in _stick:
		if _stick[d].length() > v.length():
			v = _stick[d]
	_stick_on = v.length() > (STICK_OFF if _stick_on else STICK_ON)
	if _menu_open():
		_set_stick_actions([])
		_menu_stick(v, delta)
		return
	_nav = ""
	var acts: Array[String] = []
	if _stick_on:
		var n := v.normalized()
		if absf(n.x) > SIDE_SHARE:
			acts.append("move_right" if n.x > 0.0 else "move_left")
		if absf(n.y) > VERTICAL_SHARE:
			acts.append("fly_down" if n.y > 0.0 else "fly_up")
	_set_stick_actions(acts)


func _set_stick_actions(acts: Array[String]) -> void:
	for a in _stick_acts:
		if a not in acts:
			Input.action_release(a)
	for a in acts:
		if a not in _stick_acts:
			Input.action_press(a)
	_stick_acts = acts


## Stick as arrow keys, and repeats of a held direction.
func _menu_stick(v: Vector2, delta: float) -> void:
	if not (_nav != "" and _nav_button):
		var dir := ""
		if _stick_on:
			if absf(v.x) > absf(v.y):
				dir = "right" if v.x > 0.0 else "left"
			else:
				dir = "down" if v.y > 0.0 else "up"
		if dir != _nav:
			_nav = dir
			_nav_button = false
			_nav_t = REPEAT_FIRST
			if dir != "":
				ui.pad_command(dir)
			return
	if _nav == "":
		return
	_nav_t -= delta
	if _nav_t <= 0.0:
		_nav_t = REPEAT_NEXT
		ui.pad_command(_nav)


## Controller unplugged or out of battery in the middle of a fight: pause.
func _on_connection_changed(dev: int, connected: bool) -> void:
	if connected:
		return
	_stick.erase(dev)
	_triggers.clear()
	_nav = ""
	release_all()
	if active and dev == device:
		if is_instance_valid(ui) and not ui.pad_menu_open():
			ui.pad_command("start")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if not on_deck:   # a second controller went away: the Deck's own are left
			_set_active(false)


# ---------------------------------------------------------------------------
# Tools for menus drawn as rectangles
# ---------------------------------------------------------------------------

## The rectangle next to `from` in a direction ("up" ...): its id, or `from`
## if there is none. rects = id -> Rect2.
## Left / right stay in the same row, up / down always leave it. Where there
## are no rows (Skilltree), `slope` lets left / right climb a little: 0.5 =
## half as far up or down as sideways.
static func neighbor(rects: Dictionary, from: String, cmd: String, slope := 0.0) -> String:
	if not rects.has(from):
		return from if rects.is_empty() else String(rects.keys()[0])
	var a: Rect2 = rects[from]
	var sideways := cmd in ["left", "right"]
	var axis := 0 if sideways else 1
	var side := 1 - axis
	var sgn := 1.0 if cmd in ["right", "down"] else -1.0
	var best := from
	var best_d := INF
	for id: String in rects:
		var b: Rect2 = rects[id]
		var to := b.get_center() - a.get_center()
		var along: float = to[axis] * sgn
		if along <= 1.0:
			continue
		if same_row(a, b) != sideways and not (sideways and absf(to.y) <= along * slope):
			continue
		# How far apart they are sideways (0 = they overlap).
		var gap: float = maxf(0.0, maxf(b.position[side] - a.end[side], a.position[side] - b.end[side]))
		var d: float = along + gap * 2.0 + absf(to[side]) * 0.1
		if d < best_d:
			best_d = d
			best = id
	return best


## Do two rectangles stand side by side? At least half of the lower one has to
## be at the height of the other.
static func same_row(a: Rect2, b: Rect2) -> bool:
	return minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y) >= minf(a.size.y, b.size.y) * 0.5


## White frame around the selected button.
static func draw_focus(canvas: CanvasItem, rect: Rect2) -> void:
	var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.008)
	canvas.draw_rect(rect.grow(5.0), Color(0, 0, 0, 0.6), false, 6.0)
	canvas.draw_rect(rect.grow(5.0), Color(1, 1, 1, pulse), false, 3.0)
