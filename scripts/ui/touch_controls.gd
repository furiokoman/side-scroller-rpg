extends CanvasLayer
## On-screen controls for phones/tablets. Shown automatically on touch
## devices (or after the first touch). Left side: move. Right side: actions.

const TouchButton := preload("res://scripts/ui/touch_button.gd")

## action, label, radius, color, offset from the bottom-right corner.
## Sized for the 480 px tall touch layout (see Settings.TOUCH_BASE_SIZE).
## All buttons stay in the bottom ~200 px (the ground band), so they never
## cover the fighters.
const RIGHT_BUTTONS := [
	["attack", "ATK", 58.0, Color(1.0, 0.45, 0.4), Vector2(-82, -86)],
	["jump", "JUMP", 42.0, Color(0.6, 0.9, 1.0), Vector2(-200, -58)],
	["dash", "DASH", 36.0, Color(0.6, 1.0, 0.7), Vector2(-196, -158)],
	["ultimate", "U", 28.0, Color(1.0, 0.8, 0.3), Vector2(-84, -188)],
	# Skill buttons 1-5 (only shown once learned), two rows.
	["skill_1", "1", 30.0, Color(0.5, 0.75, 1.0), Vector2(-292, -50)],
	["skill_2", "2", 30.0, Color(0.5, 0.75, 1.0), Vector2(-362, -50)],
	["skill_3", "3", 30.0, Color(0.5, 0.75, 1.0), Vector2(-432, -50)],
	["skill_4", "4", 30.0, Color(0.5, 0.75, 1.0), Vector2(-300, -126)],
	["skill_5", "5", 30.0, Color(0.5, 0.75, 1.0), Vector2(-370, -126)],
	# Block and parry.
	["guard", "BLOCK", 32.0, Color(0.75, 0.88, 1.0), Vector2(-152, -216)],
	# A Heiltrank from the belt.
	["potion", "TRANK", 26.0, Color(0.5, 1.0, 0.6), Vector2(-440, -126)],
	# Only while standing at an open door.
	["use", "GEHEN", 34.0, Color(1.0, 0.85, 0.4), Vector2(-244, -224)],
	# Top right, next to the pause button (positive y = from the top).
	["skill_tree", "BAUM", 26.0, Color(1.0, 0.85, 0.35), Vector2(-104, 36)],
	["switch_style", "STIL", 26.0, Color(1.0, 0.6, 0.35), Vector2(-166, 36)],
	# Only while shadow clones are out: all of them vanish.
	["clones_dismiss", "AUF", 24.0, Color(0.9, 0.9, 1.0), Vector2(-228, 36)],
]
const LEFT_BUTTONS := [
	["move_left", "<", 54.0, Color.WHITE, Vector2(76, -80)],
	["move_right", ">", 54.0, Color.WHITE, Vector2(200, -80)],
	# Aim skills up / down and fly. Shown once there is something to aim or
	# flying is unlocked; ↓ also shows up on platforms (drop through).
	["fly_up", "↑", 38.0, Color(0.6, 0.9, 1.0), Vector2(92, -198)],
	["fly_down", "↓", 38.0, Color(0.6, 0.9, 1.0), Vector2(184, -198)],
]

## Width of the LEFT_BUTTONS block with its margins.
const LEFT_BLOCK_W := 276.0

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
	visible = GameInput.touch_ui()
	Gamepad.device_changed.connect(func() -> void:
		release_all()
		visible = GameInput.touch_ui())
	get_viewport().size_changed.connect(_layout)
	Settings.changed.connect(_layout)
	_layout()


func _make(d: Array, slide: bool) -> Control:
	var b := TouchButton.new()
	b.action = d[0]
	b.label = d[1]
	b.radius = d[2]
	b.set_meta("radius", d[2])
	b.color = d[3]
	b.slide_in = slide
	b.side_moves = String(d[0]).begins_with("fly_")
	b.set_meta("offset", d[4])
	_root.add_child(b)
	return b


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	_root.modulate.a = Settings.touch_opacity
	for b in _right + _left:
		b.set_radius(b.get_meta("radius") * Settings.touch_size)
	for b in _right:
		var off: Vector2 = b.get_meta("offset")
		var base := Vector2(vp.x, 0.0 if off.y > 0.0 else vp.y)
		b.position = base + off - b.size * 0.5
	for b in _left:
		var off: Vector2 = b.get_meta("offset")
		b.position = Vector2(0, vp.y) + off - b.size * 0.5
	if Settings.touch_mirror:
		for b in _right:
			if b.get_meta("offset").y < 0.0:   # the row at the top stays
				b.position.x = vp.x - b.position.x - b.size.x
		for b in _left:   # moved over as a block: ← stays left of →
			b.position.x += vp.x - LEFT_BLOCK_W


