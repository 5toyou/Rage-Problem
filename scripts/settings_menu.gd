extends Control

signal back_pressed

const SAVE_PATH = "user://settings.cfg"

@onready var master_slider: HSlider = get_node_or_null("%Master_slider") as HSlider
@onready var music_slider: HSlider = get_node_or_null("%Music_slider") as HSlider
@onready var ambient_slider: HSlider = get_node_or_null("%Ambient_slider") as HSlider
@onready var sfx_slider: HSlider = get_node_or_null("%SFX_slider") as HSlider

@onready var fullscreen_checkbox: CheckBox = get_node_or_null("%FullscreenCheckBox") as CheckBox
@onready var hover_sfx: AudioStreamPlayer = get_node_or_null("%Hover") as AudioStreamPlayer

var master_bus_idx: int = -1
var music_bus_idx: int = -1
var ambient_bus_idx: int = -1
var sfx_bus_idx: int = -1

# Flag to prevent load_settings() from triggering toggle logic
var is_loading: bool = false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	master_bus_idx = AudioServer.get_bus_index("Master")
	music_bus_idx = AudioServer.get_bus_index("Music")
	ambient_bus_idx = AudioServer.get_bus_index("Ambient")
	sfx_bus_idx = AudioServer.get_bus_index("Sound")
	
	_setup_slider(master_slider, master_bus_idx, _on_master_changed)
	_setup_slider(music_slider, music_bus_idx, _on_music_changed)
	_setup_slider(ambient_slider, ambient_bus_idx, _on_ambient_changed)
	_setup_slider(sfx_slider, sfx_bus_idx, _on_sfx_changed)

	if fullscreen_checkbox:
		for conn in fullscreen_checkbox.toggled.get_connections():
			fullscreen_checkbox.toggled.disconnect(conn["callable"])
		fullscreen_checkbox.toggled.connect(_on_fullscreen_toggled)

	load_settings()


func _setup_slider(slider: HSlider, bus_idx: int, callback: Callable) -> void:
	if slider == null:
		return
		
	if bus_idx != -1:
		slider.min_value = 0.0001
		slider.max_value = 1.0
		slider.step = 0.001
		
		var db_val = AudioServer.get_bus_volume_db(bus_idx)
		var linear_val = db_to_linear(db_val)
		
		if linear_val <= 0.0001:
			linear_val = 1.0
			AudioServer.set_bus_volume_db(bus_idx, linear_to_db(linear_val))
			AudioServer.set_bus_mute(bus_idx, false)
			
		slider.value = linear_val
		
		if not slider.value_changed.is_connected(callback):
			slider.value_changed.connect(callback)


func _on_master_changed(value: float) -> void:
	_update_bus_volume(master_bus_idx, value)
	save_settings()


func _on_music_changed(value: float) -> void:
	_update_bus_volume(music_bus_idx, value)
	save_settings()


func _on_ambient_changed(value: float) -> void:
	_update_bus_volume(ambient_bus_idx, value)
	save_settings()


func _on_sfx_changed(value: float) -> void:
	if hover_sfx and not hover_sfx.playing:
		hover_sfx.play()
	_update_bus_volume(sfx_bus_idx, value)
	save_settings()


func _update_bus_volume(bus_idx: int, value: float) -> void:
	if bus_idx != -1:
		if value <= 0.0001:
			AudioServer.set_bus_mute(bus_idx, true)
		else:
			AudioServer.set_bus_mute(bus_idx, false)
			AudioServer.set_bus_volume_db(bus_idx, linear_to_db(value))


func _on_fullscreen_toggled(toggled_on: bool) -> void:
	if is_loading:
		return

	var window = get_window()
	if not is_instance_valid(window):
		return

	if toggled_on:
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		call_deferred("_restore_windowed_bounds")
		
	save_settings()


func _restore_windowed_bounds() -> void:
	var window = get_window()
	if not is_instance_valid(window):
		return
		
	window.borderless = false
	window.unresizable = false
	window.size = Vector2i(1920, 1080)
	
	var screen_index = window.current_screen
	var screen_rect = DisplayServer.screen_get_usable_rect(screen_index)
	var center_pos = screen_rect.position + (screen_rect.size - window.size) / 2
	window.position = center_pos


func save_settings() -> void:
	var config = ConfigFile.new()
	
	if master_slider: config.set_value("Audio", "master", master_slider.value)
	if music_slider: config.set_value("Audio", "music", music_slider.value)
	if ambient_slider: config.set_value("Audio", "ambient", ambient_slider.value)
	if sfx_slider: config.set_value("Audio", "sfx", sfx_slider.value)
	
	if fullscreen_checkbox:
		config.set_value("Display", "fullscreen", fullscreen_checkbox.button_pressed)
		
	config.save(SAVE_PATH)


func load_settings() -> void:
	is_loading = true
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	
	var window = get_window()
	
	if err != OK:
		if fullscreen_checkbox:
			fullscreen_checkbox.button_pressed = (window.mode == Window.MODE_FULLSCREEN or window.mode == Window.MODE_EXCLUSIVE_FULLSCREEN)
		is_loading = false
		return

	if master_slider and config.has_section_key("Audio", "master"):
		master_slider.value = config.get_value("Audio", "master", 1.0)
		_update_bus_volume(master_bus_idx, master_slider.value)

	if music_slider and config.has_section_key("Audio", "music"):
		music_slider.value = config.get_value("Audio", "music", 1.0)
		_update_bus_volume(music_bus_idx, music_slider.value)

	if ambient_slider and config.has_section_key("Audio", "ambient"):
		ambient_slider.value = config.get_value("Audio", "ambient", 1.0)
		_update_bus_volume(ambient_bus_idx, ambient_slider.value)

	if sfx_slider and config.has_section_key("Audio", "sfx"):
		sfx_slider.value = config.get_value("Audio", "sfx", 1.0)
		_update_bus_volume(sfx_bus_idx, sfx_slider.value)

	if fullscreen_checkbox and config.has_section_key("Display", "fullscreen"):
		var is_fullscreen = config.get_value("Display", "fullscreen", false)
		fullscreen_checkbox.button_pressed = is_fullscreen
		
		if is_fullscreen:
			window.mode = Window.MODE_FULLSCREEN
		else:
			window.mode = Window.MODE_WINDOWED
			call_deferred("_restore_windowed_bounds")

	is_loading = false


func _on_back_button_pressed() -> void:
	save_settings()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	back_pressed.emit()
