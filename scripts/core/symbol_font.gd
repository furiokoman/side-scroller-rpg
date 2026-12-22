extends Node
## Autoload "SymbolFont": Godot's built-in font has no arrows, triangles or
## check marks. Desktop systems fill the gap with their own fonts, but the web
## build has none and shows a box with the character code instead. This adds a
## tiny font with just those symbols (DejaVu Sans Bold, subset) as a fallback.
## Contains: ← ↑ → ↓ ▲ ▶ ▼ ◀ ✓ ✕ ✚ ○ □ △

const SYMBOLS_PATH := "res://assets/fonts/symbols.ttf"


func _enter_tree() -> void:
	var symbols: Font = load(SYMBOLS_PATH)
	var font := ThemeDB.fallback_font
	var list := font.fallbacks
	if not list.has(symbols):
		list.append(symbols)
		font.fallbacks = list
