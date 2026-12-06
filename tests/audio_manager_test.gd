extends SceneTree

const AUDIO_MANAGER_SCRIPT: GDScript = preload("res://src/core/audio_manager.gd")
const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
const EFFECT_ID: StringName = &"fixture_effect"
const OTHER_EFFECT_ID: StringName = &"fixture_other_effect"
const MUSIC_ID: StringName = &"fixture_music"
const UNKNOWN_ID: StringName = &"fixture_unknown"
const SAMPLE_RATE_HZ: int = 44100
const SILENT_FRAME_COUNT: int = 11025

var _manager: AUDIO_MANAGER_SCRIPT
var _event_bus: EVENT_BUS_SCRIPT
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_event_bus = root.get_node("EventBus") as EVENT_BUS_SCRIPT
	var starting_connections: int = _event_bus.play_sfx.get_connections().size()
	AudioServer.set_bus_layout(AudioBusLayout.new())
	AudioServer.add_bus()
	var music_bus: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(music_bus, &"Music")
	AudioServer.set_bus_send(music_bus, &"Master")
	AudioServer.set_bus_volume_linear(music_bus, 0.5)

	_manager = AUDIO_MANAGER_SCRIPT.new()
	_manager.name = &"AudioManagerFixture"
	var effect: AudioStreamWAV = _make_silent_stream()
	_test_registry(effect)
	_expect(not _manager.play_sfx(EFFECT_ID), "Detached manager declines playback")
	root.add_child(_manager)
	_expect(_event_bus.play_sfx.get_connections().size() == starting_connections + 1,
		"EventBus gains one connection")
	_test_volumes(music_bus)
	await _test_playback(effect)
	await _test_music_transitions(effect)
	await _test_reentry(starting_connections)
	_manager.queue_free()
	# Give the audio driver time to retire stopped playbacks before engine shutdown.
	await create_timer(0.15).timeout
	_expect(_event_bus.play_sfx.get_connections().size() == starting_connections,
		"Freeing the manager removes the EventBus connection")
	if _failures == 0:
		print("SYS-02 PASS")
	quit(0 if _failures == 0 else 1)


func _test_registry(effect: AudioStreamWAV) -> void:
	_expect(_manager.get_stream(UNKNOWN_ID) == null, "Unknown ID looks up as null")
	_expect(not _manager.register_stream(&"", effect), "Empty IDs are rejected")
	_expect(not _manager.register_stream(EFFECT_ID, null), "Missing streams are rejected")
	_expect(not _manager.register_stream(EFFECT_ID, AudioStreamWAV.new()), "Empty WAV is rejected")
	_expect(not _manager.register_stream(EFFECT_ID, AudioStreamOggVorbis.new()), "Empty Ogg is rejected")
	_expect(not _manager.register_stream(EFFECT_ID, AudioStreamMP3.new()), "Empty MP3 is rejected")
	_expect(not _manager.register_stream(EFFECT_ID, AudioStreamGenerator.new()),
		"A stream incompatible with Web sample playback is rejected")
	_expect(_manager.register_stream(EFFECT_ID, _make_silent_stream()), "Stream registers")
	_expect(_manager.register_stream(EFFECT_ID, effect, 6.0), "Later registration can replace a stream and its gain")
	_expect(not _manager.register_stream(EFFECT_ID, null), "Invalid replacement is rejected")
	_expect(not _manager.register_stream(EFFECT_ID, effect, NAN), "Invalid effect gain is rejected")
	_expect(_manager.get_stream(EFFECT_ID) == effect, "Lookup returns the replacement resource")
	_expect(_manager.register_stream(OTHER_EFFECT_ID, _make_silent_stream()), "Second effect registers")
	_expect(_manager.register_stream(MUSIC_ID, effect), "Music can share a registered resource")


