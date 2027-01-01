class_name Music
extends Node
## Plays the songs from blender/music.py. Every song has two layers that run together: the first is
## always heard, the second (full drums and melody) grows with your speed.
## Music files that you put in the folder "my_music" next to the game are played instead while driving.

const SONGS := ["menu", "sakura", "savanna", "lavender", "salt", "canyon", "tropic", "snow", "pines", "jungle", "autumn", "night", "fjord", "volcano", "alpine"]
const SLOW := 22.0               # m/s where the second layer starts to come in...
const FAST := 58.0               # ...and where it is all there.
const CROSSFADE := 1.6           # Seconds between songs.
const SILENT_DB := -60.0
const LOUDNESS := 0.158           # Average level of the songs of the game (-16 dB). Own songs are brought to it.

static var own_folder := ""      # Empty: "my_music" next to the game. Tests use another one.

var song := ""
var energy := 0.0                # 0 to 1: how much of the second layer is heard.
var _players: Array[AudioStreamPlayer] = []
var _now := 0
var _gains: Array[float] = [1.0, 1.0]
var _fades: Array[float] = [0.0, 0.0]
static var _known := {}           # Gain for each own file, so it is measured once.
var _filter: AudioEffectLowPassFilter
var _own: Array[String] = []     # Own songs still to play, in random order.
var title := ""                  # Name of the own song that is playing.


func setup(filter: AudioEffectLowPassFilter) -> void:
	_filter = filter
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = "Music"
		player.volume_linear = 0.0
		add_child(player)
		_players.append(player)


func play_song(id: String) -> void:
	if id == song or id not in SONGS:
		return
	song = id
	title = ""
	_own.clear()
	if id != "menu" and play_next():
		return
	_now = 1 - _now
	_gains[_now] = 1.0
	var both := AudioStreamSynchronized.new()
	both.stream_count = 2
	for i in 2:
		var layer: AudioStreamOggVorbis = load("res://music/%s_%s.ogg" % [id, ["base", "drive"][i]]).duplicate()
		layer.loop = true
		both.set_sync_stream(i, layer)
	both.set_sync_stream_volume(1, SILENT_DB)
	_players[_now].stream = both
	_players[_now].play()


static func folder() -> String:
	if own_folder != "":
		return own_folder
	return ProjectSettings.globalize_path("res://my_music") if OS.has_feature("editor") or not OS.has_feature("template") else OS.get_executable_path().get_base_dir().path_join("my_music")


## The next own song. False if there is none that can be played.
func play_next() -> bool:
	if _own.is_empty():
		var files := DirAccess.get_files_at(folder()) if DirAccess.dir_exists_absolute(folder()) else PackedStringArray()
		for file in files:
			if file.get_extension().to_lower() in ["mp3", "ogg", "wav"]:
				_own.append(file)
		_own.shuffle()
		if _own.size() > 1 and _own[0].get_basename() == title:
			_own.reverse()
	while not _own.is_empty():
		var file: String = _own.pop_front()
		var path := folder().path_join(file)
		var stream: AudioStream
		match file.get_extension().to_lower():
			"mp3": stream = AudioStreamMP3.load_from_file(path)
			"ogg": stream = AudioStreamOggVorbis.load_from_file(path)
			"wav": stream = AudioStreamWAV.load_from_file(path)
		if stream == null or stream.get_length() < 1.0:
			push_warning("Cannot play %s" % file)
			continue
		title = file.get_basename()
		_now = 1 - _now
		_gains[_now] = _gain_for(path, stream)
		_players[_now].volume_linear = 0.0
		_fades[_now] = 0.0
		_players[_now].stream = stream
		_players[_now].play()
		return true
	return false


## Finished songs differ a lot in loudness. Listens to eight short pieces and works out how far to turn it down.
static func _gain_for(path: String, stream: AudioStream) -> float:
	if _known.has(path):
		return _known[path]
	var sum := 0.0
	var count := 0
	var reader := stream.instantiate_playback()
	for piece in 8:
		reader.start(stream.get_length() * (piece + 0.5) / 8.0)
		for frame in reader.mix_audio(1.0, 8192):
			sum += (frame.x * frame.x + frame.y * frame.y) / 2.0
			count += 1
	reader.stop()
	var level := sqrt(sum / maxi(count, 1))
	_known[path] = clampf(LOUDNESS / level, 0.1, 2.0) if level > 0.001 else 1.0
	return _known[path]


## `muffled` closes the sound off, as if from another room: when paused or just crashed.
func update(delta: float, wanted: float, muffled: bool) -> void:
	# Rises over a couple of seconds, falls away quickly.
	energy = move_toward(energy, wanted, delta * (0.45 if wanted > energy else 1.4))
	for i in 2:
		var player := _players[i]
		_fades[i] = move_toward(_fades[i], 1.0 if i == _now and song != "" else 0.0, delta / CROSSFADE)
		player.volume_linear = _fades[i] * _gains[i]
		if player.playing and i != _now and _fades[i] <= 0.0:
			player.stop()
	if title != "" and not _players[_now].playing:
		if not play_next():                                       # The folder was emptied: back to the song of the map.
			var id := song
			song = ""
			play_song(id)
	var both := _players[_now].stream as AudioStreamSynchronized
	if both:
		both.set_sync_stream_volume(1, maxf(SILENT_DB, linear_to_db(energy)))
	_filter.cutoff_hz = lerpf(_filter.cutoff_hz, 480.0 if muffled else 20000.0, 1.0 - exp(-delta * (9.0 if muffled else 4.0)))


func _exit_tree() -> void:
	for player in _players:
		player.stop()
