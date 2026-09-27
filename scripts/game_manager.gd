extends Node

const SAVE_PATH = "user://save_game.cfg"
var current_level_path: String = ""

# Save the current level to disk
func save_game() -> void:
	var config = ConfigFile.new()
	config.set_value("game", "current_level", current_level_path)
	config.save(SAVE_PATH)

# Load the saved level from disk
func load_game() -> bool:
	var config = ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		current_level_path = config.get_value("game", "current_level", "")
		return true
	return false

# Check if a save file exists
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)