func _test_volumes(original_music_bus: int) -> void:
	_expect(AudioServer.get_bus_index(&"Music") == original_music_bus, "Existing Music bus is reused")
	_expect(is_equal_approx(_manager.get_volume(&"Music"), 0.5), "Existing mix is preserved")
	var sfx_bus: int = AudioServer.get_bus_index(&"SFX")
	_expect(sfx_bus >= 0 and AudioServer.get_bus_send(sfx_bus) == &"Master", "SFX bus routes to Master")
	_expect(_manager.set_volume(&"Master", 0.75), "Master volume can be set")
	_expect(_manager.set_volume(&"Music", -0.5), "Negative Music volume is clamped")
	_expect(_manager.set_volume(&"SFX", 1.5), "Excess SFX volume is clamped")
	_expect(is_equal_approx(_manager.get_volume(&"Master"), 0.75), "Master volume round-trips")
	_expect(_manager.get_volume(&"Music") == 0.0, "Zero Music volume round-trips")
	_expect(_manager.get_volume(&"SFX") == 1.0, "SFX maximum is unity gain")
	_expect(not _manager.set_volume(&"Master", NAN), "NaN is rejected")
	_expect(not _manager.set_volume(&"Master", INF), "Infinity is rejected")
	_expect(is_equal_approx(_manager.get_volume(&"Master"), 0.75), "Invalid values preserve volume")
	_expect(not _manager.set_volume(&"Other", 0.5), "Unknown bus writes are rejected")
	_expect(_manager.get_volume(&"Other") == -1.0, "Unknown bus reads return the documented sentinel")


