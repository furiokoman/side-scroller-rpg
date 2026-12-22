class_name Lang
## Language of the game.
##
## All texts in the code and in data/ are written in German. The German text
## is also the key of its translation in locale/<locale>.po. A text without an
## entry there simply stays German (tests/check_translations.py finds those).
##
## Rules for new texts:
##   plain text   : write it in German where it is needed. Everything that puts
##                  text on the screen (hud, menus, skill tree, touch buttons,
##                  GameFeel.text_popup) runs it through t() itself.
##   with numbers : translate the template: Lang.t("Stage %d erreicht") % n
##   put together : translate every part: Lang.t(a) + "  ·  " + Lang.t(b)
## Then add the translations to every file in locale/.
##
## Another language needs its own .po file (also listed in project.godot
## under internationalization) and an entry in NAMES.

## Languages to choose from, by locale, with the name shown in the menu.
const NAMES := {
	"de": "Deutsch", "en": "English", "es": "Español",
	"pt_BR": "Português", "zh_CN": "简体中文",
}
## Own file, so "Fortschritt löschen" doesn't touch the language.
const SETTINGS_PATH := "user://settings.cfg"

static var _current := "de"


## Runs once, when the first script asks for a text.
static func _static_init() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)   # no file yet: the default below
	var saved := String(cfg.get_value("general", "language", ""))
	_use(saved if NAMES.has(saved) else _system_language())


static func _use(locale: String) -> void:
	_current = locale
	TranslationServer.set_locale(locale)


## First start: the language of the system, English if the game doesn't have it.
static func _system_language() -> String:
	var system := OS.get_locale_language()
	for locale: String in NAMES:
		if locale.get_slice("_", 0) == system:
			return locale
	return "en"


## The text in the chosen language.
static func t(text: String) -> String:
	# "" is the key of the header in a .po file.
	return "" if text == "" else String(TranslationServer.translate(text))


static func current() -> String:
	return _current


## Switches to the next language and remembers it.
static func next() -> void:
	var all := NAMES.keys()
	choose(all[(all.find(_current) + 1) % all.size()])


## Switches to a language and remembers it.
static func choose(locale: String) -> void:
	_use(locale)
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("general", "language", locale)
	cfg.save(SETTINGS_PATH)


## Label of the language button.
static func button_label() -> String:
	return "%s: %s" % [t("Sprache"), NAMES[_current]]
