extends CanvasLayer
## On-screen controls for phones/tablets. Shown automatically on touch
## devices (or after the first touch). Left side: move. Right side: actions.

const TouchButton := preload("res://scripts/ui/touch_button.gd")

## action, label, radius, color, offset from the bottom-right corner
const RIGHT_BUTTONS := [
	["attack", "ATK", 70.0, Color(1.0, 0.45, 0.4), Vector2(-120, -120)],
	["jump", "JUMP", 52.0, Color(0.6, 0.9, 1.0), Vector2(-265, -85)],
	["dash", "DASH", 46.0, Color(0.6, 1.0, 0.7), Vector2(-250, -215)],
	["special_1", "K", 44.0, Color(0.5, 0.75, 1.0), Vector2(-120, -275)],
	["special_2", "L", 44.0, Color(0.85, 0.6, 1.0), Vector2(-370, -95)],
	["ultimate", "U", 40.0, Color(1.0, 0.8, 0.3), Vector2(-80, -400)],
]
const LEFT_BUTTONS := [
	["move_left", "<", 62.0, Color.WHITE, Vector2(100, -110)],
	["move_right", ">", 62.0, Color.WHITE, Vector2(250, -110)],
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


func _input(event: InputEvent) -> void:
	# A touch on a device that didn't report a touchscreen: show the controls.
	if not visible and event is InputEventScreenTouch:
		visible = true
