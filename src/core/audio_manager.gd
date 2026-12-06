extends Node
## Plays registered music and one-shot effects. Add as the AudioManager Autoload after EventBus.

const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
const MASTER_BUS: StringName = &"Master"
const MUSIC_BUS: StringName = &"Music"
const SFX_BUS: StringName = &"SFX"
const MAX_SFX_VOICES: int = 8
const WEB_SFX_COALESCE_MSEC: int = 50
const MUSIC_SILENT_DB: float = -40.0
const PREFERENCE_PATH: String = "user://audio.cfg"
const PREFERENCE_SECTION: String = "volume"

var _streams: Dictionary[StringName, AudioStream] = {}
var _sfx_gains_db: Dictionary[StringName, float] = {}
var _last_sfx_ms: Dictionary[StringName, int] = {}
var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _event_bus: EVENT_BUS_SCRIPT
var _playback_enabled: bool = not OS.has_feature("web")
var _music_tween: Tween
var _current_music_id: StringName = &""
var _current_music_loop: bool = false
var _current_music_target_db: float = 0.0
var _music_fading_out: bool = false
var _music_swap_pending: bool = false
var _preference_path: String = PREFERENCE_PATH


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


## Start or replace the background track immediately. An unavailable request leaves current music alone.
## Returns whether the player accepted the request.
func play_music(music_name: StringName, loop: bool = false) -> bool:
	var stream: AudioStream = _get_playable_stream(music_name)
	if stream == null:
		return false
	_kill_music_tween()
	_music_fading_out = false
	_music_swap_pending = false
	_current_music_id = music_name
	_current_music_loop = loop
	_current_music_target_db = 0.0
	_music_player.volume_db = 0.0
	_music_player.stream = _with_music_loop(stream, loop)
	_music_player.play()
	return _music_player.has_stream_playback()


## Return the currently active (non-fading-out) music ID, or empty StringName if silent.
func get_current_music_id() -> StringName:
	if _music_player != null and _music_player.has_stream_playback() and not _music_fading_out:
		return _current_music_id
	return &""


## Return whether the background music player is currently fading out toward silence.
func is_music_fading_out() -> bool:
	return _music_fading_out


## Return the target per-player gain offset (dB) of the active background track.
func get_music_target_volume_db() -> float:
	return _current_music_target_db


## Smoothly transition to a registered music track on the single music player.
## If the same track and loop mode are already playing, preserves continuity without restarting
## and smoothly adjusts the per-player volume offset (without mutating the Music bus volume).
func transition_music(
	music_name: StringName,
	loop: bool = true,
	fade_out_seconds: float = 0.40,
	fade_in_seconds: float = 0.40,
	target_volume_db: float = 0.0,
) -> bool:
	if not is_finite(fade_out_seconds) or not is_finite(fade_in_seconds) or not is_finite(target_volume_db):
		return false
	var stream: AudioStream = _get_playable_stream(music_name)
	if stream == null:
		return false
	var target_db: float = clampf(target_volume_db, MUSIC_SILENT_DB, 6.0)
	var fade_out: float = maxf(fade_out_seconds, 0.0)
	var fade_in: float = maxf(fade_in_seconds, 0.0)
	var playing_now: bool = _music_player.has_stream_playback()

	if playing_now and _music_swap_pending and _current_music_id == music_name \
			and _current_music_loop == loop and is_equal_approx(_current_music_target_db, target_db):
		return true

	if playing_now and not _music_swap_pending and _current_music_id == music_name and _current_music_loop == loop:
		if _music_fading_out or not is_equal_approx(_current_music_target_db, target_db) \
				or not is_equal_approx(_music_player.volume_db, target_db):
			_kill_music_tween()
			_music_fading_out = false
			_current_music_target_db = target_db
			if fade_in > 0.01:
				_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
				_music_tween.tween_property(_music_player, "volume_db", target_db, fade_in) \
					.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			else:
				_music_player.volume_db = target_db
		return true

	_kill_music_tween()
	_music_fading_out = false
	_music_swap_pending = false
	_current_music_id = music_name
	_current_music_loop = loop
	_current_music_target_db = target_db
	var next_stream: AudioStream = _with_music_loop(stream, loop)

	if playing_now and fade_out > 0.01:
		var start_db: float = MUSIC_SILENT_DB if fade_in > 0.01 else target_db
		_music_swap_pending = true
		_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_music_tween.tween_property(_music_player, "volume_db", MUSIC_SILENT_DB, fade_out) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_music_tween.tween_callback(_swap_music_stream.bind(next_stream, start_db))
		if fade_in > 0.01:
			_music_tween.tween_property(_music_player, "volume_db", target_db, fade_in) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		return true

	_music_player.stream = next_stream
	_music_player.volume_db = MUSIC_SILENT_DB if fade_in > 0.01 else target_db
	_music_player.play()
	if fade_in > 0.01 and _music_player.has_stream_playback():
		_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_music_tween.tween_property(_music_player, "volume_db", target_db, fade_in) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return _music_player.has_stream_playback()


