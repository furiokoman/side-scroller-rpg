extends Node
## Autoload "SteamBridge": the only place that talks to Steam. It uses the
## GodotSteam add-on (singleton "Steam"), which only the PC builds contain.
## Without the add-on, without an app id or without a running Steam client
## `on` stays false and the game plays exactly the same.
##
## Cloud saves need no code: Steam syncs the save folder itself (docs/STEAM.md).

## The game's id at Steam. 0 = not registered yet, Steam stays off.
const APP_ID := 0

var on := false
var _steam: Object
var _app_id := APP_ID


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	# For tests before the release, e.g. 480 (Valve's own test game).
	var env := OS.get_environment("STEAM_TEST_APP_ID")
	if env.is_valid_int():
		_app_id = env.to_int()
	start()


func start() -> void:
	if on or _app_id == 0 or not Engine.has_singleton("Steam"):
		return
	_steam = Engine.get_singleton("Steam")
	var result: Dictionary = _steam.call("steamInitEx", _app_id)
	if int(result.get("status", 1)) != 0:
		print("Steam ist aus: ", result.get("verbal", ""))
		return
	on = true
	set_process(true)
	if _steam.has_signal("overlay_toggled"):
		_steam.connect("overlay_toggled", _on_overlay)
	_sync.call_deferred()


func _process(_delta: float) -> void:
	_steam.call("run_callbacks")


func unlock(id: String) -> void:
	if on and not _there(id):
		_steam.call("setAchievement", id)
		_steam.call("storeStats")


func _there(id: String) -> bool:
	return bool((_steam.call("getAchievement", id) as Dictionary).get("achieved", false))


## Both ways: what was reached without Steam goes there, and what Steam
## already knows (another computer) counts here.
func _sync() -> void:
	var sent := false
	for a: Dictionary in AchievementData.LIST:
		if _there(a.id):
			Achievements.unlock(a.id, true)
		elif Achievements.is_done(a.id):
			_steam.call("setAchievement", a.id)
			sent = true
	if sent:
		_steam.call("storeStats")


## The Steam overlay opened over the running game: pause.
## (The add-on's signal has gained arguments over time, so take them all.)
func _on_overlay(active: bool, _user_initiated := false, _app := 0) -> void:
	var main := get_tree().current_scene
	if active and main and main.has_method("_set_paused"):
		main._set_paused(true)
