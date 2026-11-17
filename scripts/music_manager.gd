extends AudioStreamPlayer

@export_group("Easy Load Methods")
@export var music_files: Array[AudioStream] = []
@export_dir var music_folder: String = ""

@export_group("Fade & Delay Settings")
@export var default_fade_duration: float = 2.0
@export var min_silence_delay: float = 15.0
@export var max_silence_delay: float = 25.0
@export var target_volume_db: float = 0.0

@export_group("Menu Track Settings")
@export var menu_track_name: String = "Menu1" # Change this to match your main menu track's name or key

var tracks: Dictionary = {}
var current_track: String = ""
var is_ambient_mode: bool = false
var ambient_playlist: Array = []

var fade_tween: Tween
var active_timer: SceneTreeTimer

func _ready() -> void:
	finished.connect(_on_track_finished)
	_load_music_tracks()

## Loads audio from Child Nodes, Inspector Array, or Folder Path
func _load_music_tracks() -> void:
	tracks.clear()

	# 1. Load from Child AudioStreamPlayer nodes
	for child in get_children():
		if child is AudioStreamPlayer and child.stream:
			tracks[child.name] = child.stream

	# 2. Load from Inspector Array
	for music_stream in music_files:
		if music_stream:
			tracks[music_stream.resource_path.get_file().get_basename()] = music_stream

	# 3. Load from Folder Path
	if music_folder != "" and DirAccess.dir_exists_absolute(music_folder):
		var dir = DirAccess.open(music_folder)
		if dir:
			dir.list_dir_begin()
			var file_name = dir.get_next()
			while file_name != "":
				if not dir.current_is_dir():
					var clean_name = file_name.replace(".import", "")
					if clean_name.ends_with(".mp3") or clean_name.ends_with(".ogg") or clean_name.ends_with(".wav"):
						var track_name = clean_name.get_basename()
						if not tracks.has(track_name):
							tracks[track_name] = load(music_folder.path_join(clean_name))
				file_name = dir.get_next()

## Starts ambient mode.
func start_ambient_mode(playlist: Array = [], start_with_delay: bool = false) -> void:
	is_ambient_mode = true
	
	if not playlist.is_empty():
		ambient_playlist.assign(playlist)
	else:
		ambient_playlist.assign(tracks.keys())

	if ambient_playlist.is_empty():
		return

	if playing and current_track in ambient_playlist:
		return

	if active_timer != null:
		return

	if start_with_delay:
		_schedule_next_ambient_track()
	else:
		play_random_ambient_track()

func play_random_ambient_track() -> void:
	if ambient_playlist.is_empty():
		return
	
	var candidates = ambient_playlist.duplicate()
	if candidates.size() > 1 and current_track in candidates:
		candidates.erase(current_track)
	
	var chosen_track = str(candidates.pick_random())
	play_music(chosen_track)

func play_music(track_name: String, fade_duration: float = default_fade_duration) -> void:
	var key = _get_actual_track_key(track_name)
	if key == "" or (current_track == key and playing):
		return

	_cancel_ambient_timer()

	if fade_tween and fade_tween.is_running():
		fade_tween.kill()

	current_track = key

	if playing and volume_db > -50.0:
		fade_tween = create_tween()
		fade_tween.tween_property(self, "volume_db", -60.0, fade_duration * 0.5)
		fade_tween.tween_callback(func():
			stream = tracks[key]
			play()
		)
		fade_tween.tween_property(self, "volume_db", target_volume_db, fade_duration * 0.5)
	else:
		stream = tracks[key]
		volume_db = -60.0
		play()
		fade_tween = create_tween()
		fade_tween.tween_property(self, "volume_db", target_volume_db, fade_duration)

## Automatically plays the designated main menu track normally
func play_menu_track() -> void:
	stop_immediately()
	play_music(menu_track_name)

## Lowers volume when paused, restores it when unpaused (process_mode must be ALWAYS)
func set_paused_volume(is_paused: bool) -> void:
	if fade_tween and fade_tween.is_running():
		fade_tween.kill()
		
	fade_tween = create_tween()
	# Lowers volume by 10 dB when paused; change -10.0 if you want it quieter/louder
	var des_volume = (target_volume_db - 10.0) if is_paused else target_volume_db
	fade_tween.tween_property(self, "volume_db", des_volume, 0.5)

## Fades out and stops music
func stop_music(fade_duration: float = default_fade_duration) -> void:
	is_ambient_mode = false
	_cancel_ambient_timer()

	if fade_tween and fade_tween.is_running():
		fade_tween.kill()

	if playing:
		fade_tween = create_tween()
		fade_tween.tween_property(self, "volume_db", -60.0, fade_duration)
		fade_tween.tween_callback(func():
			stop()
			current_track = ""
		)
	else:
		current_track = ""

## Instantly stops all music with zero delay
func stop_immediately() -> void:
	is_ambient_mode = false
	_cancel_ambient_timer()
	if fade_tween and fade_tween.is_running():
		fade_tween.kill()
	stop()
	current_track = ""
	volume_db = target_volume_db

func _on_track_finished() -> void:
	current_track = ""
	if is_ambient_mode:
		_schedule_next_ambient_track()

func _schedule_next_ambient_track() -> void:
	if active_timer != null:
		return

	var wait_time = randf_range(min_silence_delay, max_silence_delay)
	var timer = get_tree().create_timer(wait_time)
	active_timer = timer
	
	await timer.timeout

	if active_timer == timer:
		active_timer = null

	if is_ambient_mode and not playing:
		play_random_ambient_track()

func _cancel_ambient_timer() -> void:
	active_timer = null

func _get_actual_track_key(track_name: String) -> String:
	if tracks.has(track_name):
		return track_name
	var target = track_name.to_lower().replace("_", " ").strip_edges()
	for key in tracks.keys():
		if str(key).to_lower().replace("_", " ").strip_edges() == target:
			return str(key)
	return ""
