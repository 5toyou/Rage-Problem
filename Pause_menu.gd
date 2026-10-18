extends CanvasLayer

@export_file("*.tscn") var main_menu_scene: String = "res://scenes/main_menu.tscn"

# Main buttons container
@onready var main_buttons: VBoxContainer = $VBoxContainer
@onready var resume_button: Button = $VBoxContainer/Resume
@onready var settings_button: Button = $VBoxContainer/Settings
@onready var main_menu_button: Button = $VBoxContainer/Main_menu
@onready var quit_button: Button = $VBoxContainer/Quit

# Settings menu sub-scene
@onready var settings_menu: Control = $Settings_menu

# Quit confirmation popup
@onready var check_popup: VBoxContainer = $check_popup
@onready var yes_button: Button = $check_popup/Quit_check/Yes
@onready var no_button: Button = $check_popup/Quit_check/No

func _ready() -> void:
	# Ensure this CanvasLayer always runs even when the game is paused
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	check_popup.hide()
	if settings_menu:
		settings_menu.hide()
	main_buttons.show()
	hide()
	
	# Connect main buttons
	resume_button.pressed.connect(_on_resume_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	
	if settings_button:
		settings_button.pressed.connect(_on_settings_pressed)
	
	# Connect quit popup buttons
	yes_button.pressed.connect(_on_yes_pressed)
	no_button.pressed.connect(_on_no_pressed)
	
	# Connect back signal from Settings
	if settings_menu and settings_menu.has_signal("back_pressed"):
		settings_menu.back_pressed.connect(_on_settings_back)

func toggle_menu() -> void:
	if $Click:
		$Click.play()
		
	visible = !visible
	get_tree().paused = visible
	
	if visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		
		# Snap mouse cursor to the exact center of the game window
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
		# --- NOTE UI GUARD CLAUSE ---
		# Check if Note UI is active (via group or node search) and visible
		var note_ui = get_tree().get_first_node_in_group("note_ui")
		if not note_ui:
			note_ui = get_tree().current_scene.get_node_or_null("noteUI")
			
		if note_ui and note_ui.visible:
			return # Let note_ui.gd handle the escape input to close itself
		# ----------------------------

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
	if $Click:
		$Click.play()
	main_buttons.hide()
	settings_menu.show()

func _on_settings_back() -> void:
	if $Click:
		$Click.play()
	if settings_menu:
		settings_menu.hide()
	main_buttons.show()

func _on_main_menu_pressed() -> void:
	if $Click:
		$Click.play()
	
	# Unpause tree and show cursor when exiting to Main Menu
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	if music_manager and music_manager.has_method("stop_immediately"):
		music_manager.stop_immediately()
		
	get_tree().change_scene_to_file(main_menu_scene)

func _on_quit_pressed() -> void:
	if $Click:
		$Click.play()
	main_buttons.hide()
	check_popup.show()

func _on_yes_pressed() -> void:
	if $Click:
		$Click.play()
	get_tree().quit()

func _on_no_pressed() -> void:
	if $Click:
		$Click.play()
	check_popup.hide()
	main_buttons.show()   

func _on_resume_mouse_entered():
	if $Hover:
		$Hover.play()

func _on_settings_mouse_entered():
	if $Hover:
		$Hover.play()

func _on_main_menu_mouse_entered():
	if $Hover:
		$Hover.play()

func _on_quit_mouse_entered():
	if $Hover:
		$Hover.play()

func _on_yes_mouse_entered():
	if $Hover:
		$Hover.play()

func _on_no_mouse_entered():
	if $Hover:
		$Hover.play()
