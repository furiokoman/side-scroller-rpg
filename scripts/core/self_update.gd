class_name SelfUpdate
extends Node
## Keeps the PC version (Windows, Linux) up to date. Child of the autoload
## "Updater", which finds out that there is a newer build.
##
##   1. download() loads the zip of the new build in the background, next to
##      the running game ("aurem.exe.download"), and checks its SHA-256.
##   2. A thread unpacks the game from it to "aurem.exe.new".
##   3. When the game closes, the new file takes the place of the old one. A
##      running program can't be overwritten on Windows, but it can be renamed:
##      the old one becomes "aurem.exe.old" and is deleted by the next start.
##      This has to wait for the very end, because the running game still
##      reads its own data from that file.
##
## If the game may not write to its folder, `state` becomes MANUAL and the
## button opens the download in the browser instead.

enum State { IDLE, LOADING, READY, MANUAL }

var state := State.IDLE
## Start the new version after closing (the player pressed the button).
var restart := false

var _exe := OS.get_executable_path()
var _http: HTTPRequest
var _thread: Thread
var _build: Dictionary   # the entry of version.json, see tools/pc_version.py


## Does this copy of the game update itself? Copies from Steam don't: Steam does.
static func wanted() -> bool:
	if not OS.has_feature("pc") or OS.has_feature("web") or OS.has_feature("editor"):
		return false
	if OS.get_executable_path().to_lower().contains("/steamapps/"):
		return false
	# Without a window it is a test. Only the update test wants updates.
	return DisplayServer.get_name() != "headless" or OS.get_environment("AUREM_UPDATE_URL") != ""


## Which entry of version.json belongs to this copy.
static func build_name() -> String:
	return ("demo-" if OS.has_feature("demo") else "") + ("windows" if OS.has_feature("windows") else "linux")


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.timeout = 1800.0
	add_child(_http)
	_http.request_completed.connect(_on_downloaded)


## Leftovers of the last update. The old game may need a moment to close.
func clean() -> void:
	for ending: String in [".old", ".download"]:
		if state != State.LOADING and FileAccess.file_exists(_exe + ending):
			DirAccess.remove_absolute(_exe + ending)


func download(entry: Dictionary) -> void:
	if state == State.LOADING or state == State.READY:
		return
	_build = entry
	# Started from inside the zip: Windows runs a temporary copy there.
	if _exe.get_base_dir().to_lower().contains(".zip"):
		state = State.MANUAL
		return
	state = State.LOADING
	_http.download_file = _exe + ".download"
	if _http.request(String(entry.get("url", ""))) != OK:
		state = State.IDLE


## 0 to 100
func percent() -> int:
	var size := int(_build.get("size", 0))
	return clampi(int(100.0 * _http.get_downloaded_bytes() / size), 0, 100) if size > 0 else 0


func open_download_page() -> void:
	OS.shell_open(String(_build.get("url", "")))


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_DOWNLOAD_FILE_CANT_OPEN or result == HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR:
		_finish(State.MANUAL)
	elif result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_finish(State.IDLE)   # no connection: Updater tries again later
	else:
		_thread = Thread.new()
		_thread.start(_unpack)


## (Thread) Checks the download and puts the new game next to the old one.
func _unpack() -> void:
	var zip_path := _exe + ".download"
	var new_path := _exe + ".new"
	var done := State.IDLE
	if FileAccess.get_sha256(zip_path) == String(_build.get("sha256", "")):
		var zip := ZIPReader.new()
		if zip.open(zip_path) == OK:
			var data := zip.read_file(String(_build.get("file", "")))
			zip.close()
			var file := FileAccess.open(new_path, FileAccess.WRITE)
			var written := file != null and not data.is_empty() and file.store_buffer(data)
			if file:
				file.close()
			if written and FileAccess.get_sha256(new_path) == String(_build.get("file_sha256", "")):
				if not OS.has_feature("windows"):
					FileAccess.set_unix_permissions(new_path, FileAccess.get_unix_permissions(_exe))
				done = State.READY
			else:
				done = State.MANUAL   # disk full or blocked
				DirAccess.remove_absolute(new_path)
	DirAccess.remove_absolute(zip_path)
	_finish.call_deferred(done)


func _finish(new_state: State) -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null
	state = new_state


func _notification(what: int) -> void:
	# The last moment of the game: everything is saved, nothing is loaded anymore.
	if what == NOTIFICATION_PREDELETE:
		if _thread:
			_thread.wait_to_finish()
		if state == State.READY:
			_install()


func _install() -> void:
	var old_path := _exe + ".old"
	if FileAccess.file_exists(old_path):
		DirAccess.remove_absolute(old_path)
	if DirAccess.rename_absolute(_exe, old_path) == OK:
		if DirAccess.rename_absolute(_exe + ".new", _exe) != OK:
			DirAccess.rename_absolute(old_path, _exe)
	if restart:
		var args := OS.get_cmdline_args()
		if DisplayServer.get_name() == "headless":
			args = PackedStringArray(["--headless", "--quit-after", "2000"])   # update test
		OS.create_process(_exe, args)
