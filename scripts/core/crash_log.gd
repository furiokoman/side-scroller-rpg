extends CanvasLayer
## Autoload "CrashLog": keeps a report when something goes wrong, on the
## player's own device only. Nothing is ever sent anywhere.
##
## Two kinds of reports:
##   script : an error in a game script while the game runs on. Only the
##            editor and builds exported with --export-debug notice these:
##            Godot's release templates leave the checks out. The published
##            builds are release builds, because debug ones are slower.
##   crash  : the whole game went down. While it runs, a marker holds what the
##            player was doing; a normal exit removes it. If it is still there
##            at the next start, the last run crashed. On the web the browser
##            also tells us the reason (LAST_WORDS_JS).
##
## The menus show the reports (menu_layer.gd, screen "reports"). They are in
## user://crash_reports.json, away from the save file.

const PATH := "user://crash_reports.json"
const MARKER := "user://running.json"
const MAX_REPORTS := 20      # the oldest ones go first
const MAX_KEYS := 40         # different errors noticed per run
const TRAIL := 12            # last things that happened, kept for a report
const STATE_EVERY := 1.0     # seconds between two looks at the game
const SAVE_EVERY := 10.0     # repeats of a known error are saved this often
const NOTE_TIME := 6.0

## Web: the marker lives in sessionStorage: it belongs to this tab and survives
## the tab crashing, but not being closed. It is taken away while the page is
## hidden, because phones quietly throw background tabs out.
## A crash inside the game itself (wasm trap) leaves a frozen picture, so the
## page says what happened and offers to reload.
const LAST_WORDS_JS := """(function(){
  if (window.gameCrashLog) return;
  var L = window.gameCrashLog = {mark: null, dead: false};
  function put(){ try { if (L.mark && !L.dead && !document.hidden) sessionStorage.setItem('game_running', L.mark); } catch(e){} }
  function drop(){ try { sessionStorage.removeItem('game_running'); } catch(e){} }
  L.save = function(s){ L.mark = s; put(); };
  document.addEventListener('visibilitychange', function(){ document.hidden ? drop() : put(); });
  window.addEventListener('pagehide', drop);
  window.addEventListener('pageshow', put);
  function fatal(err){
    if (L.dead || !(err instanceof WebAssembly.RuntimeError)) return;
    L.dead = true;
    drop();
    try { localStorage.setItem('game_crash', JSON.stringify({mark: L.mark, text: String(err.message), stack: String(err.stack || '').slice(0, 1500)})); } catch(e){}
    var box = document.createElement('div');
    box.style.cssText = 'position:fixed;inset:0;z-index:99;display:flex;flex-direction:column;gap:20px;align-items:center;justify-content:center;background:rgba(8,6,20,.92);color:#fff;font:20px sans-serif;text-align:center;padding:20px';
    var p = document.createElement('div');
    p.textContent = %s;
    var b = document.createElement('button');
    b.textContent = %s;
    b.style.cssText = 'font:22px sans-serif;padding:14px 30px;color:#fff;background:#234a36;border:3px solid #6f9;touch-action:manipulation';
    b.onclick = function(){ window.location.reload(); };
    box.appendChild(p); box.appendChild(b); document.body.appendChild(box);
  }
  window.addEventListener('error', function(e){ fatal(e.error); });
  window.addEventListener('unhandledrejection', function(e){ fatal(e.reason); });
})()"""
## What the last run left behind. Reading it also clears it.
const LAST_RUN_JS := """(function(){
  try {
    var c = localStorage.getItem('game_crash'), m = sessionStorage.getItem('game_running');
    localStorage.removeItem('game_crash'); sessionStorage.removeItem('game_running');
    return c || (m ? JSON.stringify({mark: m}) : '');
  } catch(e) { return ''; }
})()"""
## Browsers only allow copying during a tap; Godot handles the tap a moment
## later, so if it is too late the copy waits for the finger to lift.
const COPY_JS := """(function(t){
  var done = false;
  function go(){
    if (done) return; done = true;
    ['touchend','click','keyup','pointerup'].forEach(function(n){ document.removeEventListener(n, go, true); });
    try { navigator.clipboard.writeText(t).catch(function(){}); } catch(e){}
  }
  if (!navigator.userActivation || navigator.userActivation.isActive) { go(); return; }
  ['touchend','click','keyup','pointerup'].forEach(function(n){ document.addEventListener(n, go, true); });
})(%s)"""


