extends SceneTree

const BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
const AUDIO_SCRIPT: GDScript = preload("res://src/core/audio_manager.gd")
var _bus: BUS_SCRIPT
var _cast_count: int = 0
var _wins: int = 0
var _losses: int = 0
var _failures: int = 0
var _cues: Dictionary[StringName, int] = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_bus = root.get_node(^"EventBus") as BUS_SCRIPT
	_bus.spell_casted.connect(_on_cast)
	_bus.stage_cleared.connect(_on_win)
	_bus.game_over.connect(_on_loss)
	_bus.play_sfx.connect(_on_cue)
	var source: PackedScene = load("res://src/levels/daytime_session.tscn") as PackedScene
	var session: Node = source.instantiate()
	root.add_child(session)
	await _frames(3)
	_expect(_screen(session).scene_file_path == "res://src/ui/menus/main_menu.tscn", "Production boot opens the saved Menu")
	_screen(session).emit_signal(&"play_requested")
	await _frames(4)
	var stage: Node = _screen(session)
	var audio: AUDIO_SCRIPT = root.get_node(^"AudioManager") as AUDIO_SCRIPT
	_expect(audio.get_stream(&"main_menu_bgm") is AudioStreamOggVorbis
		and audio.get_stream(&"ult_ready") is AudioStreamOggVorbis
		and audio._music_player.has_stream_playback()
		and audio._music_player.stream is AudioStreamOggVorbis,
		"Production audio catalog is registered and the stage music has an active voice")
	var player: Node2D = stage.get_node(^"Player") as Node2D
	var opponents: Node = stage.get_node(^"Opponents")
	var guide: Node = stage.get_node(^"ControlsGuide")
	_expect(guide.get(&"basic_attack_charge") == 20 and guide.get(&"heal_charge_cost") == 25,
		"Production controls guide reflects actual combat charge rules")
	_expect(int(player.get(&"current_hp")) == 100 and opponents.get_child_count() == 2, "Fresh stage has player and both scouts")
	var binding: Node = stage.get_node(^"GameplayHud/HudBinding")
	_expect(binding.get(&"current_hp") == 100 and binding.get(&"max_ult_points") == 100
		and is_instance_valid(binding.get(&"target")), "Saved HUD receives initial HP, charge and target")
	_expect(not bool(stage.get_node(^"GameplayHud").get(&"show_phase_indicator")), "Legacy turn indicator remains hidden")

	var starting_position: Vector2 = player.position
	Input.action_press(&"move_right")
	await _frames(12)
	Input.action_release(&"move_right")
	_expect(player.position.x > starting_position.x + 10.0, "Actual WASD action moves the assembled player")
	var scout: Node2D = opponents.get_child(0) as Node2D
	var scout_visual: Node = scout.get_node(^"EnemyVisual")
	_expect(bool(scout_visual.call(&"is_targeted")), "The selected scout shows a real lock-on reticle")
	var second_visual: Node = opponents.get_child(1).get_node(^"EnemyVisual")
	_expect(bool(scout_visual.call(&"uses_artist_textures"))
		and bool(second_visual.call(&"uses_artist_textures"))
		and scout_visual.call(&"get_enemy_preset") != second_visual.call(&"get_enemy_preset"),
		"Both production scouts load distinct approved artist sprites")
	scout.position = player.position + Vector2(150.0, 0.0)
	await _frames(42)
	var shot: Node2D = _shot_from(scout)
	_expect(is_instance_valid(shot), "Actual production scout has an active projectile")
	_mouse(true)
	_extend()
	_key(KEY_ESCAPE)
	await _frames(4)
	_expect(paused and session.get_child_count() == 3, "Escape opens the real session Pause Menu")
	_mouse(false)
	var paused_position: Vector2 = shot.global_position if is_instance_valid(shot) else Vector2.ZERO
	await _frames(17)
	_expect(is_instance_valid(shot) and shot.global_position == paused_position, "Active projectile freezes")
	_key(KEY_ESCAPE)
	await _frames(3)
	_expect(not paused and session.get_child_count() == 2 and _cast_count == 0,
		"Release during pause is discarded without casting on resume")
	_expect(_cues.get(&"enemy_hit", 0) == 0, "Canceled spell never plays hit audio")
	_mouse(true)
	_extend()
	_mouse(false)
	_expect(_cast_count == 1 and binding.get(&"current_ult_points") == 20,
		"Fresh drag after resume applies a real attack and updates HUD charge")
	_expect(_cues.get(&"spell_cast", 0) == 1 and _cues.get(&"enemy_hit", 0) == 1,
		"Applied basic attack requests cast and hit audio once")

	for index: int in range(6):
		if opponents.has_node(^"Boss"):
			break
		_bus.spell_casted.emit(&"vertical")
		await _frames(3)
	_expect(opponents.has_node(^"Boss") and opponents.get_child_count() == 1, "Two scout defeats spawn one final boss")

	for index: int in range(8):
		if _wins > 0 or _losses > 0:
			break
		var spell: StringName = &"lightning" if int(player.get(&"ultimate_points")) == 100 else &"vertical"
		_bus.spell_casted.emit(spell)
		await _frames(3)
	_expect(_wins == 1 and _losses == 0 and _screen(session).scene_file_path == "res://src/ui/menus/outcome_screen.tscn",
		"Boss defeat publishes one Victory and swaps to the saved outcome")
	_expect(_cues.get(&"enemy_defeat", 0) == 3 and _cues.get(&"ultimate_attack", 0) == 1,
		"Defeats and the applied ultimate request their own effects")
	_screen(session).emit_signal(&"restart_requested")
	await _frames(4)
	var fresh: Node = _screen(session)
	var fresh_player: Node = fresh.get_node(^"Player")
	_expect(not is_instance_valid(player) and fresh_player.get(&"current_hp") == 100
		and fresh_player.get(&"ultimate_points") == 0 and not paused, "Restart disposes old actors and resets state")
	fresh_player.call(&"take_damage", 1000)
	await _frames(4)
	_expect(_losses == 1 and _wins == 1, "Lethal damage publishes one Game Over")
	_screen(session).emit_signal(&"main_menu_requested")
	await _frames(4)
	_expect(not paused and session.get_child_count() == 2 and _screen(session).scene_file_path == "res://src/ui/menus/main_menu.tscn",
		"Game Over returns to the real Main Menu")
	session.queue_free()
	await _frames(3)
	# Let the headless audio driver retire canceled playbacks before its shutdown.
	await create_timer(0.25).timeout
	if _failures == 0:
		print("DAY2 PRODUCTION SESSION PASS")
	quit(1 if _failures else 0)


func _screen(session: Node) -> Node:
	return session.get_child(1)


func _shot_from(enemy: Node) -> Node2D:
	for child: Node in enemy.get_children():
		if child is CharacterBody2D:
			return child as Node2D
	return null


func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame


func _key(code: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)


func _mouse(pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(420.0 if pressed else 560.0, 375.0)
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _extend() -> void:
	for index: int in range(1, 12):
		var event: InputEventMouseMotion = InputEventMouseMotion.new()
		event.position = Vector2(420.0 + index * 10.0, 375.0)
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(event)
		Input.flush_buffered_events()


func _on_cue(id: StringName) -> void:
	_cues[id] = int(_cues.get(id, 0)) + 1


func _on_cast(_spell: StringName) -> void:
	_cast_count += 1


func _on_win() -> void:
	_wins += 1


func _on_loss() -> void:
	_losses += 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("PRODUCTION FAIL: " + message)
