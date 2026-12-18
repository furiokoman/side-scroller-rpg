extends CanvasLayer
## On-screen controls for phones/tablets. Shown automatically on touch
## devices (or after the first touch). Left side: move. Right side: actions.

const TouchButton := preload("res://scripts/ui/touch_button.gd")

## action, label, radius, color, offset from the bottom-right corner.
## Sized for the 480 px tall touch layout (see GameInput.TOUCH_VIEW_HEIGHT).
## All buttons stay in the bottom ~200 px (the ground band), so they never
## cover the fighters.
const RIGHT_BUTTONS := [
	["attack", "ATK", 58.0, Color(1.0, 0.45, 0.4), Vector2(-82, -86)],
	["jump", "JUMP", 42.0, Color(0.6, 0.9, 1.0), Vector2(-200, -58)],
	["dash", "DASH", 36.0, Color(0.6, 1.0, 0.7), Vector2(-196, -158)],
	["special_1", "K", 40.0, Color(0.5, 0.75, 1.0), Vector2(-305, -62)],
	["special_2", "L", 36.0, Color(0.85, 0.6, 1.0), Vector2(-298, -160)],
	["ultimate", "U", 34.0, Color(1.0, 0.8, 0.3), Vector2(-400, -110)],
]
const LEFT_BUTTONS := [
	["move_left", "<", 54.0, Color.WHITE, Vector2(76, -80)],
	["move_right", ">", 54.0, Color.WHITE, Vector2(200, -80)],
]

var _root: Control
var _right: Array[Control] = []
var _left: Array[Control] = []


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	for d in RIGHT_BUTTONS:
		_right.append(_make(d, false))
	for d in LEFT_BUTTONS:
		_left.append(_make(d, true))
	visible = DisplayServer.is_touchscreen_available()
	get_viewport().size_changed.connect(_layout)
	_layout()


func _make(d: Array, slide: bool) -> Control:
	var b := TouchButton.new()
	b.action = d[0]
	b.label = d[1]
	b.radius = d[2]
	b.color = d[3]
	b.slide_in = slide
	b.set_meta("offset", d[4])
	_root.add_child(b)
	return b


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	for b in _right:
		var off: Vector2 = b.get_meta("offset")
		b.position = Vector2(vp.x, vp.y) + off - b.size * 0.5
	for b in _left:
		var off: Vector2 = b.get_meta("offset")
		b.position = Vector2(0, vp.y) + off - b.size * 0.5


## Lets go of every button (used when the game pauses for a level-up).
func release_all() -> void:
	for b in _right + _left:
		b.force_release()


## Shows the equipped skill and its cooldown on K / L / U.
func _process(_delta: float) -> void:
	if not visible:
		return
	var player = get_tree().get_first_node_in_group("player")
	if player == null or player.skills == null:
		return
	var sk = player.skills
	for b in _right:
		match b.action:
			"special_1":
				var ratio: float = sk.k_ready_ratio()
				if sk.charge_t >= 0.0:
					ratio = clampf(sk.charge_t, 0.0, 1.0)
				b.set_state(SkillData.SKILLS[GameState.effective_k()].name, ratio, sk.charge_t >= 1.0)
			"special_2":
				b.set_state(SkillData.SKILLS[GameState.l_skill].name, sk.l_ready_ratio(), false)
			"ultimate":
				var mode_name: String = SkillData.MODES[GameState.evolution if GameState.evolution != "" else "overdrive"].name
				b.set_state(mode_name, player.overdrive / 100.0, player.overdrive >= 100.0 and sk.mode == "")


func _input(event: InputEvent) -> void:
	# A touch on a device that didn't report a touchscreen: show the controls.
	if not visible and event is InputEventScreenTouch:
		visible = true
