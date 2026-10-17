extends Control

@export_file("*.tscn") var first_level_scene: String

@onready var center_container: CenterContainer = $CenterContainer
@onready var settings_menu: Control = $Settings_menu
@onready var continue_button: Button = $CenterContainer/VBoxContainer/Continue

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	music_manager.stop_immediately()
	#music_manager.play_music("Menu1")
	center_container.show()
	settings_menu.hide()
	
	if not GameManager.has_save():
		if continue_button:
			continue_button.disabled = true

func _unhandled_input(event):
	if event.is_action_pressed("escape"):
		if settings_menu.visible:
			settings_menu.hide()

func _on_settings_pressed() -> void:
	$Click.play()
	settings_menu.show()

func _on_settings_back() -> void:
	$Click.play()
	settings_menu.hide()

func _on_continue_pressed() -> void:
	$Click.play()
	# Try loading the saved game
	if GameManager.load_game() and ResourceLoader.exists(GameManager.current_level_path):
		get_tree().change_scene_to_file(GameManager.current_level_path)
	else:
		print("No valid save file found!")
	

func _on_new_game_pressed() -> void:
	$Click.play()
	var starting_level = "res://scenes/areas/area_1.tscn"
	
	# Set up the new game data and save it
	GameManager.current_level_path = starting_level
	GameManager.save_game()
	
	get_tree().change_scene_to_file(starting_level)

func _on_quit_pressed() -> void:
	$Click.play()
	get_tree().quit()


func _on_continue_mouse_entered():
	$Hover.play()


func _on_new_game_mouse_entered():
	$Hover.play()


func _on_settings_mouse_entered():
	$Hover.play()


func _on_quit_mouse_entered():
	$Hover.play()