func _test_playback(effect: AudioStreamWAV) -> void:
	# Simulate the manager's Web startup gate without claiming browser activation.
	_manager._playback_enabled = false
	_expect(not _manager.play_music(MUSIC_ID), "Music is gated before Web activation")
	_expect(not _manager.play_sfx(EFFECT_ID), "Direct SFX is gated before Web activation")
	_event_bus.play_sfx.emit(EFFECT_ID)
	_expect(_count_active_sfx() == 0, "EventBus SFX is gated before Web activation")
	_manager.enable_audio()
	_manager.enable_audio()
	_expect(_count_active_sfx() == 0, "Activation does not replay earlier requests")

	var music_player: AudioStreamPlayer = _manager._music_player
	_expect(music_player.bus == &"Music", "Music player uses the Music bus")
	_expect(_manager.play_music(MUSIC_ID, true), "Looped music request starts")
	var looped: AudioStreamWAV = music_player.stream as AudioStreamWAV
	_expect(looped != null and looped != effect and looped.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and looped.loop_begin == 0 and looped.loop_end == SILENT_FRAME_COUNT,
		"Loop uses the full WAV on a separate resource")
	_expect(effect.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Loop request leaves shared source intact")
	_expect(not _manager.play_music(UNKNOWN_ID) and music_player.stream == looped
		and music_player.has_stream_playback(), "Unknown music leaves current track alone")
	_expect(_manager.play_music(MUSIC_ID), "One-shot music replaces looped playback")
	_expect(music_player.stream == effect, "One-shot playback uses the registered source")
	_manager.stop_music()
	_manager.stop_music()
	_expect(not music_player.has_stream_playback(), "Stop clears playback and is safe to repeat")
	_expect(_manager.register_stream(&"fixture_looped", looped), "Pre-looped resource registers")
	_expect(not _manager.play_sfx(&"fixture_looped"), "Looping SFX cannot occupy a voice indefinitely")
	_expect(_manager.play_music(&"fixture_looped"), "Explicit one-shot works on pre-looped music")
	var one_shot: AudioStreamWAV = music_player.stream as AudioStreamWAV
	_expect(one_shot.loop_mode == AudioStreamWAV.LOOP_DISABLED
		and looped.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Disabling a loop preserves the import")

	_event_bus.play_sfx.emit(UNKNOWN_ID)
	_expect(not _manager.play_sfx(UNKNOWN_ID) and _count_active_sfx() == 0, "Unknown effects are ignored")
	_event_bus.play_sfx.emit(EFFECT_ID)
	_expect(_count_active_sfx() == 1, "One EventBus request uses one voice")
	_expect(is_equal_approx(_manager._sfx_players[0].volume_db, 6.0), "A voice uses the registered one-shot gain")
	for voice_index: int in range(1, AUDIO_MANAGER_SCRIPT.MAX_SFX_VOICES):
		_expect(_manager.play_sfx(OTHER_EFFECT_ID), "SFX voice %d accepts playback" % voice_index)
	_expect(not _manager.play_sfx(OTHER_EFFECT_ID), "A full pool drops the newest request")
	_event_bus.play_sfx.emit(OTHER_EFFECT_ID)
	_expect(_count_active_sfx() == AUDIO_MANAGER_SCRIPT.MAX_SFX_VOICES
		and _manager._sfx_players[0].stream == effect, "Overflow keeps existing voices intact")
	for player: AudioStreamPlayer in _manager._sfx_players:
		_expect(player.bus == &"SFX", "Effect voices use the SFX bus")
	await create_timer(0.75).timeout
	_expect(_count_active_sfx() == 0, "Finished effects release their voices")
	_expect(not music_player.has_stream_playback(), "One-shot music finishes")
	_expect(_manager.play_sfx(OTHER_EFFECT_ID), "An effect can play again after the pool drains")
	_expect(is_zero_approx(_manager._sfx_players[0].volume_db), "A reused voice resets gain for a different cue")


func _test_music_transitions(effect: AudioStreamWAV) -> void:
	var second_track: AudioStreamWAV = _make_silent_stream()
	_expect(_manager.register_stream(&"fixture_music_b", second_track), "Second music track registers")
	var bus_count_before: int = AudioServer.bus_count
	var child_count_before: int = _manager.get_child_count()
	_manager.set_volume(&"Music", 0.42)

	_expect(_manager.transition_music(MUSIC_ID, true, 0.05, 0.08, 0.0),
		"transition_music starts first looped track smoothly")
	_expect(_manager.get_current_music_id() == MUSIC_ID and not _manager.is_music_fading_out(),
		"Active music ID tracks the current stream")
	await create_timer(0.12).timeout
	_expect(is_equal_approx(_manager._music_player.volume_db, 0.0)
		and is_equal_approx(_manager.get_volume(&"Music"), 0.42),
		"Fade-in settles at 0 dB without mutating Music bus volume")
	var stream_before_same: AudioStream = _manager._music_player.stream
	_expect(_manager.transition_music(MUSIC_ID, true, 0.08, 0.08, -4.0),
		"Same-track transition adjusts gain without restarting")
	await create_timer(0.12).timeout
	_expect(_manager._music_player.stream == stream_before_same
		and is_equal_approx(_manager._music_player.volume_db, -4.0)
		and is_equal_approx(_manager.get_volume(&"Music"), 0.42),
		"Same-track volume trim preserves stream continuity and Music bus preference")

	_expect(_manager.transition_music(&"fixture_music_b", true, 0.08, 0.08, 0.0),
		"Cross-transition starts from first track to second track")
	await create_timer(0.24).timeout
	_expect(_manager.get_current_music_id() == &"fixture_music_b"
		and _manager._music_player.has_stream_playback()
		and is_equal_approx(_manager._music_player.volume_db, 0.0),
		"Cross-transition swaps stream cleanly and restores 0 dB")

	_manager.fade_out_music(0.10)
	_expect(_manager.is_music_fading_out() and _manager.get_current_music_id() == &"",
		"fade_out_music marks fade-out state immediately")
	await create_timer(0.18).timeout
	_expect(not _manager.is_music_fading_out() and not _manager._music_player.has_stream_playback()
		and is_zero_approx(_manager._music_player.volume_db),
		"fade_out_music stops playback cleanly and resets player gain")
	_expect(_manager.get_child_count() == child_count_before and AudioServer.bus_count == bus_count_before,
		"Music transitions reuse the single music player and existing buses without duplicates")


func _test_reentry(starting_connections: int) -> void:
	var bus_count: int = AudioServer.bus_count
	var child_count: int = _manager.get_child_count()
	_expect(_manager.play_music(MUSIC_ID, true), "Looped music can start again")
	await create_timer(0.5).timeout
	_expect(_manager._music_player.has_stream_playback(), "Looped music stays active past one playthrough")
	_expect(_manager.play_sfx(EFFECT_ID), "An effect is active before the manager exits")
	root.remove_child(_manager)
	_expect(_event_bus.play_sfx.get_connections().size() == starting_connections,
		"Leaving the tree disconnects from EventBus")
	_event_bus.play_sfx.emit(EFFECT_ID)
	_expect(_count_active_sfx() == 0 and not _manager._music_player.has_stream_playback(),
		"Leaving the tree stops playback")
	root.add_child(_manager)
	_expect(_event_bus.play_sfx.get_connections().size() == starting_connections + 1,
		"Re-entry reconnects exactly once")
	_expect(_manager.get_child_count() == child_count and AudioServer.bus_count == bus_count,
		"Re-entry reuses players and buses")
	_event_bus.play_sfx.emit(EFFECT_ID)
	_expect(_count_active_sfx() == 1, "A request after re-entry uses one voice")


func _make_silent_stream() -> AudioStreamWAV:
	# Dummy PCM bytes stay in memory for headless request and voice-lifetime assertions.
	var data: PackedByteArray = PackedByteArray()
	data.resize(SILENT_FRAME_COUNT)
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.mix_rate = SAMPLE_RATE_HZ
	stream.data = data
	return stream


func _count_active_sfx() -> int:
	var count: int = 0
	for player: AudioStreamPlayer in _manager._sfx_players:
		if player.has_stream_playback():
			count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("SYS-02 FAIL: " + message)