## Collects Godot's error messages. Can be called from any thread, so it only
## writes them down; _process() does the rest.
class Listener extends Logger:
	var mutex := Mutex.new()
	var seen := {}               # key -> how often in this run
	var fresh: Array[Dictionary] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text := rationale if rationale != "" else code
		var key := "%s:%d %s" % [file, line, text]
		mutex.lock()
		if seen.has(key):
			seen[key] += 1
		elif seen.size() < MAX_KEYS:
			seen[key] = 1
			var stack := ""
			for b in backtraces:
				stack += b.format()
			fresh.append({"key": key, "text": text, "where": "%s (%s:%d)" % [function, file, line],
				"stack": stack, "script": error_type != ERROR_TYPE_ERROR})
		mutex.unlock()

	func take() -> Array[Dictionary]:
		mutex.lock()
		var out := fresh
		fresh = []
		mutex.unlock()
		return out

	func count(key: String) -> int:
		mutex.lock()
		var n: int = seen.get(key, 0)
		mutex.unlock()
		return n


## Newest first. See _add() for the fields.
var reports: Array[Dictionary] = []

var _listener := Listener.new()
var _open := {}              # key -> [report, repeats already counted], this run
var _trail: Array[String] = []
var _state := ""
var _state_t := 0.0
var _save_t := 0.0
var _dirty := false
var _note := ""
var _note_t := 0.0
var _canvas: Control
var _scrub_home := RegEx.create_from_string("(?i)([a-z]:)?[\\\\/](users|home)[\\\\/][^\\\\/\\s]+")
var _scrub_room := RegEx.create_from_string("raum=\\w+")


func _enter_tree() -> void:
	OS.add_logger(_listener)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 49
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_draw_note)
	add_child(_canvas)
	_load()
	_check_last_run()


func _exit_tree() -> void:
	OS.remove_logger(_listener)
	_collect()
	if _dirty:
		_save()
	_unmark()


func _notification(what: int) -> void:
	# In the background Android may end the app at any time: not a crash.
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_unmark()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_mark()


func _process(delta: float) -> void:
	_collect()
	_state_t -= delta
	if _state_t <= 0.0:
		_state_t = STATE_EVERY
		_watch()
	_save_t -= delta
	if _dirty and _save_t <= 0.0:
		_save()
	if _note_t > 0.0:
		_note_t -= delta
		_canvas.queue_redraw()


# ---------------------------------------------------------------------------
# For the menus
# ---------------------------------------------------------------------------

func has_unread() -> bool:
	return reports.any(func(r: Dictionary) -> bool: return not r.get("read", false))


func mark_read() -> void:
	_note_t = 0.0
	_canvas.queue_redraw()
	if has_unread():
		for r in reports:
			r.read = true
		_save()


func remove(i: int) -> void:
	for key: String in _open.keys():
		if is_same(_open[key][0], reports[i]):
			_open.erase(key)
	reports.remove_at(i)
	_save()


func copy(i: int) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(COPY_JS % JSON.stringify(as_text(reports[i])), true)
	else:
		DisplayServer.clipboard_set(as_text(reports[i]))


func title_of(r: Dictionary) -> String:
	return Lang.t("Spiel abgestürzt") if r.kind == "crash" else Lang.t("Fehler im Spiel")


func as_text(r: Dictionary) -> String:
	var n := int(r.count)
	var lines: Array[String] = ["%s · %s%s" % [title_of(r), r.time, Lang.t(" · %d-mal") % n if n > 1 else ""], Lang.t(String(r.text))]
	for field: Array in [["where", "Stelle"], ["state", "Spielstand"], ["version", ""], ["system", "Gerät"]]:
		if String(r[field[0]]) != "":
			lines.append((Lang.t(field[1]) + ": " if field[1] != "" else "") + String(r[field[0]]))
	if String(r.stack) != "":
		lines.append(String(r.stack).strip_edges())
	if not (r.trail as Array).is_empty():
		lines.append(Lang.t("Davor:"))
		for t: String in r.trail:
			lines.append("  " + t)
	return "\n".join(lines)


