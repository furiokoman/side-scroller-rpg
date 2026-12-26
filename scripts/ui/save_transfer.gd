extends RefCounted
## Menu screen "save": copy the save as a code, paste one from another device.
## Drawn and clicked through menu_layer.gd (press() gets its button ids).
##
## The app uses the clipboard. In the browser a page may not simply read the
## clipboard and Godot's taps don't count as a user gesture, so a small HTML
## panel with a text field and real buttons lies over the game instead.

const PANEL_JS := """(function(mode, code, words){
  var old = document.getElementById('save-panel'); if (old) old.remove();
  window.savePanelResult = null;
  var bg = document.createElement('div'); bg.id = 'save-panel';
  bg.style.cssText = 'position:fixed;inset:0;z-index:99;background:rgba(3,3,12,.88);display:flex;align-items:center;justify-content:center;font-family:sans-serif;touch-action:auto';
  var box = document.createElement('div');
  box.style.cssText = 'width:min(560px,90vw);color:#fff;text-align:center';
  var h = document.createElement('div'); h.style.cssText = 'font-size:18px;margin-bottom:10px';
  h.textContent = words[0];
  var ta = document.createElement('textarea'); ta.id = 'save-text';
  ta.style.cssText = 'width:100%%;box-sizing:border-box;height:32vh;font:14px monospace;background:#12122a;color:#cfe4ff;border:2px solid #6a8cc8;padding:8px;user-select:text;-webkit-user-select:text;touch-action:auto;word-break:break-all';
  ta.value = code; ta.readOnly = mode === 'copy'; ta.spellcheck = false;
  var row = document.createElement('div'); row.style.cssText = 'display:flex;gap:10px;margin-top:10px';
  function close(r){ bg.remove(); window.savePanelResult = r; var c = document.querySelector('canvas'); if (c) c.focus(); }
  function add(id, text, color, fn){
    var b = document.createElement('button'); b.id = id; b.textContent = text;
    b.style.cssText = 'flex:1;padding:12px 6px;font-size:16px;color:#fff;background:' + color + ';border:0;border-radius:4px';
    b.addEventListener('click', fn); row.appendChild(b); return b;
  }
  if (mode === 'copy') {
    var c = add('save-copy', words[1], '#2c7a4b', function(){
      function ok(){ c.textContent = words[2]; }
      function manual(){ ta.focus(); ta.select(); if (document.execCommand('copy')) ok(); }
      if (navigator.clipboard) navigator.clipboard.writeText(code).then(ok, manual); else manual();
    });
    if (navigator.share) add('save-share', words[3], '#2f5f9e', function(){ navigator.share({text: code}).catch(function(){}); });
    add('save-close', words[4], '#444', function(){ close(''); });
  } else {
    add('save-ok', words[1], '#2c7a4b', function(){ close(ta.value); });
    add('save-close', words[2], '#444', function(){ close(''); });
  }
  ['keydown','keyup','keypress'].forEach(function(t){ bg.addEventListener(t, function(e){ e.stopPropagation(); if (t === 'keydown' && e.key === 'Escape') close(''); }); });
  box.append(h, ta, row); bg.appendChild(box); document.body.appendChild(bg);
  if (mode === 'copy') { ta.focus(); ta.select(); } else ta.focus();
})(%s, %s, %s)"""

var menu: CanvasLayer        # menu_layer.gd
## A checked save from a code, waiting for the player's yes.
var pending: ConfigFile
var _note := ""
var _note_good := false
var _panel := false          # the HTML panel is open


func reset() -> void:
	pending = null
	_note = ""


## Handles the button if it belongs to this screen.
func press(id: String) -> bool:
	match id:
		"save_copy":
			var code := GameState.save_code()
			if OS.has_feature("web"):
				_open_panel("copy", code)
			else:
				DisplayServer.clipboard_set(code)
				_say("Code kopiert. Auf dem anderen Gerät „Code einfügen“ drücken.", true)
		"save_paste":
			if Net.is_coop():
				_say("Im Koop geht das nicht. Bitte erst den Koop verlassen.")
			elif OS.has_feature("web"):
				_open_panel("paste", "")
			else:
				check(DisplayServer.clipboard_get())
		"save_use":
			if GameState.import_save(pending):
				pending = null
				menu.save_replaced.emit()
			else:
				_say("Der alte Stand ließ sich nicht sichern, deshalb wurde nichts geändert.")
				pending = null
		"save_cancel":
			reset()
		"save_undo":
			if Net.is_coop():
				_say("Im Koop geht das nicht. Bitte erst den Koop verlassen.")
			else:
				GameState.undo_import()
				menu.save_replaced.emit()
		_:
			return false
	return true


