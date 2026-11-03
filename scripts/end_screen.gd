extends CanvasLayer

@onready var main_menu_button: Button = $menu_button

func _ready() -> void:
	# Hide the end screen when the game starts
	visible = false
	main_menu_button.pressed.connect(_on_main_menu_pressed)

func show_end_screen() -> void:
	visible = true
	# Pause the game tree so physics and enemies stop moving
	get_tree().paused = true
	# Show the mouse cursor so the player can click the button
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_main_menu_pressed() -> void:
	# Unpause before changing scenes to prevent persistent pause bugs
	get_tree().paused = false
	# Replace with the actual path to your main menu scene
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