# ---------------------------------------------------------------------------
# Script errors
# ---------------------------------------------------------------------------

func _collect() -> void:
	for e in _listener.take():
		if e.script:
			_on_script_error(e)
		else:
			# Godot's own messages (no network, ...) are mostly harmless:
			# only worth knowing if something worse follows.
			_remember("Meldung: " + String(e.text).left(160))
	for key: String in _open:
		var entry: Array = _open[key]
		var n := _listener.count(key)
		if n > entry[1]:
			entry[0].count = int(entry[0].count) + n - entry[1]
			entry[1] = n
			_dirty = true


func _on_script_error(e: Dictionary) -> void:
	var version := Updater.version_text()
	# The same error in the same version: one report that counts.
	for r in reports:
		if r.get("key", "") == e.key and r.version == version:
			_open[e.key] = [r, 0]
			return
	var r := _add({"kind": "script", "key": e.key, "text": e.text, "where": e.where, "stack": e.stack,
		"state": _describe(), "version": version, "trail": _trail.duplicate()})
	_open[e.key] = [r, 1]
	_remember("Fehler: " + String(e.text).left(160))
	if _note_t <= 0.0:
		_note = Lang.t("Ein Fehler wurde gespeichert (Optionen, dann Fehlerberichte)")
		_note_t = NOTE_TIME


## Missing fields stay empty.
func _add(fields: Dictionary) -> Dictionary:
	var r := {"kind": "script", "key": "", "text": "", "where": "", "stack": "", "state": "", "version": "",
		"system": _system(), "trail": [], "count": 1, "read": false,
		"time": Time.get_datetime_string_from_system(false, true).left(16)}
	r.merge(fields, true)
	for f: String in ["text", "where", "stack"]:
		r[f] = _scrub(String(r[f]))
	r.trail = (r.trail as Array).map(func(t: Variant) -> String: return _scrub(String(t)))
	reports.push_front(r)
	if reports.size() > MAX_REPORTS:
		reports.resize(MAX_REPORTS)
	_save()
	return r


## Takes out what could point to a person: the user name in a folder path and
## the co-op room code.
func _scrub(text: String) -> String:
	return _scrub_room.sub(_scrub_home.sub(text, "~", true), "raum=...", true)


func _system() -> String:
	var parts: Array[String] = [OS.get_name()]
	if OS.has_feature("web"):
		parts.append(str(JavaScriptBridge.eval("navigator.userAgent", true)))
	else:
		parts.append(OS.get_model_name())
	parts.append(RenderingServer.get_video_adapter_name())
	parts.append("%d x %d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y])
	return " · ".join(parts.filter(func(p: String) -> bool: return p != "" and p != "GenericDevice"))


# ---------------------------------------------------------------------------
# What the player is doing
# ---------------------------------------------------------------------------

func _watch() -> void:
	var now := _describe()
	if now == _state:
		return
	_state = now
	_remember(now)
	_mark()


func _remember(text: String) -> void:
	var s := Time.get_ticks_msec() / 1000
	_trail.append("%02d:%02d %s" % [s / 60, s % 60, text])
	if _trail.size() > TRAIL:
		_trail.pop_front()


## Not translated: this part is for whoever fixes the error.
## E.g. "Stage 3 · PLAYING · 2 Gruppen besiegt". Read-only and careful: the error may
## have left the scene half built.
func _describe() -> String:
	var parts: Array[String] = ["Stage %d" % GameState.stage, "Level %d" % GameState.level]
	var main := get_tree().current_scene
	if is_instance_valid(main) and main.is_node_ready() and main.get("mode") != null:
		parts.append(String(main.GameMode.keys()[main.mode]))
		if main.menu.screen != "":
			parts.append("Menü " + main.menu.screen)
		if MapGen.cleared > 0:
			parts.append("%d Gruppen besiegt" % MapGen.cleared)
		if is_instance_valid(main.hud.boss):
			parts.append("Boss " + String(main.hud.boss.display_name))
		if is_instance_valid(main.player) and main.player.skills.mode != "":
			parts.append("Evolution " + String(main.player.skills.mode))
	if Net.is_coop():
		parts.append("Koop")
	return " · ".join(parts)


# ---------------------------------------------------------------------------
# Crash of the whole game
# ---------------------------------------------------------------------------

## In the editor the stop button would count as a crash.
func _marks() -> bool:
	return not OS.has_feature("editor")


func _mark() -> void:
	if not _marks():
		return
	var text := JSON.stringify({"state": _state, "version": Updater.version_text(), "trail": _trail})
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.gameCrashLog && window.gameCrashLog.save(%s)" % JSON.stringify(text), true)
		return
	var f := FileAccess.open(MARKER, FileAccess.WRITE)
	if f:
		f.store_string(text)


func _unmark() -> void:
	if _marks() and not OS.has_feature("web") and FileAccess.file_exists(MARKER):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(MARKER))


