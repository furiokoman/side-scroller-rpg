class_name SaveFile
## Reads and writes save files so that a crash, a full disk or a damaged file
## never costs the player's progress.
##
##   SaveFile.save_cfg(cfg, path)   -> Error
##   SaveFile.load_cfg(path)        -> ConfigFile, or null if there is none
##   SaveFile.to_code(cfg)          -> text to carry a save to another device
##   SaveFile.from_code(text)       -> ConfigFile, or null if it is no such text
##
## Files next to `path`:
##   .tmp      the new save while it is being written
##   .bak      the save before the last one
##   .damaged  a save that could not be read (kept, so nothing is thrown away)
##
## Every file starts with a [check] section: a checksum of the rest and a
## counter that tells which of two files is newer. Saves from before this
## have no such section and are still read.

const CHECK := "check"
const CODE_PREFIX := "SAVE1."
## A save code unpacks to a few KB. Anything far beyond is not one of ours.
const CODE_MAX_BYTES := 1 << 20

## Did the last load_cfg() have to fall back to .tmp or .bak?
static var restored := false


## Writes next to the old save first and swaps the files at the end: at every
## moment at least one complete save is on the disk.
static func save_cfg(cfg: ConfigFile, path: String) -> Error:
	var old := _read(path)
	var count := 1
	if old:
		count = int(old.get_value(CHECK, "count", 0)) + 1
	var body := _body(cfg)
	var head := ConfigFile.new()
	head.set_value(CHECK, "sum", _sum(body, count))
	head.set_value(CHECK, "count", count)
	var text := head.encode_to_text() + "\n" + body

	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:
		return ERR_FILE_CANT_WRITE   # e.g. disk full: the old save stays
	if old:
		# Only a good save may replace the backup.
		var err := DirAccess.rename_absolute(path, path + ".bak")
		if err != OK:
			return err
	elif FileAccess.file_exists(path):
		_keep_damaged(path)
	return DirAccess.rename_absolute(tmp, path)


## The save at `path`; if it is damaged or missing, the newest copy of it.
static func load_cfg(path: String) -> ConfigFile:
	restored = false
	var cfg := _read(path)
	if cfg:
		return cfg
	var damaged := FileAccess.file_exists(path)
	if damaged:
		_keep_damaged(path)
	cfg = newest(path)
	restored = cfg != null and damaged
	return cfg


## What load_cfg() would find, without touching anything.
static func newest(path: String) -> ConfigFile:
	var cfg := _read(path)
	if cfg:
		return cfg
	for copy: String in [path + ".tmp", path + ".bak"]:
		var c := _read(copy)
		if c and (cfg == null or int(c.get_value(CHECK, "count", 0)) > int(cfg.get_value(CHECK, "count", 0))):
			cfg = c
	return cfg


## A complete save or null. Never prints an error for a damaged file: that is
## a case we handle.
static func _read(path: String) -> ConfigFile:
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	# The [check] section is short and ends at the first empty line.
	if text.begins_with("[%s]" % CHECK):
		var cut := text.find("\n\n", text.find("count="))
		if cut < 0:
			return null
		var head := ConfigFile.new()
		if head.parse(text.left(cut + 1)) != OK:
			return null
		var body := text.substr(cut + 2)
		if String(head.get_value(CHECK, "sum", "")) != _sum(body, int(head.get_value(CHECK, "count", 0))):
			return null
	elif not text.contains("[progress]"):
		return null   # empty or cut off right at the start
	var cfg := ConfigFile.new()
	return cfg if cfg.parse(text) == OK else null


## The save as text, without a [check] section it may have been read with.
static func _body(cfg: ConfigFile) -> String:
	var c := ConfigFile.new()
	for section in cfg.get_sections():
		if section != CHECK:
			for key in cfg.get_section_keys(section):
				c.set_value(section, key, cfg.get_value(section, key))
	return c.encode_to_text()


static func _sum(body: String, count: int) -> String:
	return ("%d\n%s" % [count, body]).md5_text()


static func _keep_damaged(path: String) -> void:
	DirAccess.copy_absolute(path, path + ".damaged")


# ---------------------------------------------------------------------------
# Save code: the save as one line of text
# ---------------------------------------------------------------------------

## JSON and not Godot's own format: a code comes from outside, and Godot's
## text format can create objects while it is parsed.
static func to_code(cfg: ConfigFile) -> String:
	var data := {}
	for section in cfg.get_sections():
		if section != CHECK:
			data[section] = {}
			for key in cfg.get_section_keys(section):
				data[section][key] = cfg.get_value(section, key)
	var packed := JSON.stringify(data).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	var b64 := Marshalls.raw_to_base64(packed).replace("+", "-").replace("/", "_").replace("=", "")
	return CODE_PREFIX + b64 + "." + b64.md5_text().left(8)


## Finds the code in any text, also with line breaks or words around it
## (messengers add both).
static func from_code(text: String) -> ConfigFile:
	var clean := RegEx.create_from_string("\\s+").sub(text, "", true)
	var m := RegEx.create_from_string(CODE_PREFIX.replace(".", "\\.") + "([\\w-]+)\\.([0-9a-f]{8})").search(clean)
	if m == null or m.get_string(1).md5_text().left(8) != m.get_string(2):
		return null
	var b64 := m.get_string(1).replace("-", "+").replace("_", "/")
	while b64.length() % 4 != 0:
		b64 += "="
	var raw := Marshalls.base64_to_raw(b64).decompress_dynamic(CODE_MAX_BYTES, FileAccess.COMPRESSION_GZIP)
	var data = JSON.parse_string(raw.get_string_from_utf8())
	if not data is Dictionary:
		return null
	var cfg := ConfigFile.new()
	for section: String in data:
		if data[section] is Dictionary:
			for key: String in data[section]:
				cfg.set_value(section, key, _whole_numbers(data[section][key]))
	return cfg


## JSON only knows floats; the save holds whole numbers.
static func _whole_numbers(v: Variant) -> Variant:
	if v is float and v == floorf(v):
		return int(v)
	if v is Array:
		return v.map(_whole_numbers)
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _whole_numbers(v[k])
		return out
	return v
