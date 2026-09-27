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
	
	# Connect to back signal from Settings_menu if present
	if settings_menu and settings_menu.has_signal("back_pressed"):
		settings_menu.back_pressed.connect(_on_settings_back)

func toggle_menu() -> void:
	visible = !visible
	# Freeze/unfreeze player movement without pausing physics tree
	get_tree().call_group("player", "set_active", !visible)
	
	# Reset views on open/close
	if not visible:
		check_popup.hide()
		if settings_menu:
			settings_menu.hide()
		main_buttons.show()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if check_popup.visible:
			_on_no_pressed()
		elif settings_menu and settings_menu.visible:
			_on_settings_back()
		else:
			toggle_menu()

func _on_resume_pressed() -> void:
	toggle_menu()

func _on_settings_pressed() -> void:
	main_buttons.hide()
	settings_menu.show()

func _on_settings_back() -> void:
	if settings_menu:
		settings_menu.hide()
	main_buttons.show()

func _on_main_menu_pressed() -> void:
	get_tree().change_scene_to_file(main_menu_scene)

func _on_quit_pressed() -> void:
	main_buttons.hide()
	check_popup.show()

func _on_yes_pressed() -> void:
	get_tree().quit()

func _on_no_pressed() -> void:
	check_popup.hide()
	main_buttons.show()