func _check_last_run() -> void:
	if not _marks():
		return
	if OS.has_feature("web"):
		var left := str(JavaScriptBridge.eval(LAST_RUN_JS, true))
		JavaScriptBridge.eval(LAST_WORDS_JS % [
			JSON.stringify(Lang.t("Das Spiel ist abgestürzt. Dein zuletzt gespeicherter Fortschritt bleibt erhalten.")),
			JSON.stringify(Lang.t("Neu laden"))], true)
		var data: Variant = _parse(left)
		if data is Dictionary:
			on_crash_found(str(data.get("mark", "")), str(data.get("text", "")), str(data.get("stack", "")))
	elif FileAccess.file_exists(MARKER):
		var mark := FileAccess.get_file_as_string(MARKER)
		_unmark()
		on_crash_found(mark)


## Turns the marker of the last run into a report.
func on_crash_found(mark: String, text := "", stack := "") -> void:
	var data: Variant = _parse(mark)
	var m: Dictionary = data if data is Dictionary else {}
	var trail: Variant = m.get("trail", [])
	_add({"kind": "crash", "text": text if text != "" else "Das Spiel wurde beim letzten Mal unerwartet beendet.",
		"stack": stack, "state": str(m.get("state", "")), "version": str(m.get("version", "")),
		"trail": trail if trail is Array else []})


# ---------------------------------------------------------------------------
# File
# ---------------------------------------------------------------------------

## JSON.parse_string() would log an error for a broken file.
func _parse(text: String) -> Variant:
	var json := JSON.new()
	return json.data if text != "" and json.parse(text) == OK else null


func _load() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var data: Variant = _parse(FileAccess.get_file_as_string(PATH))
	if not data is Array:
		return
	for r: Variant in data:
		if r is Dictionary and r.has_all(["kind", "text", "where", "stack", "state", "version", "system", "trail", "count", "time"]) and r.trail is Array:
			reports.append(r)


func _save() -> void:
	_dirty = false
	_save_t = SAVE_EVERY
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(reports))


# ---------------------------------------------------------------------------
# Note at the bottom of the screen
# ---------------------------------------------------------------------------

func _draw_note() -> void:
	if _note_t <= 0.0:
		return
	var vp := _canvas.get_viewport_rect().size
	var font := ThemeDB.fallback_font
	var a := clampf(_note_t, 0.0, 1.0)
	var w := font.get_string_size(_note, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var rect := Rect2((vp.x - w) * 0.5 - 14.0, vp.y - 40.0, w + 28.0, 30.0)
	_canvas.draw_rect(rect, Color(0.05, 0.02, 0.05, 0.75 * a))
	_canvas.draw_rect(rect, Color(1.0, 0.6, 0.4, 0.7 * a), false, 2.0)
	_canvas.draw_string(font, rect.position + Vector2(14.0, 21.0), _note, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, a))
