extends AudioStreamPlayer

# Dictionary to store all your music tracks (Key = Name, Value = AudioStream)
@export var tracks: Dictionary = {}

var current_track: String = ""

## Plays a specific track by name
func play_music(track_name: String) -> void:
	if not tracks.has(track_name):
		push_warning("Track '%s' not found in Music manager!" % track_name)
		return
	
	if current_track == track_name and playing:
		return
	
	stream = tracks[track_name]
	current_track = track_name
	play()

## Stops playing music
func stop_music() -> void:
	if playing:
		stop()
		current_track = ""

# --- Backward-compatibility methods for existing scripts ---

## Legacy method: plays default track or specified track name
func play_game_music(track_name: String = "main_menu") -> void:
	play_music(track_name)

## Legacy method: stops playback
func stop_game_music() -> void:
	stop_music()
