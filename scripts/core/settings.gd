extends Node
## Autoload "Settings": everything the player sets on the options screen
## (ui/options_screen.gd). Saved in its own file, so deleting the progress
## keeps the settings.
##
##   Settings.shake                          # just read the value
##   Settings.change("shake", 0.5)           # set, apply, save
##
## New setting: add a variable, its name to SAVED (with its section in the
## file), and a row in options_screen.gd.

signal changed

const GameInputScript := preload("res://scripts/core/game_input.gd")
const GamepadScript := preload("res://scripts/core/gamepad.gd")
const SAVE_PATH := "user://settings.cfg"

const SAVED := {
	"video": ["fullscreen", "window_height", "render_height", "vsync"],
	"audio": ["volume_master", "volume_music", "volume_sfx", "muted"],
	"touch": ["touch_opacity", "touch_size", "touch_mirror"],
	"access": ["color_filter", "ui_scale", "shake", "reduce_flashes", "dim_background",
		"hold_combo", "long_texts", "vibration"],
}

## Window sizes / render resolutions by height (always 16:9 for the window).
const HEIGHTS := [720, 900, 1080, 1440, 2160]
## Base size of the layout; on phones smaller, so characters, text and buttons
## appear ~1.5x larger than on desktop.
const BASE_SIZE := Vector2(1280, 720)
const TOUCH_BASE_SIZE := Vector2(854, 480)

const COLOR_FILTERS := ["", "protan", "deutan", "tritan"]
const COLOR_SHADER := preload("res://assets/shaders/color_blind.gdshader")

# --- Video (desktop) ---
var fullscreen := false
var window_height := 720
var render_height := 0         # fullscreen: 0 = the screen's own resolution
var vsync := true
# --- Audio, 0..1 ---
var volume_master := 1.0
var volume_music := 1.0
var volume_sfx := 1.0
var muted := false
# --- Touch buttons ---
var touch_opacity := 1.0
var touch_size := 1.0
var touch_mirror := false      # moving on the right, attacking on the left
# --- Accessibility ---
var color_filter := ""         # one of COLOR_FILTERS
var ui_scale := 1.0            # menus, texts and bars; the world keeps its size
var shake := 0.5               # "Wenig": strong builds shake the picture all the time
var reduce_flashes := false
var dim_background := false
var hold_combo := false
var long_texts := false
var vibration := true

var _defaults := {}
var _filter_layer: CanvasLayer
var _render_lowered := false


## Runs before GameInput enters the tree, which then registers the saved keys.
func _enter_tree() -> void:
	# The PC version starts in fullscreen; runs from the editor stay a window.
	fullscreen = has_window() and OS.has_feature("template")
	for section: String in SAVED:
		for key: String in SAVED[section]:
			_defaults[key] = get(key)
	for bus: String in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_load()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.size_changed.connect(_apply_render_height, CONNECT_DEFERRED)
	if has_window() and (fullscreen or window_height != 720):
		_apply_window()
	_apply()


func change(key: String, value: Variant) -> void:
	set(key, value)
	if key in ["fullscreen", "window_height"]:
		_apply_window()
	_apply()
	save()


## Puts these settings back to how the game ships.
func reset(keys: Array) -> void:
	for key: String in keys:
		if get(key) != _defaults[key]:
			change(key, _defaults[key])


## A window whose size the game may change (not a browser tab or a phone).
static func has_window() -> bool:
	return OS.has_feature("pc") and not OS.has_feature("web") and DisplayServer.get_name() != "headless"


## Fullscreen can also be switched in a browser on a computer. (On phones the
## page goes fullscreen by itself with the first tap.)
static func can_fullscreen() -> bool:
	return has_window() or (OS.has_feature("web") and not DisplayServer.is_touchscreen_available())


## The real state: in a browser Esc leaves fullscreen without asking the game.
static func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## F11 and Alt+Enter: the usual keys for fullscreen on a computer.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and has_window()):
		return
	if event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed):
		get_viewport().set_input_as_handled()
		change("fullscreen", not is_fullscreen())


# ---------------------------------------------------------------------------
# Applying
# ---------------------------------------------------------------------------

func _apply() -> void:
	_apply_scale()
	if has_window():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	_set_bus("Master", 0.0 if muted else volume_master)
	_set_bus("Music", volume_music)
	_set_bus("SFX", volume_sfx)
	_apply_filter()
	changed.emit()


func _set_bus(bus: String, volume: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(i, volume <= 0.001)
	# Squared: half way on the slider sounds about half as loud.
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(volume * volume, 0.0001)))


func _apply_window() -> void:
	if not can_fullscreen():
		return
	if fullscreen != is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	if fullscreen or not has_window():
		return
	var area := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var size := Vector2i(roundi(window_height * 16.0 / 9.0), window_height)
	# A saved size can be too big for the screen of today (laptop, dock).
	if area.size.x > 0 and (size.x > area.size.x or size.y > area.size.y):
		size = Vector2i(Vector2(size) * minf(float(area.size.x) / size.x, float(area.size.y) / size.y))
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(area.position + (area.size - size) / 2)


