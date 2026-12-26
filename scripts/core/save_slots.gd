class_name SaveSlots
## Several games side by side, each in its own file. Slot 1 is the file the
## game always had, so saves from before the slots are simply in slot 1.
## The demo has one slot, its own file.
##
## Which slot is in use is a setting of the device (settings.cfg): it doesn't
## travel with Steam Cloud. Switching: GameState.use_slot(n).

const COUNT := 4
const SETTINGS_PATH := "user://settings.cfg"

static var _current := 0


static func count() -> int:
	return 1 if Demo.on() else COUNT


static func current() -> int:
	if _current == 0:
		var cfg := ConfigFile.new()
		cfg.load(SETTINGS_PATH)   # no file yet: slot 1
		var saved: Variant = cfg.get_value("slots", "current", 1)
		_current = clampi(saved, 1, COUNT) if saved is int else 1
	return mini(_current, count())


static func choose(slot: int) -> void:
	_current = clampi(slot, 1, count())
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("slots", "current", _current)
	cfg.save(SETTINGS_PATH)


static func path(slot: int) -> String:
	if Demo.on():
		return GameState.DEMO_SAVE_PATH
	return GameState.SAVE_PATH if slot == 1 else "user://save_%d.cfg" % slot


## The save of a slot before a code replaced it (GameState.undo_import).
static func before_import_path(slot: int) -> String:
	return "user://save_before_import.cfg" if slot == 1 else "user://save_%d_before_import.cfg" % slot


## The save in a slot, or null. Only looks, changes no file.
static func read(slot: int) -> ConfigFile:
	return SaveFile.newest(path(slot))


## Is there any save at all?
static func any_used() -> bool:
	for slot in range(1, count() + 1):
		if read(slot) != null:
			return true
	return false


## Deletes a slot that is not in use (the one in use: GameState.reset).
static func erase(slot: int) -> void:
	for file: String in [path(slot), before_import_path(slot)]:
		for end: String in ["", ".bak", ".tmp", ".damaged"]:
			if FileAccess.file_exists(file + end):
				DirAccess.remove_absolute(file + end)