## Smoothly fade out and stop the current background track without mutating the Music bus volume.
func fade_out_music(duration: float = 0.35) -> void:
	if _music_player == null or not _music_player.has_stream_playback():
		stop_music()
		return
	if not is_finite(duration) or duration <= 0.01 or not is_inside_tree():
		stop_music()
		return
	_kill_music_tween()
	_music_fading_out = true
	_music_swap_pending = false
	_current_music_target_db = MUSIC_SILENT_DB
	_music_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_property(_music_player, "volume_db", MUSIC_SILENT_DB, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_music_tween.tween_callback(_finish_music_fade_out)


## Stop the current background track immediately. Safe to call repeatedly.
func stop_music() -> void:
	_kill_music_tween()
	_music_fading_out = false
	_music_swap_pending = false
	_current_music_id = &""
	_current_music_loop = false
	_current_music_target_db = 0.0
	if _music_player != null:
		_music_player.stop()
		_music_player.volume_db = 0.0


## Play a registered one-shot effect. Unknown, looping, and excess requests are dropped.
func play_sfx(sfx_name: StringName) -> bool:
	var stream: AudioStream = _get_playable_stream(sfx_name)
	if stream == null or _stream_loops(stream):
		return false
	# WEB-PERF-01: Coalesce duplicate simultaneous identical SFX (e.g. 6x enemy_defeat on multi-kill
	# Lightning) on single-threaded Web to avoid parallel Ogg Vorbis decode spikes and clipping.
	if OS.has_feature("web"):
		var now_ms: int = Time.get_ticks_msec()
		var prev_ms: int = _last_sfx_ms.get(sfx_name, -WEB_SFX_COALESCE_MSEC)
		if now_ms - prev_ms < WEB_SFX_COALESCE_MSEC:
			return true
		_last_sfx_ms[sfx_name] = now_ms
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


## Persists the player's Music and SFX bus volumes (Settings screen). Returns whether storage succeeded.
func save_volume_preferences() -> bool:
	var config: ConfigFile = ConfigFile.new()
	for bus_name: StringName in [MUSIC_BUS, SFX_BUS]:
		config.set_value(PREFERENCE_SECTION, String(bus_name).to_lower(), get_volume(bus_name))
	return config.save(_preference_path) == OK


## Applies saved Music and SFX volumes when present. Missing, invalid or non-finite entries keep the current mix.
func load_volume_preferences() -> bool:
	var config: ConfigFile = ConfigFile.new()
	if config.load(_preference_path) != OK:
		return false
	var applied: bool = false
	for bus_name: StringName in [MUSIC_BUS, SFX_BUS]:
		var saved: Variant = config.get_value(PREFERENCE_SECTION, String(bus_name).to_lower(), null)
		if (saved is float or saved is int) and is_finite(float(saved)):
			if set_volume(bus_name, float(saved)):
				applied = true
	return applied


func _on_play_sfx(sfx_name: StringName) -> void:
	play_sfx(sfx_name)


func _kill_music_tween() -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = null


func _swap_music_stream(next_stream: AudioStream, start_db: float) -> void:
	_music_swap_pending = false
	if _music_player == null or next_stream == null or not _playback_enabled:
		return
	_music_player.stream = next_stream
	_music_player.volume_db = start_db
	_music_player.play()


func _finish_music_fade_out() -> void:
	_music_tween = null
	_music_fading_out = false
	_music_swap_pending = false
	_current_music_id = &""
	_current_music_loop = false
	_current_music_target_db = 0.0
	if _music_player != null:
		_music_player.stop()
		_music_player.volume_db = 0.0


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
