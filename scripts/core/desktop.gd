extends Node
## Autoload "Desktop": what only the PC version (Windows, Linux, Steam Deck)
## needs: the menus get a "Beenden" button, and closing the window saves
## first. (Fullscreen and window size: core/settings.gd.)

## Is this the PC version?
var on := false


func _ready() -> void:
	on = OS.has_feature("pc") and not OS.has_feature("web")


func quit() -> void:
	GameState.save_progress()
	get_tree().quit()


func _notification(what: int) -> void:
	if on and what == NOTIFICATION_WM_CLOSE_REQUEST:
		GameState.save_progress()
