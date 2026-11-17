extends CanvasLayer

@export_file("*.tscn") var main_menu_scene: String = "res://scenes/main_menu.tscn"

# Main buttons container
@onready var main_buttons: VBoxContainer = $Control/MarginContainer/VBoxContainer
@onready var resume_button: Button = $Control/MarginContainer/VBoxContainer/Resume
@onready var settings_button: Button = $Control/MarginContainer/VBoxContainer/Settings
@onready var main_menu_button: Button = $Control/MarginContainer/VBoxContainer/Main_menu
@onready var quit_button: Button = $Control/MarginContainer/VBoxContainer/Quit

# Settings menu sub-scene
@onready var settings_menu: Control = $Settings_menu

# Quit confirmation popup
@onready var check_popup: VBoxContainer = $check_popup
@onready var yes_button: Button = $check_popup/Quit_check/Yes
@onready var no_button: Button = $check_popup/Quit_check/No

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	check_popup.hide()
	if settings_menu:
		settings_menu.hide()
	main_buttons.show()
	hide()
	
	_setup_button_hover_sounds(self)
	
	resume_button.pressed.connect(_on_resume_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	
	if settings_button:
		settings_button.pressed.connect(_on_settings_pressed)
		
	yes_button.pressed.connect(_on_yes_pressed)
	no_button.pressed.connect(_on_no_pressed)
	
	if settings_menu and settings_menu.has_signal("back_pressed"):
		settings_menu.back_pressed.connect(_on_settings_back)

# Recovers all Button nodes dynamically under a parent and connects mouse_entered to Hover sound
func _setup_button_hover_sounds(parent: Node) -> void:
	for child in parent.get_children():
		if child is Button:
			child.mouse_entered.connect(_play_hover_sound)
		elif child.get_child_count() > 0:
			_setup_button_hover_sounds(child)

func _play_hover_sound() -> void:
	if $Hover:
		$Hover.play()

func _play_click_sound() -> void:
	if $Click:
		$Click.play()

func _set_particles_paused(is_paused: bool) -> void:
	var snow_particles = get_tree().get_first_node_in_group("snow_particles")
	if not snow_particles:
		var player = get_tree().get_first_node_in_group("player")
		if player:
			snow_particles = player.get_node_or_null("Camera2D/snow_particles")
			
	if snow_particles:
		snow_particles.speed_scale = 0.0 if is_paused else 1.0
		snow_particles.z_as_relative = false
		snow_particles.z_index = -1

func toggle_menu() -> void:
	_play_click_sound()
		
	visible = !visible
	var is_pausing = visible
	
	get_tree().paused = is_pausing
	
	# Project-wide particle freeze: Stop engine physics stepping while paused
	Engine.time_scale = 0.0 if is_pausing else 1.0
	
	# Duck music volume when paused, restore when unpaused
	if music_manager and music_manager.has_method("set_paused_volume"):
		music_manager.set_paused_volume(is_pausing)
	
	if is_pausing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var center_pos = get_viewport().get_visible_rect().size / 2.0
		get_viewport().warp_mouse(center_pos)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		check_popup.hide()
		if settings_menu:
			settings_menu.hide()
		main_buttons.show()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		# 1. Block pause menu if the player is dead
		var player = get_tree().get_first_node_in_group("player")
		if player and "is_dead" in player and player.is_dead:
			return

		# 2. Block pause menu if Note UI is active
		var note_ui = get_tree().get_first_node_in_group("note_ui")
		if not note_ui:
			note_ui = get_tree().current_scene.get_node_or_null("noteUI")
			
		if note_ui and note_ui.visible:
			return

		# 3. Block pause menu if ANY end screen instance is active in the scene
		var end_screens = get_tree().get_nodes_in_group("end_screen")
		for screen in end_screens:
			if screen.visible:
				return

		get_viewport().set_input_as_handled()
		if check_popup.visible:
			_on_no_pressed()
		elif settings_menu and settings_menu.visible:
			_on_settings_back()
		else:
			toggle_menu()

func _on_resume_pressed() -> void:
	toggle_menu()

func _on_settings_pressed() -> void:
	_play_click_sound()
	main_buttons.hide()
	settings_menu.show()

func _on_settings_back() -> void:
	_play_click_sound()
	if settings_menu:
		settings_menu.hide()
	main_buttons.show()

func _on_main_menu_pressed() -> void:
	_play_click_sound()
	get_tree().paused = false
	Engine.time_scale = 1.0
	_set_particles_paused(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	if music_manager:
		if music_manager.has_method("play_menu_track"):
			music_manager.play_menu_track()
		elif music_manager.has_method("stop_immediately"):
			music_manager.stop_immediately()
		
	get_tree().change_scene_to_file(main_menu_scene)

func _on_quit_pressed() -> void:
	_play_click_sound()
	main_buttons.hide()
	check_popup.show()

func _on_yes_pressed() -> void:
	_play_click_sound()
	get_tree().quit()

func _on_no_pressed() -> void:
	_play_click_sound()
	check_popup.hide()
	main_buttons.show()
