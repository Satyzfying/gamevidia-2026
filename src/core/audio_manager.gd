extends Node
## Plays registered music and one-shot effects. Add as the AudioManager Autoload after EventBus.

const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
const MASTER_BUS: StringName = &"Master"
const MUSIC_BUS: StringName = &"Music"
const SFX_BUS: StringName = &"SFX"
const MAX_SFX_VOICES: int = 8

var _streams: Dictionary[StringName, AudioStream] = {}
var _sfx_gains_db: Dictionary[StringName, float] = {}
var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _event_bus: EVENT_BUS_SCRIPT
var _playback_enabled: bool = not OS.has_feature("web")


func _enter_tree() -> void:
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	if _music_player == null:
		_music_player = _add_player(MUSIC_BUS)
		for voice_index: int in range(MAX_SFX_VOICES):
			_sfx_players.append(_add_player(SFX_BUS))

	_event_bus = get_node_or_null("/root/EventBus") as EVENT_BUS_SCRIPT
	if _event_bus != null and not _event_bus.play_sfx.is_connected(_on_play_sfx):
		_event_bus.play_sfx.connect(_on_play_sfx)


func _exit_tree() -> void:
	if is_instance_valid(_event_bus) and _event_bus.play_sfx.is_connected(_on_play_sfx):
		_event_bus.play_sfx.disconnect(_on_play_sfx)
	_event_bus = null
	stop_music()
	stop_effects()


## Register an approved, imported WAV, Ogg Vorbis, or MP3 under a nonempty ID.
## A repeated ID replaces the resource and its one-shot gain for future requests.
func register_stream(audio_name: StringName, stream: AudioStream, sfx_gain_db: float = 0.0) -> bool:
	if audio_name.is_empty() or stream == null or not stream.can_be_sampled() or not is_finite(sfx_gain_db):
		return false
	if stream is AudioStreamOggVorbis and stream.packet_sequence == null:
		return false
	if stream.get_length() <= 0.0:
		return false
	_streams[audio_name] = stream
	_sfx_gains_db[audio_name] = sfx_gain_db
	return true


## Return the registered resource, or null if the ID is unknown.
func get_stream(audio_name: StringName) -> AudioStream:
	return _streams.get(audio_name)


## In Web builds, call from a player click, tap, or key activation before requesting audio.
## Godot resumes the browser audio context on input. Earlier requests are dropped.
func enable_audio() -> void:
	_playback_enabled = true


## Start or replace the background track. An unavailable request leaves current music alone.
## Returns whether the player accepted the request.
func play_music(music_name: StringName, loop: bool = false) -> bool:
	var stream: AudioStream = _get_playable_stream(music_name)
	if stream == null:
		return false
	_music_player.stream = _with_music_loop(stream, loop)
	_music_player.play()
	return _music_player.has_stream_playback()


## Stop the current background track. Safe to call repeatedly.
func stop_music() -> void:
	if _music_player != null:
		_music_player.stop()


## Play a registered one-shot effect. Unknown, looping, and excess requests are dropped.
func play_sfx(sfx_name: StringName) -> bool:
	var stream: AudioStream = _get_playable_stream(sfx_name)
	if stream == null or _stream_loops(stream):
		return false
	for player: AudioStreamPlayer in _sfx_players:
		if not player.has_stream_playback():
			player.stream = stream
			player.volume_db = _sfx_gains_db.get(sfx_name, 0.0)
			player.play()
			return player.has_stream_playback()
	return false


## Releases active effect voices, except the specified cues.
func stop_effects(keep_sfx: StringName = &"", keep_other_sfx: StringName = &"") -> void:
	var kept_stream: AudioStream = get_stream(keep_sfx)
	var other_kept_stream: AudioStream = get_stream(keep_other_sfx)
	for player: AudioStreamPlayer in _sfx_players:
		if player.stream != kept_stream and player.stream != other_kept_stream:
			player.stop()


## Set linear volume on Master, Music, or SFX. Finite inputs are clamped to 0–1.
func set_volume(bus_name: StringName, linear_volume: float) -> bool:
	var bus_index: int = _get_volume_bus_index(bus_name)
	if bus_index < 0 or not is_finite(linear_volume):
		return false
	AudioServer.set_bus_volume_linear(bus_index, clampf(linear_volume, 0.0, 1.0))
	return true


## Read linear volume on Master, Music, or SFX. Returns -1 for an unavailable bus.
func get_volume(bus_name: StringName) -> float:
	var bus_index: int = _get_volume_bus_index(bus_name)
	if bus_index < 0:
		return -1.0
	return clampf(AudioServer.get_bus_volume_linear(bus_index), 0.0, 1.0)


func _on_play_sfx(sfx_name: StringName) -> void:
	play_sfx(sfx_name)


func _get_playable_stream(audio_name: StringName) -> AudioStream:
	if not _playback_enabled or not is_inside_tree() or is_queued_for_deletion():
		return null
	return get_stream(audio_name)


func _stream_loops(stream: AudioStream) -> bool:
	if stream is AudioStreamWAV:
		return stream.loop_mode != AudioStreamWAV.LOOP_DISABLED
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		return stream.loop
	return false


func _with_music_loop(stream: AudioStream, loop: bool) -> AudioStream:
	if stream is AudioStreamWAV:
		var loop_mode: AudioStreamWAV.LoopMode = (
			AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		)
		if stream.loop_mode == loop_mode:
			return stream
		var wav: AudioStreamWAV = stream.duplicate() as AudioStreamWAV
		if loop and wav.loop_end <= wav.loop_begin:
			wav.loop_begin = 0
			wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		wav.loop_mode = loop_mode
		return wav
	if (stream is AudioStreamOggVorbis or stream is AudioStreamMP3) and stream.loop != loop:
		var music: AudioStream = stream.duplicate() as AudioStream
		music.set(&"loop", loop)
		return music
	return stream


func _add_player(bus_name: StringName) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.bus = bus_name
	add_child(player)
	return player


func _ensure_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	# Grow in place to keep the Web sample driver's bus order aligned with AudioServer.
	var bus_index: int = AudioServer.bus_count
	AudioServer.bus_count = bus_index + 1
	AudioServer.set_bus_name(bus_index, bus_name)
	AudioServer.set_bus_send(bus_index, MASTER_BUS)


func _get_volume_bus_index(bus_name: StringName) -> int:
	if bus_name == MASTER_BUS or bus_name == MUSIC_BUS or bus_name == SFX_BUS:
		return AudioServer.get_bus_index(bus_name)
	return -1
