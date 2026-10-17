extends Control

signal back_pressed

@onready var master_slider: HSlider = %Master_slider
@onready var music_slider: HSlider = %Music_slider
@onready var sfx_slider: HSlider = %SFX_slider

# Resolution & Window Mode UI Nodes
@onready var resolution_button: OptionButton = %ResolutionButton
@onready var mode_button: OptionButton = %WindowModeButton

var master_bus_idx: int
var music_bus_idx: int
var sfx_bus_idx: int

# Clean modern PC game resolutions (16:9 aspect ratio)
const RESOLUTIONS: Dictionary = {
	"1280 x 720 (HD)": Vector2i(1280, 720),
	"1366 x 768": Vector2i(1366, 768),
	"1600 x 900": Vector2i(1600, 900),
	"1920 x 1080 (FHD)": Vector2i(1920, 1080),
	"2560 x 1440 (QHD)": Vector2i(2560, 1440)
}

func _ready() -> void:
	# --- Audio Setup ---
	master_bus_idx = AudioServer.get_bus_index("Master")
	music_bus_idx = AudioServer.get_bus_index("Music")
	sfx_bus_idx = AudioServer.get_bus_index("Sound")
	
	_setup_slider(master_slider, master_bus_idx, _on_master_changed)
	_setup_slider(music_slider, music_bus_idx, _on_music_changed)
	_setup_slider(sfx_slider, sfx_bus_idx, _on_sfx_changed)

	# --- Video / Resolution Setup ---
	if resolution_button:
		resolution_button.clear()
		for res_name in RESOLUTIONS.keys():
			resolution_button.add_item(res_name)
		resolution_button.item_selected.connect(_on_resolution_selected)

	# --- Window Mode Setup ---
	if mode_button:
		mode_button.clear()
		mode_button.add_item("Windowed")          # Index 0
		mode_button.add_item("Fullscreen")        # Index 1
		mode_button.add_item("Borderless Window") # Index 2
		mode_button.item_selected.connect(_on_window_mode_selected)
		
	# Sync UI states with actual window state on startup
	_sync_dropdown_with_current_mode()
	_sync_resolution_dropdown()


func _setup_slider(slider: HSlider, bus_idx: int, callback: Callable) -> void:
	if slider == null:
		return
		
	if bus_idx != -1:
		slider.min_value = 0.0001
		slider.max_value = 1.0
		slider.step = 0.05
		
		var db_val = AudioServer.get_bus_volume_db(bus_idx)
		var linear_val = db_to_linear(db_val)
		
		if linear_val <= 0.0001:
			linear_val = 1.0
			AudioServer.set_bus_volume_db(bus_idx, linear_to_db(linear_val))
			
		slider.value = linear_val
		
		if not slider.value_changed.is_connected(callback):
			slider.value_changed.connect(callback)
	else:
		push_warning("Audio bus index -1! Bus name does not match the Audio dock.")


# Audio Callbacks
func _on_master_changed(value: float) -> void:
	if master_bus_idx != -1:
		AudioServer.set_bus_volume_db(master_bus_idx, linear_to_db(value))

func _on_music_changed(value: float) -> void:
	if music_bus_idx != -1:
		AudioServer.set_bus_volume_db(music_bus_idx, linear_to_db(value))

func _on_sfx_changed(value: float) -> void:
	$Hover.play()
	if sfx_bus_idx != -1:
		AudioServer.set_bus_volume_db(sfx_bus_idx, linear_to_db(value))


# Video / Resolution Callbacks
func _on_resolution_selected(index: int) -> void:
	var res_name = resolution_button.get_item_text(index)
	if not RESOLUTIONS.has(res_name):
		return
		
	var target_size: Vector2i = RESOLUTIONS[res_name]
	var window = get_window()
	var current_screen = window.current_screen
	var screen_size = DisplayServer.screen_get_size(current_screen)
	
	# If resolution matches or exceeds screen size, switch to borderless automatically to avoid window clipping/black bars
	if target_size.x >= screen_size.x or target_size.y >= screen_size.y:
		window.mode = Window.MODE_WINDOWED
		window.borderless = true
		window.size = screen_size
		window.position = Vector2i.ZERO
		if mode_button:
			mode_button.select(2)
	else:
		if window.mode == Window.MODE_FULLSCREEN or window.borderless:
			window.mode = Window.MODE_WINDOWED
			window.borderless = false
			if mode_button:
				mode_button.select(0)
		window.size = target_size
		window.move_to_center()
		
	_sync_resolution_dropdown()


func _on_window_mode_selected(index: int) -> void:
	var window = get_window()
	var current_screen = window.current_screen
	var screen_size = DisplayServer.screen_get_size(current_screen)
	
	match index:
		0: # Windowed
			window.borderless = false
			window.mode = Window.MODE_WINDOWED
			window.size = Vector2i(1280, 720) # Safe default size
			window.move_to_center()
			_sync_resolution_dropdown()
			
		1: # Fullscreen
			window.borderless = false
			window.size = screen_size
			window.mode = Window.MODE_FULLSCREEN
			_sync_resolution_dropdown()
			
		2: # Borderless Windowed
			window.mode = Window.MODE_WINDOWED
			window.borderless = true
			window.size = screen_size
			window.position = Vector2i.ZERO
			_sync_resolution_dropdown()


func _sync_dropdown_with_current_mode() -> void:
	if not mode_button:
		return
		
	var window = get_window()
	if window.borderless:
		mode_button.select(2)
	elif window.mode == Window.MODE_FULLSCREEN:
		mode_button.select(1)
	else:
		mode_button.select(0)


func _sync_resolution_dropdown() -> void:
	if not resolution_button:
		return
		
	var current_size = get_window().size
	
	for i in range(resolution_button.item_count):
		var res_name = resolution_button.get_item_text(i)
		if RESOLUTIONS.has(res_name) and RESOLUTIONS[res_name] == current_size:
			resolution_button.select(i)
			return
			
	var closest_index = 0
	var min_diff = 999999
	for i in range(resolution_button.item_count):
		var res_name = resolution_button.get_item_text(i)
		if RESOLUTIONS.has(res_name):
			var diff = abs(RESOLUTIONS[res_name].y - current_size.y)
			if diff < min_diff:
				min_diff = diff
				closest_index = i
				
	resolution_button.select(closest_index)