## The size texts and menus are laid out for. A bigger ui_scale lays them out
## for a smaller screen; the camera (fx/shake_camera.gd) makes up for it.
func _apply_scale() -> void:
	var root := get_tree().root
	var touch := DisplayServer.is_touchscreen_available()
	if touch:
		ui_scale = 1.0   # the phone layout is as big as it can get
	var base := (TOUCH_BASE_SIZE if touch else BASE_SIZE) / ui_scale
	root.content_scale_size = Vector2i(base)
	_apply_render_height()


## A match on a device that can't keep up (GameFeel.light) draws no more lines
## than this: phones have screens far finer than such a fight can use.
const SAVE_LINES := 720
var save_pixels := false:
	set(v):
		if v != save_pixels:
			save_pixels = v
			_apply_render_height()


## Lower resolution in fullscreen: draws the picture smaller and lets the
## graphics card enlarge it. Godot's own "viewport" stretch mode can only draw
## at the layout size, so this sets the size right at the rendering server.
## The layout, mouse and camera notice nothing. Godot undoes it whenever the
## window changes, so it runs again then (size_changed).
func _apply_render_height() -> void:
	var root := get_tree().root
	var full := Vector2(root.size)
	var lines := render_height if has_window() and fullscreen and render_height > 0 else root.size.y
	if save_pixels:
		lines = mini(lines, SAVE_LINES)
	var on := lines < root.size.y
	if not on and not _render_lowered:
		return
	_render_lowered = on
	var k := lines / full.y if on else 1.0
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_size(rid, roundi(full.x * k), roundi(full.y * k))
	RenderingServer.viewport_set_global_canvas_transform(rid, root.get_stretch_transform().scaled(Vector2.ONE * k))
	RenderingServer.viewport_attach_to_screen(rid, Rect2(Vector2.ZERO, full), root.get_window_id())


## Color blind filter over the whole picture. Exists only while it is on:
## reading the screen back costs time on phones.
func _apply_filter() -> void:
	if color_filter == "":
		if _filter_layer:
			_filter_layer.queue_free()
			_filter_layer = null
		return
	if _filter_layer == null:
		_filter_layer = CanvasLayer.new()
		_filter_layer.layer = 120
		var rect := ColorRect.new()
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.material = ShaderMaterial.new()
		rect.material.shader = COLOR_SHADER
		_filter_layer.add_child(rect)
		add_child(_filter_layer)
	(_filter_layer.get_child(0) as ColorRect).material.set_shader_parameter("kind", COLOR_FILTERS.find(color_filter))


# ---------------------------------------------------------------------------
# File
# ---------------------------------------------------------------------------

func save() -> void:
	var cf := ConfigFile.new()
	cf.load(SAVE_PATH)   # other parts of the file (e.g. the language) stay
	for section: String in SAVED.keys() + ["keys", "key_labels", "gamepad"]:
		if cf.has_section(section):
			cf.erase_section(section)
	for section: String in SAVED:
		for key: String in SAVED[section]:
			if get(key) != _defaults[key]:
				cf.set_value(section, key, get(key))
	# Only what differs from the standard, so later changes to it still arrive.
	for action: String in GameInputScript.keys:
		if GameInputScript.keys[action] != GameInputScript.BINDINGS[action]:
			cf.set_value("keys", action, GameInputScript.keys[action])
	for code: int in GameInputScript.key_labels:
		cf.set_value("key_labels", str(code), GameInputScript.key_labels[code])
	for code: int in GamepadScript.actions:
		if GamepadScript.actions[code] != GamepadScript.BUTTONS[code][0]:
			cf.set_value("gamepad", str(code), GamepadScript.actions[code])
	cf.set_value("gamepad_layout", "version", 2)
	cf.save(SAVE_PATH)


func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	for section: String in SAVED:
		for key: String in SAVED[section]:
			var v: Variant = cf.get_value(section, key, _defaults[key])
			if typeof(v) == typeof(_defaults[key]):   # ignore broken values
				set(key, v)
	ui_scale = clampf(ui_scale, 1.0, 1.5)
	var saved_keys := {}
	if cf.has_section("keys"):
		for action: String in cf.get_section_keys("keys"):
			saved_keys[action] = cf.get_value("keys", action)
	GameInputScript.load_keys(saved_keys)
	if cf.has_section("key_labels"):
		for code: String in cf.get_section_keys("key_labels"):
			GameInputScript.key_labels[int(code)] = int(cf.get_value("key_labels", code))
	var saved_buttons := {}
	if cf.has_section("gamepad"):
		for code: String in cf.get_section_keys("gamepad"):
			saved_buttons[int(code)] = cf.get_value("gamepad", code)
	if not cf.has_section_key("gamepad_layout", "version"):
		saved_buttons = GamepadScript.from_old_layout(saved_buttons)
	GamepadScript.load_actions(saved_buttons)
