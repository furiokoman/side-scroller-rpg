extends CanvasLayer
## Autoload "Updater": looks for a newer build and shows an update button.
##
## CI writes res://build_info.gd (const SHA, BUILD) before every export and
## publishes the same commit in a version.json next to the build:
##   Web:     <game url>/version.json                 (GitHub Pages)
##   Android: <release android-latest>/version.json   (GitHub release asset)
## When the published commit differs from ours, a button shows while the game
## is paused (title, pause menu). The app opens the APK download (it installs
## over the old version); the browser re-fetches the game files and reloads.
## Local runs have no build_info.gd and never check.

const BUILD_INFO := "res://build_info.gd"
const APK_URL := "https://github.com/furiokoman/side-scroller-rpg/releases/download/android-latest/spirit-clash.apk"
const APK_VERSION_URL := "https://github.com/furiokoman/side-scroller-rpg/releases/download/android-latest/version.json"
const CHECK_EVERY := 600.0   # seconds between checks

## Web: refresh the browser cache for the game files, then reload the page.
const RELOAD_JS := """(function(){
  var base = window.location.pathname.replace(/[^\\/]*$/, '');
  var files = ['', 'index.html', 'index.js', 'index.wasm', 'index.pck'];
  Promise.all(files.map(function(f){ return fetch(base + f, {cache: 'reload'}).catch(function(){}); }))
    .then(function(){ window.location.reload(); });
})()"""

var sha := ""        # this build's commit ("" = local run)
var build := 0
var version := ""    # "1.<commits on main>", same in the app and the browser
var available := false

var _http: HTTPRequest
var _wait := 3.0
var _busy := false
var _rect := Rect2()
var _canvas: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	if ResourceLoader.exists(BUILD_INFO):
		var info = load(BUILD_INFO)
		sha = String(info.SHA)
		build = int(info.BUILD)
		version = String(info.get_script_constant_map().get("VERSION", ""))
	if sha == "" or not (OS.has_feature("web") or OS.has_feature("android")):
		set_process(false)
		return
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_on_checked)
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_button)
	add_child(_canvas)


func _process(delta: float) -> void:
	# Stay the root's last child so our _input runs before the menus'
	# (input goes to the newest nodes first; stage restarts re-add the scene).
	var p := get_parent()
	if p and p.get_child(-1) != self:
		p.move_child.call_deferred(self, -1)
	_wait -= delta
	if _wait <= 0.0 and not _busy and not available:
		_wait = CHECK_EVERY
		_check()
	visible = available and get_tree().paused
	if visible:
		_canvas.queue_redraw()


## For the pause menu, e.g. "Version 1.42 (dfed189) · App".
func version_text() -> String:
	if sha == "":
		return Lang.t("Version: lokaler Build")
	var where := "App" if OS.has_feature("android") else ("Browser" if OS.has_feature("web") else "PC")
	var v := version if version != "" else "Build %d" % build
	var t := "Version %s (%s) · %s" % [v, sha.left(7), where]
	if available:
		t += Lang.t(" · Update verfügbar")
	return t


func _check() -> void:
	var url := APK_VERSION_URL
	if OS.has_feature("web"):
		var base = JavaScriptBridge.eval("window.location.origin + window.location.pathname.replace(/[^\\/]*$/, '')", true)
		if base == null:
			return
		url = String(base) + "version.json"
	url += "?t=%d" % Time.get_unix_time_from_system()
	_busy = _http.request(url) == OK


func _on_checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if data is Dictionary:
		var latest := String(data.get("sha", ""))
		available = latest != "" and latest != sha


func _label() -> String:
	var text := "Neue Version: neu laden" if OS.has_feature("web") else "Update verfügbar: herunterladen"
	return Lang.t(text) + ("  (%s)" % Gamepad.command_label("alt") if Gamepad.active else "")


func _draw_button() -> void:
	var vp := _canvas.get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var text := Lang.t(_label())
	var size := 22
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 40.0
	_rect = Rect2(vp.x - w - 16.0, 16.0, w, 52.0)
	var c := Color(0.4, 1.0, 0.6)
	var pulse := 0.25 + 0.12 * sin(Time.get_ticks_msec() * 0.005)
	_canvas.draw_rect(_rect, Color(c, pulse))
	_canvas.draw_rect(_rect, Color(c, 0.95), false, 3.0)
	var pos := Vector2(_rect.position.x + 20.0, _rect.get_center().y + 8.0)
	_canvas.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.8))
	_canvas.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var at := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		at = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		at = event.position
	if at == Vector2.INF or not _rect.has_point(at):
		return
	get_viewport().set_input_as_handled()
	start_update()


func start_update() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(RELOAD_JS, true)
	else:
		OS.shell_open(APK_URL)
