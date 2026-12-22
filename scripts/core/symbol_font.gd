extends Node
## Autoload "SymbolFont": Godot's built-in font has no arrows, triangles,
## check marks or Chinese characters. Desktop systems fill the gap with their
## own fonts, but the web build has none and shows a box with the character
## code instead. This adds two small fonts as fallbacks:
##   symbols.ttf : ← ↑ → ↓ ▲ ▶ ▼ ◀ ✓ ✕ ✚ ○ □ △ (DejaVu Sans Bold, subset)
##   chinese.ttf : the common Chinese characters (Noto Sans SC, subset, built
##                 by tools/fonts/make_chinese_font.py)
## tests/smoke.gd checks that every character of the translations exists.

const FONTS := ["res://assets/fonts/symbols.ttf", "res://assets/fonts/chinese.ttf"]


func _enter_tree() -> void:
	var font := ThemeDB.fallback_font
	var list := font.fallbacks
	for path: String in FONTS:
		var extra: Font = load(path)
		if not list.has(extra):
			list.append(extra)
	font.fallbacks = list