## The button of an action (null = there is none).
func button(action: String) -> Control:
	for b in _right + _left:
		if b.action == action:
			return b
	return null


## Hides the buttons behind a menu. `visible` stays "touch is in use".
func set_shown(on: bool) -> void:
	_root.visible = on


## Something new in the Skilltree (set by main.gd).
var tree_news := false


## Lets go of every button (used when the game pauses).
func release_all() -> void:
	for b in _right + _left:
		b.force_release()


## Shows learned skills with their cooldowns, U and "NEU" on the Skilltree button.
func _process(_delta: float) -> void:
	if not visible:
		return
	var player = get_tree().get_first_node_in_group("player")
	if player == null or player.skills == null:
		return
	var sk = player.skills
	var can_fly := GameState.prof_level("flight") >= MasteryData.FLIGHT_LEVEL
	var can_aim := can_aim_skill()
	for b in _left:
		if b.action == "fly_up":
			b.visible = can_fly or can_aim
		elif b.action == "fly_down":
			# Also drops through the platform you stand on.
			b.visible = can_fly or can_aim or player.can_drop()
	for b in _right:
		var a: String = b.action
		if a == "attack":
			b.set_sealed(SealData.shown(player.my_style()), SealData.glow(player.my_style()))
		if a == "guard":
			if player.guard:
				b.set_state("", player.guard.posture / VersusData.POSTURE, false)
		elif a == "potion":
			b.visible = not VersusData.on() and not StageData.peaceful()
			b.set_state("%d / %d" % [Economy.state().potions, Economy.belt()], 1.0 if Economy.state().potions > 0 else 0.0, Economy.state().potions > 0 and player.hp < player.stats.max_hp * 0.35)
		elif a == "use":
			var here := is_instance_valid(player.door)
			if b.visible and not here:
				b.force_release()
			b.visible = here
			b.set_state("", 1.0, true)
		elif a == "ultimate":
			b.visible = GameState.evolution != ""
			var label := SkillData.evo_name(GameState.evolution)
			if sk.ssj_stage > 0:
				label = MasteryData.SSJ_STAGES[sk.ssj_stage - 1].short
			b.set_state(label, player.overdrive / 100.0, player.overdrive >= 100.0 and sk.mode == "" and not sk.forms_shown_sealed())
			b.set_sealed(sk.forms_shown_sealed(), 0.0)
		elif a == "clones_dismiss":
			b.visible = not player.clones.is_empty()
			if b.visible:
				b.set_state(Lang.t("%d Klone") % player.clones.size(), 1.0, false)
		elif a == "switch_style":
			b.set_state("Faust" if GameState.style == "fist" else "Schwert", 1.0, false)
		elif a == "skill_tree":
			b.visible = not VersusData.on()
			b.set_state("NEU" if tree_news else "", 1.0, tree_news)
		elif a.begins_with("skill_"):
			var skill := _skill_for(a)
			b.visible = GameState.has_skill(skill)
			if not b.visible:
				continue
			var ratio: float = sk.ready_ratio(skill)
			var charging: bool = sk.charge_t >= 0.0 and sk.charge_skill == skill
			if charging:
				ratio = fposmod(sk.charge_t, 1.0)
			b.color = _skill_color(a)
			b.set_sealed(SealData.shown(skill), SealData.glow(skill))
			b.set_state(("x%.1f" % sk.charge_power()) if charging else SkillData.short_name(skill), ratio, charging and sk.charge_t >= 1.0)


## Has the player learned a skill that can be aimed?
static func can_aim_skill() -> bool:
	return SkillData.SKILL_BUTTONS.any(func(b: Array) -> bool:
		return b[0] in SkillData.AIMED_SKILLS and GameState.has_skill(b[1]))


func _skill_color(action: String) -> Color:
	for d: Array in SkillData.SKILL_BUTTONS:
		if d[0] == action:
			return SkillData.PATHS[d[2]].color
	return Color.WHITE


func _skill_for(action: String) -> String:
	for d: Array in SkillData.SKILL_BUTTONS:
		if d[0] == action:
			return d[1]
	return ""


func _input(event: InputEvent) -> void:
	# A touch on a device that didn't report a touchscreen: show the controls.
	if not visible and event is InputEventScreenTouch and not Gamepad.on_deck:
		visible = true