## A text the player pasted.
func check(text: String) -> void:
	if text.strip_edges() == "":
		_say("Die Zwischenablage ist leer. Erst auf dem anderen Gerät den Code kopieren.")
		return
	var res: Dictionary = GameState.check_code(text)
	if res.has("error"):
		_say(res.error)
		return
	pending = res.cfg
	_note = ""
	menu._focus = "save_cancel"


func process(_delta: float) -> void:
	if not _panel:
		return
	var r = JavaScriptBridge.eval("window.savePanelResult", true)
	if r == null:
		return
	_panel = false
	menu._t = 0.0   # the click that closed the panel is not one for the menu
	if String(r).strip_edges() != "":
		check(String(r))


func _open_panel(mode: String, code: String) -> void:
	_note = ""
	var words := ["Diesen Code auf dem anderen Gerät einfügen:", "Kopieren", "Kopiert", "Teilen", "Fertig"]
	if mode == "paste":
		words = ["Code vom anderen Gerät hier einfügen:", "Weiter", "Abbrechen"]
	JavaScriptBridge.eval(PANEL_JS % [JSON.stringify(mode), JSON.stringify(code), JSON.stringify(words.map(Lang.t))], true)
	_panel = true


func _say(text: String, good := false) -> void:
	_note = text
	_note_good = good


func draw(vp: Vector2) -> void:
	var c: Control = menu._canvas
	var mid := vp.x * 0.5
	c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.03, 0.08, 0.93))
	menu._text(Vector2(mid, 70), "SPIELSTAND", 46, Color(0.6, 0.85, 1.0), 8)
	var y := vp.y * 0.32
	if pending:
		menu._text(Vector2(mid, y), "Diesen Spielstand übernehmen?", 24, Color.WHITE, 4)
		menu._text(Vector2(mid, y + 44), Lang.t("Aus dem Code:") + "  " + _summary(pending), 21, Color(0.5, 1.0, 0.6), 4)
		menu._text(Vector2(mid, y + 76), Lang.t("Hier bisher:") + "  " + _summary(GameState.to_config()), 21, Color(1.0, 0.75, 0.5), 4)
		menu._text(Vector2(mid, y + 108), "Der bisherige Stand wird ersetzt. Das lässt sich hier rückgängig machen.", 16, Color(0.85, 0.85, 0.95, 0.85), 3)
		_row(vp, [["save_use", "Übernehmen", Color(0.4, 1.0, 0.6)], ["save_cancel", "Abbrechen", Color(0.6, 0.8, 1.0)]])
		return
	menu._text(Vector2(mid, y), _summary(GameState.to_config()), 24, Color(0.5, 1.0, 0.6), 4)
	menu._text(Vector2(mid, y + 44), "Am PC und am Handy weiterspielen: hier den Code kopieren,", 18, Color(0.88, 0.88, 0.97), 3)
	menu._text(Vector2(mid, y + 68), "dir selbst schicken und auf dem anderen Gerät einfügen.", 18, Color(0.88, 0.88, 0.97), 3)
	if _note != "":
		menu._text(Vector2(mid, y + 112), _note, 18, Color(0.5, 1.0, 0.6) if _note_good else Color(1.0, 0.75, 0.4), 3)
	var row := [["save_copy", "Code kopieren", Color(1.0, 0.85, 0.35)]]
	if not Demo.on():   # a save from the full version would lift the demo's limits
		row.append(["save_paste", "Code einfügen", Color(0.4, 1.0, 0.6)])
	if GameState.can_undo_import():
		row.append(["save_undo", "Rückgängig", Color(1.0, 0.6, 0.4)])
	row.append(["save_back", "Zurück", Color(0.6, 0.8, 1.0)])
	_row(vp, row)


func _summary(cfg: ConfigFile) -> String:
	var level: String = DifficultyData.name_of(GameState.config_difficulty(cfg))
	return (level + "  ·  " if level != "" else "") + Lang.t("Level %d  ·  Stage %d  ·  Rekord: Stage %d  ·  Run %d") % [
		int(cfg.get_value("progress", "level", 1)), int(cfg.get_value("progress", "stage", 1)),
		int(cfg.get_value("meta", "best_stage", 1)), int(cfg.get_value("meta", "runs", 1))]


func _row(vp: Vector2, buttons: Array) -> void:
	var gap := 12.0
	var bw := minf(230.0, (vp.x - 40.0 - gap * (buttons.size() - 1)) / buttons.size())
	var x := vp.x * 0.5 - (bw * buttons.size() + gap * (buttons.size() - 1)) * 0.5
	for b: Array in buttons:
		menu._button(b[0], Rect2(x, vp.y - 100.0, bw, 54), b[1], b[2])
		x += bw + gap
