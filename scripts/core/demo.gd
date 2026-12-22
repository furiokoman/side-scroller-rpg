class_name Demo
## The free demo: the same game with an end. Everything the demo limits is
## asked through this file, so changing its size means changing a number here.
##
## The demo is on when
##   - the export preset has the feature "demo" (custom_features="demo"),
##   - the web version is opened with ?demo=1 (to try it out), or
##   - SPIRIT_DEMO=1 is set (tests, running from the editor).
##
## It saves to its own file. The full version takes that save over on its
## first start (GameState.load_progress).

## Last stage of the demo.
const STAGES := 3
## Highest player level. A clean run through the demo ends around level 13.
const MAX_LEVEL := 15
## Highest level of every mastery: all five skills and the first new form of
## Getsuga and Kamehameha fit in, the evolutions (45 and up) don't.
const MAX_MASTERY := 20
## Store page of the full game. Empty = no button on the end screen.
const STORE_URL := ""

static var _checked := false
static var _on := false


static func on() -> bool:
	if not _checked:
		_checked = true
		_on = OS.has_feature("demo") or OS.get_environment("SPIRIT_DEMO") == "1"
		if not _on and OS.has_feature("web"):
			_on = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('demo') === '1'", true) == true
	return _on


## Is `stage` the end of the demo? Never true in the full version.
static func is_last_stage(stage: int) -> bool:
	return on() and stage >= STAGES
