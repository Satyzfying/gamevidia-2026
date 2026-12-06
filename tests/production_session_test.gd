extends SceneTree

const BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
const AUDIO_SCRIPT: GDScript = preload("res://src/core/audio_manager.gd")
const HORIZONTAL_HINT: String = "Hold Left Click and draw a horizontal line to hit.  •  T skips."
const VERTICAL_HINT: String = "Hold Left Click and draw a vertical line to hit.  •  T skips."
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
	var audio: AUDIO_SCRIPT = root.get_node(^"AudioManager") as AUDIO_SCRIPT
	var source: PackedScene = load("res://src/levels/daytime_session.tscn") as PackedScene
	var session: Node = source.instantiate()
	root.add_child(session)
	await _frames(3)
	_expect(_screen(session).scene_file_path == "res://src/ui/menus/main_menu.tscn", "Production boot opens the saved Menu")
	_expect(audio._music_player.has_stream_playback()
		and audio.get_current_music_id() == &"configured_menu_music"
		and audio._music_player.stream == audio.get_stream(&"main_menu_bgm"),
		"BATCH-BGM-01: Production Main Menu starts Adventure seamlessly")
	_expect(audio.get_stream(&"main_menu_bgm") is AudioStreamOggVorbis
		and audio.get_stream(&"gameplay_bgm") is AudioStreamOggVorbis,
		"Both approved final OGG music resources are registered")
	_expect(is_equal_approx(audio.get_volume(&"SFX"), 0.66)
		and is_equal_approx(audio.get_volume(&"Music"), 0.42), "Production audio bus mix is applied")
	var menu_music_stream: AudioStream = audio._music_player.stream
	var music_child_count_before: int = audio.get_child_count()
	_screen(session).emit_signal(&"play_requested")
	_expect(_has_effect(audio, &"ui_click"), "START plays its effect on the SFX bus")
	await _finish_opening(session, false)
	await _frames(4)
	var stage: Node = _screen(session)
	_expect(audio._music_player.has_stream_playback()
		and audio.get_current_music_id() == &"configured_menu_music"
		and audio._music_player.stream == menu_music_stream,
		"BATCH-BGM-01: Adventure continues smoothly through Opening into the initial safe tutorial without restarting")
	var player: Node2D = stage.get_node(^"Player") as Node2D
	var player_visual: PlayerVisual = player.get_node(^"PlayerVisual") as PlayerVisual
	var mascot: MascotVisual = player.get_node(^"MascotVisual") as MascotVisual
	var opponents: Node = stage.get_node(^"Opponents")
	var scout: Node2D = opponents.get_child(0) as Node2D
	var second_scout: Node2D = opponents.get_child(1) as Node2D
	var scout_spawn: Vector2 = Vector2(870.0, 255.0)
	var second_spawn: Vector2 = Vector2(1030.0, 485.0)
	var guide: Node = stage.get_node(^"ControlsGuide")
	var tutorial: Label = stage.find_child("TutorialHint", true, false) as Label
	var tutorial_dialogue: DialogueOverlay = stage.get_node_or_null(^"Tutorial/TutorialDialogue") as DialogueOverlay
	_expect(tutorial_dialogue != null and tutorial_dialogue.sequence.is_active()
		and tutorial_dialogue.layer == DialogueOverlay.MODAL_LAYER and not bool(player.get(&"input_enabled")),
		"Opening completion enters the blocking tutorial dialogue on the modal layer in the production stage")
	_key(KEY_H)
	_expect(not paused and not bool(guide.call(&"is_expanded")), "Blocking dialogue takes precedence over the collapsed guide")
	var initial_casts: int = _cast_count
	_mouse(false)
	_key(KEY_SPACE, true)
	_expect(tutorial_dialogue != null and tutorial_dialogue.sequence.is_active(),
		"Inherited release and Space echo cannot advance the tutorial")
	await _frames(12)
	_expect(scout.position == scout_spawn and second_scout.position == second_spawn,
		"Both scouts stay at their authored spawns during the blocking dialogue")
	_finish_tutorial_intro()
	_expect(_cast_count == initial_casts, "Completing tutorial dialogue does not cast a spell")
	_expect(tutorial != null and tutorial.visible and tutorial.text.begins_with("Move with WASD"),
		"The first play shows a movement hint despite the automatic lock")
	if tutorial == null:
		session.queue_free()
		quit(1)
		return
	_expect(guide.get(&"basic_hit_charge") == 15 and guide.get(&"heal_charge_cost") == 25,
		"Production controls guide reflects actual combat charge rules")
	_expect(int(player.get(&"current_hp")) == 5 and opponents.get_child_count() == 2, "Fresh stage has player and both scouts")
	var binding: Node = stage.get_node(^"GameplayHud/HudBinding")
	var hud: GameplayHud = stage.get_node(^"GameplayHud") as GameplayHud
	var hp_meter: ProgressBar = hud.find_child("HpBar", true, false) as ProgressBar
	var hp_number: Label = hud.find_child("HpValueLabel", true, false) as Label
	_expect(hud.get_filled_heart_count() == 5 and not hp_meter.visible and not hp_number.visible,
		"Production shows five hearts without the redundant meter or number")
	var target_hp_label: Label = stage.find_child("TargetHpLabel", true, false) as Label
	var target_panel: Control = stage.find_child("TargetPanel", true, false) as Control
	_expect(binding.get(&"current_hp") == 5 and binding.get(&"max_ult_points") == 100
		and is_instance_valid(binding.get(&"target")), "Saved HUD receives initial HP, charge and target")
	_expect(target_hp_label != null and target_hp_label.visible and target_hp_label.text == "HP 60 / 60",
		"Saved HUD initializes the reactive target HP readout for a training scout")
	_expect(target_panel != null and target_panel.get_global_rect().end.y < 100.0,
		"TargetPanel with reactive HP readout clears the top-right PauseButton")
	_expect(not bool(stage.get_node(^"GameplayHud").get(&"show_phase_indicator")), "Legacy turn indicator remains hidden")

	var platform_sprite: Sprite2D = player_visual.get_platform_sprite()
	var player_collider: CollisionShape2D = player.get_node(^"CollisionShape2D") as CollisionShape2D
	_expect(platform_sprite != null and platform_sprite.visible
		and platform_sprite.texture.resource_path.ends_with("mascot_canvas_pad.png")
		and platform_sprite.get_index() < player_visual.get_sprite().get_index()
		and player_collider != null and player_collider.shape is CircleShape2D
		and is_equal_approx((player_collider.shape as CircleShape2D).radius, 16.0),
		"BATCH-PLATFORM: Artist platform renders behind Felice in DaytimeStage without altering collider radius")
	var platform_start_global: Vector2 = platform_sprite.global_position
	var starting_position: Vector2 = player.position
	Input.action_press(&"move_right")
	await _frames(22)
	Input.action_release(&"move_right")
	_expect(player.position.x > starting_position.x + 10.0, "Actual WASD action moves the assembled player")
	_expect(platform_sprite.global_position.is_equal_approx(platform_start_global + (player.position - starting_position))
		and is_zero_approx(platform_sprite.global_rotation),
		"BATCH-PLATFORM: Flying platform tracks Felice's movement 1:1 while staying upright")
	_expect(tutorial.text.begins_with("Press E"), "Actual displacement advances the intro to manual targeting")
	_expect(scout.position == scout_spawn and second_scout.position == second_spawn,
		"Scouts remain stationary through the movement lesson")
	var scout_visual: EnemyVisual = scout.get_node(^"EnemyVisual") as EnemyVisual
	var scout_height: float = scout_visual.display_height
	_expect(scout_visual.is_targeted(), "The selected scout shows a real lock-on reticle")
	_check_enemy_art(scout, EnemyVisual.EnemyPreset.ROBOT)
	_check_enemy_art(opponents.get_child(1) as Node2D, EnemyVisual.EnemyPreset.STRAWBERRY)
	# Bring one scout within attack range to exercise the safety gate.
	var safe_position: Vector2 = player.position + Vector2(150.0, 0.0)
	scout.position = safe_position
	await _frames(42)
	_expect(scout.position == safe_position
		and second_scout.position == second_spawn and not bool(scout.get(&"attacks_enabled"))
		and stage.get_node(^"Projectiles").get_child_count() == 0 and player.get(&"current_hp") == 5,
		"A scout within attack range cannot fire or harm the player in safe onboarding")
	_mouse(true)
	_extend()
	_key(KEY_H)
	_expect(paused and bool(guide.call(&"is_expanded")) and session.get_child_count() == 2,
		"H expands the guide and owns the pause without another overlay")
	var guide_frozen_player: Vector2 = player.position
	Input.action_press(&"move_right")
	_key(KEY_ESCAPE)
	await _frames(5)
	Input.action_release(&"move_right")
	_expect(paused and player.position == guide_frozen_player and session.get_child_count() == 2,
		"The guide freezes movement and prevents conflicting Pause Menu input")
	_repeat_combat_stroke()
	_mouse(true)
	_extend()
	_key(KEY_H)
	_mouse(false)
	_expect(not paused and not bool(guide.call(&"is_expanded")) and _cast_count == 0,
		"H collapses the guide and the inherited mouse release cannot cast")
	_mouse(true)
	_extend()
	_key(KEY_ESCAPE)
	await _frames(4)
	_expect(paused and session.get_child_count() == 3, "Escape opens the real session Pause Menu")
	_key(KEY_H)
	_expect(paused and not bool(guide.call(&"is_expanded")), "The Pause Menu retains sole pause ownership")
	_mouse(false)
	var paused_position: Vector2 = scout.global_position
	await _frames(17)
	_expect(scout.global_position == paused_position and not bool(scout.get(&"attacks_enabled")),
		"Pausing freezes the scout and keeps the safe attack gate")
	var clicks_before_resume: int = _cues.get(&"ui_click", 0)
	_key(KEY_ESCAPE)
	_expect(_cues.get(&"ui_click", 0) == clicks_before_resume + 1 and _has_effect(audio, &"ui_click"),
		"Pause controls play their effect while the gameplay tree is paused")
	await _frames(3)
	_expect(not paused and session.get_child_count() == 2 and _cast_count == 0,
		"Release during pause is discarded without casting on resume")
	_expect(_cues.get(&"enemy_hit", 0) == 0 and _cues.get(&"attack_impact", 0) == 0,
		"Canceled spell never plays hit audio")
	_mouse(true)
	_mouse(false)
	_expect(_has_effect(audio, &"invalid_gesture"), "A rejected stroke plays its feedback")
	var spell_notice: Label = stage.find_child("SpellNotice", true, false) as Label
	_expect(spell_notice.visible and spell_notice.text == "Gesture not recognized.",
		"An unrecognized gesture shows its own functional feedback")
	_expect(tutorial.text.begins_with("Press E"), "An invalid gesture cannot advance the tutorial")
	var selector: Node = player.get_node(^"TargetSelector")
	selector.call(&"cycle_target")
	_expect(_has_effect(audio, &"target_switch"), "Changing lock-on targets plays its feedback")
	_expect(tutorial.text.begins_with("Press E"), "A lock change outside the E input path cannot complete the targeting hint")
	_key(KEY_E)
	var stage_tutorial: Node = stage.get_node(^"Tutorial")
	var horizontal_diag_rect: Rect2 = stage_tutorial.call(&"get_diagram_rect")
	_expect(tutorial.text == HORIZONTAL_HINT, "Manual E cycling advances to the basic spell hint")
	_expect(stage_tutorial.call(&"get_active_diagram") == &"horizontal"
		and horizontal_diag_rect.size.is_equal_approx(Vector2(128.0, 128.0))
		and not horizontal_diag_rect.intersects(tutorial.get_global_rect()),
		"BATCH-GUIDE: Horizontal practice displays Quinta's horizontal diagram below TutorialHint")
	selector.call(&"clear_target")
	var combat: Node = stage.get(&"_combat") as Node
	_expect(not bool(combat.call(&"resolve_spell", &"horizontal"))
		and tutorial.text == HORIZONTAL_HINT, "A rejected basic cast cannot finish the spell hint")
	_expect(spell_notice.text == "No target in range.", "A recognized strike identifies its resolver rejection")
	selector.call(&"acquire_nearest")
	combat.call(&"resolve_spell", &"lightning")
	_expect(spell_notice.text == "Fill the gauge to cast Lightning.", "Lightning reports insufficient POWER")
	combat.call(&"resolve_spell", &"love")
	_expect(spell_notice.text == "Health is already full.", "Love reports full HP")
	_mouse(true)
	_extend()
	_mouse(false)
	_expect(_cast_count == 1 and scout.get(&"current_hp") == 36 and binding.get(&"current_ult_points") == 15,
		"A fresh basic hit applies damage and grants its on-hit charge")
	_expect(binding.get(&"target_current_hp") == 36 and binding.get(&"target_max_hp") == 60,
		"The saved HUD binding caches the active scout's HP")
	_expect(target_hp_label != null and target_hp_label.visible and target_hp_label.text == "HP 36 / 60",
		"The saved HUD reflects applied scout damage immediately")
	_expect(tutorial.text == VERTICAL_HINT and not bool(scout.get(&"attacks_enabled")),
		"An applied horizontal hit advances to vertical practice and keeps aggression disabled")
	_expect(stage_tutorial.call(&"get_active_diagram") == &"vertical"
		and (stage_tutorial.call(&"get_diagram_rect") as Rect2).size.is_equal_approx(Vector2(128.0, 128.0)),
		"BATCH-GUIDE: Vertical practice displays Quinta's vertical diagram")
	_expect(scout.global_position == paused_position and second_scout.position == second_spawn,
		"Targeting and a successful basic hit leave the scouts stationary")
	_expect(player_visual.get_current_pose() == PlayerVisual.Pose.ATTACK_HORIZONTAL
		and scout_visual.get_pose_slot() == EnemyVisual.PoseSlot.POSE_2,
		"Applied horizontal damage shows its artist pose and the scout hit pose")
	_expect(_cues.get(&"spell_cast", 0) == 1 and _cues.get(&"enemy_hit", 0) == 1,
		"Applied basic attack requests cast and hit audio once")
	var feedback: Node = stage.get(&"_feedback") as Node
	var numbers: Array[Node] = feedback.find_children("FloatingNumber_*", "", false, false)
	var damage_label: Node2D = numbers.back() as Node2D if not numbers.is_empty() else null
	_expect(damage_label != null and damage_label.global_position.y < scout.global_position.y - 50.0,
		"Damage text starts above the enlarged scout")

	await _frames(22)
	scout.position = player.position + Vector2(150.0, 0.0)
	_draw_stroke(PackedVector2Array([Vector2(560, 255), Vector2(560, 410)]))
	_expect(scout.get(&"current_hp") == 6 and player.get(&"ultimate_points") == 30,
		"Another landed basic hit earns its on-hit charge")
	_expect(tutorial.visible and not bool(scout.get(&"attacks_enabled")) and opponents.get_child_count() == 2,
		"QA-23: Landing both basic hits does not end Safe Training while practice enemies remain alive")
	_expect(stage_tutorial.call(&"get_active_diagram") == &""
		and (stage_tutorial.call(&"get_diagram_rect") as Rect2) == Rect2(),
		"BATCH-GUIDE: Completing basic practice clears the spell diagram cleanly")
	scout.call(&"die")
	await _frames(2)
	_expect(tutorial.visible and opponents.get_child_count() == 1 and bool(stage.get(&"_training_active")),
		"QA-23: Defeating only one practice enemy keeps Safe Training active until both are defeated")
	second_scout.call(&"die")
	await _frames(2)
	_expect(target_hp_label != null and not target_hp_label.visible and target_hp_label.text == "",
		"Defeating both practice enemies clears the reactive target HP readout")
	_expect(not tutorial.visible and not tutorial_dialogue.visible and not bool(stage.get(&"_training_active")),
		"QA-23: Defeating both practice enemies ends Safe Training and enters transition cleanly")
	await _pause_intermission(session, stage, 3, 30, 1)
	_expect("+15 POWER" in tutorial.text and not ("heart" in tutorial.text.to_lower()),
		"Combat starts with POWER guidance and waits for first damage before offering Healing")
	_expect(tutorial_dialogue.visible and not bool(guide.call(&"is_expanded")),
		"The optional caption starts with a collapsed guide")
	_key(KEY_H)
	_expect(paused and not tutorial_dialogue.visible, "The modal guide does not overlap a live tutorial caption")
	_key(KEY_H)
	_expect(not paused and tutorial_dialogue.visible and not bool(guide.call(&"is_expanded")),
		"Closing the guide restores the active caption and collapsed state")
	var stage_pause: PauseMenu = null
	for child: Node in stage.get_children():
		if child is PauseMenu:
			stage_pause = child as PauseMenu
			break
	_expect(tutorial_dialogue.layer == DialogueOverlay.CAPTION_LAYER and stage_pause != null and stage_pause.layer == 20,
		"Non-blocking tutorial caption renders below the pause button and pause overlay layers")
	_key(KEY_ESCAPE)
	await _frames(3)
	var pause_adapter: Node = session.get_node_or_null(^"PauseOverlay")
	var pause_overlay_view: PauseMenu = pause_adapter.get_child(0) as PauseMenu if pause_adapter != null and pause_adapter.get_child_count() > 0 else null
	_expect(paused and pause_overlay_view != null and stage_pause != null
		and pause_overlay_view.layer > stage_pause.layer
		and pause_overlay_view.layer > tutorial_dialogue.layer,
		"Pause overlay renders strictly above both the stage pause button and non-blocking tutorial caption")
	_key(KEY_ESCAPE)
	await _frames(2)
	_expect(not paused and tutorial_dialogue.visible and stage_pause != null and stage_pause.get_pause_button().visible,
		"Resuming from pause preserves both the active tutorial caption and corner pause button")
	_expect(not is_instance_valid(scout) and not is_instance_valid(second_scout), "Combat starts with a fresh roster")
	scout = selector.get(&"current_target") as Node2D
	second_scout = opponents.get_child(1) as Node2D
	var launch_offsets: Array[float] = []
	scout.connect(&"attack_fired", func(_count: int) -> void:
		var fired_shot: Node2D = stage.get_node(^"Projectiles").get_child(-1) as Node2D
		if fired_shot != null:
			launch_offsets.append(scout.global_position.distance_to(fired_shot.global_position)),
		CONNECT_ONE_SHOT)
	scout.position = player.position + Vector2(150, 0)
	second_spawn = second_scout.position
	await _frames(42)
	_expect(stage.get_node(^"Projectiles").get_child_count() > 0, "The production scout fires after the safe lesson")
	_expect(second_scout.position.distance_to(player.position) < second_spawn.distance_to(player.position),
		"Finishing the safe lesson restores pursuit outside attack range")
	_expect(launch_offsets.size() == 1 and is_equal_approx(launch_offsets[0], 32.0),
		"The first projectile spawns outside the scaled scout collider")
	_bus.spell_casted.emit(&"vertical")
	_expect(target_hp_label.visible and target_hp_label.text == "HP 30 / 60", "Combat hit updates reactive target HP")
	await _frames(22)
	_bus.spell_casted.emit(&"vertical")
	_expect(player.get(&"ultimate_points") == 60 and binding.get(&"current_ult_points") == 60,
		"The lethal basic hit grants exactly one on-hit reward and no kill bonus")
	_expect(target_hp_label != null and not target_hp_label.visible and target_hp_label.text == "",
		"Target defeat clears the target HP readout without stale HP")
	_bus.enemy_defeated.emit(scout)
	_bus.enemy_defeated.emit(scout)
	scout.emit_signal(&"died", scout)
	_expect(player.get(&"ultimate_points") == 60 and _cues.get(&"enemy_defeat", 0) == 3
		and not opponents.has_node(^"Boss"), "Duplicate defeats cannot award charge or advance the encounter")
	# Let short voices retire after the deliberately back-to-back test inputs.
	await create_timer(0.7).timeout
	player.call(&"take_damage", 1)
	_expect(_has_effect(audio, &"player_hit"), "Applied player damage plays its effect")
	_bus.spell_casted.emit(&"love")
	_expect(player.get(&"current_hp") == 5 and player.get(&"ultimate_points") == 35,
		"Love heals and uses earned charge")
	_expect(_has_effect(audio, &"heal"), "Applied Love plays its effect")
	_expect(player_visual.get_current_pose() == PlayerVisual.Pose.HEAL_JOY, "Healing plays Quinta's joy pose")

	for index: int in range(2):
		_bus.spell_casted.emit(&"vertical")
		await _frames(22)
	_expect(player.get(&"ultimate_points") == 65 and binding.get(&"current_ult_points") == 65,
		"Both on-hit rewards from the second scout reach the HUD")
	for remaining: Node in opponents.get_children():
		remaining.call(&"die")
	await _frames(3)
	for projectile: Node in stage.get_node(^"Projectiles").get_children():
		projectile.queue_free()

	await _pause_intermission(session, stage, 4, 65, 2)
	_expect("Heart from top notch" in tutorial.text and "25 POWER" in tutorial.text,
		"Optional healing guidance survives wave progression")
	await _check_and_clear_wave(session, stage, 4, 75, 95)
	await _pause_intermission(session, stage, 5, 95, 3)
	await _check_and_clear_wave(session, stage, 5, 90, 100)
	await _pause_intermission(session, stage, 6, 100, 4)
	await _check_and_clear_wave(session, stage, 6, 90, 100)
	await _pause_intermission(session, stage, 1, 100)
	var boss: Node2D = opponents.get_node_or_null(^"Boss") as Node2D
	_expect(is_instance_valid(boss), "The final normal wave spawns exactly one boss")
	if boss == null:
		session.queue_free()
		quit(1)
		return
	_expect(selector.get(&"current_target") == boss and boss.get(&"current_hp") == 450 and boss.get(&"projectile_damage") == 22
		and boss.get(&"fan_shots") == 5 and boss.get(&"radial_shots") == 10, "The boss starts targeted with its accepted stats and patterns")
	_expect(bool(boss.get(&"attack_across_arena")) and is_equal_approx(boss.get(&"projectile_speed"), 297.0)
		and is_equal_approx(boss.get(&"windup_seconds"), 0.8)
		and is_equal_approx(boss.get(&"recovery_seconds"), 0.9425),
		"Suited uses the faster interval and projectiles with its original windup and damage")
	_expect(target_hp_label != null and target_hp_label.visible and target_hp_label.text == "HP 450 / 450",
		"Boss lock-on initializes the reactive target HP readout")
	_expect(audio._music_player.has_stream_playback()
		and audio.get_current_music_id() == &"configured_gameplay_music"
		and audio._music_player.stream == audio.get_stream(&"gameplay_bgm")
		and audio.get_child_count() == music_child_count_before,
		"BATCH-BGM-01: River Dance continues across all waves into the Final Boss with zero duplicate players")
	_expect(not tutorial.visible and tutorial.text.is_empty() and not tutorial_dialogue.sequence.is_active()
		and stage_tutorial.call(&"get_active_diagram") == &"", "Earned full POWER cannot resurrect tutorial guidance at Suited")
	var encounter_notice: Label = stage.find_child("EncounterNotice", true, false) as Label
	_expect(encounter_notice.text.begins_with("Final Boss"), "The final boss is announced after the last wave")
	_expect(_cues.get(&"attack_impact", 0) > 0, "An applied vertical attack requests its impact sound")

	var boss_visual: EnemyVisual = boss.get_node(^"EnemyVisual") as EnemyVisual
	_check_enemy_art(boss, EnemyVisual.EnemyPreset.SUITED)
	_expect(boss_visual.is_targeted() and boss_visual.display_height > scout_height,
		"The lock-on reticle follows the larger Suited boss art")
	await create_timer(0.45).timeout
	_expect(player_visual.get_current_pose() == PlayerVisual.Pose.ULTIMATE_READY and mascot.is_ultimate_ready(),
		"Full gauge appears on both character visuals")
	var cues_before_lightning: Dictionary[StringName, int] = _cues.duplicate()
	_bus.spell_casted.emit(&"lightning")
	_expect(encounter_notice.visible and encounter_notice.text.begins_with("Final Boss"),
		"A successful attack updates rather than hides the boss notice")
	_expect(boss.get(&"current_hp") == 270 and player.get(&"ultimate_points") == 0,
		"Lightning spends the full gauge and deals full 180 HP budget to solo boss")
	_expect(target_hp_label != null and target_hp_label.visible and target_hp_label.text == "HP 270 / 450",
		"Boss damage updates the reactive target HP readout")
	_expect(player_visual.get_current_pose() == PlayerVisual.Pose.ATTACK_LIGHTNING
		and not mascot.is_ultimate_ready(), "Lightning plays its dedicated pose and clears readiness")
	_expect(_cues.get(&"ultimate_attack", 0) == 1
		and _cues.get(&"spell_cast", 0) == cues_before_lightning.get(&"spell_cast", 0)
		and _cues.get(&"attack_impact", 0) == cues_before_lightning.get(&"attack_impact", 0)
		and _cues.get(&"enemy_hit", 0) == cues_before_lightning.get(&"enemy_hit", 0),
		"Applied Lightning requests only its dedicated cast cue")
	_expect(_has_effect(audio, &"ultimate_attack"), "Applied Lightning has a playing voice")
	boss.call(&"take_damage", 180)
	for index: int in range(2):
		_bus.spell_casted.emit(&"vertical")
		await _frames(22)
	_key(KEY_W, false, true, true)
	_draw_stroke(PackedVector2Array([Vector2(560, 255), Vector2(560, 410)]))
	var lethal_cast_count: int = _cast_count
	_repeat_combat_stroke()
	_expect(_cast_count == lethal_cast_count, "The terminal latch immediately blocks more combat strokes")
	_expect(player.get(&"ultimate_points") == 45 and binding.get(&"current_ult_points") == 45,
		"Boss hits still earn on-hit charge while the defeat itself adds no kill bonus")
	# QA-09: Boss death presentation holds Victory for 1.00s while immediately shutting down combat & projectiles.
	_expect(_wins == 0 and _losses == 0 and _screen(session) == stage
		and stage.get_node(^"Projectiles").process_mode == Node.PROCESS_MODE_DISABLED
		and stage.get_node(^"Opponents").process_mode == Node.PROCESS_MODE_DISABLED
		and _cues.get(&"enemy_defeat", 0) == 21 and _cues.get(&"victory", 0) == 0,
		"QA-09: Boss lethal hit immediately locks combat, clears projectiles, plays defeat cue, and holds Victory during 1.00s animation")
	await _frames(30)
	_expect(_wins == 0 and _losses == 0 and _cues.get(&"victory", 0) == 0,
		"QA-09: Victory has not fired prematurely at 0.50s into boss death presentation")
	await _frames(34)
	_expect(_wins == 1 and _losses == 0 and _screen(session).scene_file_path == "res://src/ui/menus/outcome_screen.tscn",
		"QA-09: Boss defeat publishes one Victory after the 1.00s presentation and swaps to the saved outcome")
	_expect(_cues.get(&"enemy_defeat", 0) == 21 and _cues.get(&"ultimate_attack", 0) == 1,
		"Defeats and the applied ultimate request their own effects")
	_expect(_cues.get(&"ult_ready", 0) > 0, "A full gauge requests its effect")
	_expect(_cues.get(&"victory", 0) == 1 and _has_effect(audio, &"victory")
		and audio.get_current_music_id() == &"",
		"Victory plays one SFX stinger and immediately fades out battle BGM")
	var victory: Node = _screen(session)
	_expect(bool(victory.call(&"is_intro_playing")) and is_equal_approx(victory.call(&"get_victory_intro_duration"), 6.30),
		"Defeating Suited enters the animated Victory screen")
	_key(KEY_ESCAPE, true)
	_expect(bool(victory.call(&"is_intro_playing")), "An echoed Escape cannot skip Victory")
	_repeat_combat_stroke()
	_mouse(true, Vector2(560, 255), true)
	_mouse(false, Vector2(560, 255), true)
	_key(KEY_W, false, false, true)
	_expect(bool(victory.call(&"is_intro_playing")) and _cast_count == lethal_cast_count,
		"Repeated drawing, a double-click and held WASD after lethal Basic cannot skip Victory")
	_mouse(true)
	_extend()
	_key(KEY_ESCAPE)
	_expect(_screen(session) == victory and not bool(victory.call(&"is_intro_playing")) and _has_effect(audio, &"victory"),
		"Escape skips Victory without navigating or cutting the outcome cue")
	await _frames(2)
	var ending: DialogueOverlay = victory.get_node_or_null(^"EndingDialogue") as DialogueOverlay
	_expect(ending != null and ending.sequence.is_active(), "Animation skip opens the ending dialogue")
	if ending == null:
		quit(1)
		return
	_key(KEY_ESCAPE, false, false)
	_mouse(false)
	var ending_text: Label = ending.find_child("DialogueText", true, false) as Label
	_expect(ending.sequence.is_active() and ending_text.text == "WE DID IT!",
		"Inherited Escape and mouse releases do not skip or advance the ending")
	_expect(audio.get_current_music_id() == &"configured_menu_music"
		and is_equal_approx(audio.get_music_target_volume_db(), -4.0)
		and is_equal_approx(audio.get_volume(&"Music"), 0.42),
		"BATCH-BGM-01: Ending dialogue gently fades in Adventure at -4 dB without altering Music bus")
	var ending_speaker: Label = ending.find_child("Speaker", true, false) as Label
	var ending_nameplate: Control = ending.find_child("Nameplate", true, false) as Control
	var ending_skip_btn: Control = ending.find_child("SkipButton", true, false) as Control
	var ending_frame: Control = ending.find_child("DialogueFrame", true, false) as Control
	var ending_arrow: Control = ending.find_child("AdvanceIndicator", true, false) as Control
	_expect(ending_frame != null and ending_nameplate != null and ending_skip_btn != null
		and ending_skip_btn.is_visible_in_tree() and ending_arrow != null and ending_arrow.is_visible_in_tree()
		and ending.get_node_or_null(^"PortraitLayer") == null and ending.get_node_or_null(^"PaintedWorld") == null,
		"BATCH-DIALOGUE-03: Ending reuses Opening artist UI components without duplicating portraits or backdrop")
	var kuroneko_plate_x: float = ending_nameplate.get_global_rect().position.x if ending_nameplate != null else 0.0
	_mouse(true)
	_mouse(false)
	_expect(ending_speaker != null and ending_speaker.text == "Felice" and ending_text.text == "YEAH WE DID IT!",
		"A fresh click advances Ending dialogue to Felice")
	var felice_plate_x: float = ending_nameplate.get_global_rect().position.x if ending_nameplate != null else 0.0
	_expect(felice_plate_x > kuroneko_plate_x + 400.0,
		"BATCH-DIALOGUE-03: Felice nameplate sits on the right side matching Closing - 3")
	var restart: Button = victory.find_child("RestartButton", true, false) as Button
	var hero_actor: TextureRect = victory.find_child("OutcomeHeroActor", true, false) as TextureRect
	var mascot_actor: TextureRect = victory.find_child("OutcomeMascotActor", true, false) as TextureRect
	var highlight_rect: Control = victory.find_child("OutcomeButtonHighlight", true, false) as Control
	_expect(hero_actor != null and hero_actor.is_visible_in_tree()
		and mascot_actor != null and mascot_actor.is_visible_in_tree(),
		"MOTION-FIX-01 MT-03: Felice and Kuroneko remain visible during Ending dialogue")
	_expect(hero_actor != null and hero_actor.texture == OutcomeScreen.DEFAULT_VICTORY_PLAYER_TEXTURE
		and mascot_actor != null and mascot_actor.texture == OutcomeScreen.DEFAULT_VICTORY_MASCOT_TEXTURE,
		"BATCH-DIALOGUE-03: Joyful Victory expressions persist through celebration Lines 0-1")
	_mouse(true)
	_mouse(false)
	await _frames(2)
	_expect(ending_speaker != null and ending_speaker.text == "Kuroneko" and "Felice" in ending_text.text
		and hero_actor != null and hero_actor.texture == OutcomeScreen.DEFAULT_CLOSING_PLAYER_TEXTURE
		and mascot_actor != null and mascot_actor.texture == OutcomeScreen.DEFAULT_CLOSING_MASCOT_TEXTURE,
		"BATCH-DIALOGUE-03: Line 2 switches cleanly to artist Closing warm expressions and names Felice")
	_expect(restart != null and not restart.is_visible_in_tree()
		and highlight_rect != null and not highlight_rect.visible,
		"MOTION-FIX-01 MT-01/MT-05: Easel and highlight remain hidden during ending dialogue")
	if restart != null:
		restart.pressed.emit()
	if ending_skip_btn != null:
		var skip_center: Vector2 = ending_skip_btn.get_global_rect().get_center()
		_easel_mouse(true, skip_center)
		_easel_mouse(false, Vector2(640.0, 360.0))
		_expect(ending.sequence.is_active(), "Dragging off Ending SkipButton cancels skip cleanly")
		_easel_mouse(true, skip_center)
		_easel_mouse(false, skip_center)
	else:
		_skip_dialogue()
	await _frames(2)
	_expect(_screen(session) == victory and victory.get_node_or_null(^"EndingDialogue") == null
		and bool(victory.call(&"is_post_ending_playing")) and restart != null and not restart.is_visible_in_tree()
		and highlight_rect != null and not highlight_rect.visible,
		"MOTION-FIX-01 Option B: Ending skip starts post-ending character exit before revealing the easel")
	if restart != null:
		restart.pressed.emit()
	_repeat_combat_stroke()
	_key(KEY_ESCAPE, true)
	_expect(_screen(session) == victory and bool(victory.call(&"is_post_ending_playing")),
		"MOTION-FIX-01: Strokes, button emits, and echoed Escape cannot skip or navigate during post-ending")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE, false, false)
	await _frames(2)
	_expect(_screen(session) == victory and not bool(victory.call(&"is_post_ending_playing"))
		and bool(victory.call(&"is_navigation_ready")) and restart != null and restart.is_visible_in_tree()
		and highlight_rect != null and highlight_rect.visible,
		"Fresh Escape skips post-ending cleanly to enable the easel and highlight without navigating")
	_repeat_outcome_navigation(victory, true)
	await _frames(4)
	var fresh: Node = _screen(session)
	var fresh_player: Node = fresh.get_node(^"Player")
	_expect(not is_instance_valid(player) and fresh_player.get(&"current_hp") == 5
		and fresh_player.get(&"ultimate_points") == 0 and not paused
		and fresh.get_node(^"Opponents").get_child_count() == 3, "Restart disposes old actors and starts Wave 1 at full HP and zero charge")
	_expect(not _has_effect(audio, &"victory")
		and audio.get_current_music_id() == &"configured_gameplay_music",
		"BATCH-BGM-01: Direct-combat Restart cuts the outcome stinger and transitions cleanly into River Dance")
	_expect(not _has_effect(audio, &"ultimate_attack"), "Restart clears the previous Lightning voice")
	_expect(fresh.find_child("TutorialHint", true, false) == null and fresh.has_node(^"ControlsGuide"),
		"Restart keeps the controls guide available and bypasses the one-time lesson")
	var fresh_scout: Node = fresh.get_node(^"Opponents").get_child(0)
	_expect(fresh_scout.is_physics_processing() and bool(fresh_scout.get(&"attacks_enabled")),
		"Restart enables pursuit and attacks from the start")
	for child: Node in fresh.get_node(^"Opponents").get_children():
		child.call(&"die")
	_mouse(true)
	_extend()
	var drawer: Node = fresh_player.get_node(^"SpellDrawer")
	fresh_player.call(&"take_damage", 1000)
	_expect(not bool(drawer.get(&"_drawing")) and not bool(drawer.get(&"input_enabled")),
		"Accepting Defeat cancels the active stroke synchronously")
	_key(KEY_ESCAPE, false, true, true)
	await _frames(4)
	_expect(_losses == 1 and _wins == 1 and not is_instance_valid(fresh), "Defeat during intermission publishes one Game Over")
	_expect(_cues.get(&"game_over", 0) == 1 and _has_effect(audio, &"game_over")
		and audio.get_current_music_id() == &"",
		"Game Over plays one SFX stinger and fades out battle BGM")
	var defeat: Node = _screen(session)
	_expect(defeat.scene_file_path.ends_with("/outcome_screen.tscn") and bool(defeat.call(&"is_intro_playing"))
		and is_equal_approx(defeat.call(&"get_defeat_intro_duration"), 3.20),
		"Lethal player damage enters the animated Defeat screen")
	_mouse(false)
	_expect(bool(defeat.call(&"is_intro_playing")), "Releasing a held combat drag does not skip Defeat")
	_mouse(true)
	_mouse(false)
	_key(KEY_ESCAPE, false, true, true)
	_expect(bool(defeat.call(&"is_intro_playing")), "Inherited Escape press and mouse input cannot skip Defeat")
	_key(KEY_ESCAPE, false, false, true)
	_key(KEY_ESCAPE, false, true, true)
	_key(KEY_ESCAPE, false, false, true)
	await _frames(2)
	_expect(_screen(session) == defeat and not bool(defeat.call(&"is_intro_playing")) and _has_effect(audio, &"game_over"),
		"The Defeat skip press and release do not navigate or interrupt the cue")
	_expect(defeat.get_node_or_null(^"EndingDialogue") == null, "Defeat has no ending dialogue")
	_repeat_outcome_navigation(defeat, false)
	await _frames(4)
	_expect(not paused and session.get_child_count() == 2 and _screen(session).scene_file_path == "res://src/ui/menus/main_menu.tscn",
		"Game Over returns to the real Main Menu")
	_expect(not _has_effect(audio, &"game_over")
		and audio.get_current_music_id() == &"configured_menu_music"
		and is_equal_approx(audio.get_music_target_volume_db(), 0.0),
		"BATCH-BGM-01: Returning to Main Menu cuts the outcome stinger and plays Adventure at full mix")
	session.queue_free()
	await _frames(3)
	await _test_on_hit_power_rules()
	await _test_training_clear_starts_combat()
	await _test_two_wave_configuration()
	await _test_enemy_contact_and_spacing()
	await _test_projectile_lifecycle()
	await _test_distributed_lightning()
	await _test_basic_attack_cooldown(source)
	await _test_boss_death_presentation(source)
	await _test_wave_four_pressure()
	await _test_contact_damage(source)
	await _test_tutorial_skip()
	await _test_optional_advanced()
	await _test_contextual_healing_tutorial(source)
	await _test_late_tutorial_cutoff()
	await _test_natural_outcome_playback(source, audio)
	await _test_configured_music(source, audio)
	# Let the headless audio driver retire canceled playbacks before its shutdown.
	await create_timer(0.25).timeout
	if _failures == 0:
		print("DAY2 PRODUCTION SESSION PASS")
	quit(1 if _failures else 0)


func _repeat_outcome_navigation(outcome: Node, restart: bool) -> void:
	var restart_button: Button = outcome.find_child("RestartButton", true, false) as Button
	var menu_button: Button = outcome.find_child("MainMenuButton", true, false) as Button
	_expect(restart_button != null and menu_button != null, "Transition uses both saved outcome actions")
	if restart_button == null or menu_button == null:
		return
	var navigation: Array[StringName] = []
	outcome.connect(&"restart_requested", func() -> void: navigation.append(&"restart"))
	outcome.connect(&"main_menu_requested", func() -> void: navigation.append(&"menu"))
	var first_button: Button = restart_button if restart else menu_button
	var other_button: Button = menu_button if restart else restart_button
	first_button.pressed.emit()
	first_button.pressed.emit()
	other_button.pressed.emit()
	var expected: StringName = &"restart" if restart else &"menu"
	_expect(navigation == [expected], "Repeated outcome actions emit exactly one navigation request")


func _test_natural_outcome_playback(source: PackedScene, audio: AUDIO_SCRIPT) -> void:
	var session: Node = source.instantiate()
	root.add_child(session)
	await _frames(3)
	for is_victory: bool in [true, false]:
		_screen(session).emit_signal(&"play_requested")
		await _finish_opening(session, true)
		await _frames(4)
		if is_victory:
			_key(KEY_T)
			await _frames(44)
		var cue: StringName = &"victory" if is_victory else &"game_over"
		var emitted_before: int = _cues.get(cue, 0)
		if is_victory:
			var stage: Node = _screen(session)
			var opponents: Node = stage.get_node(^"Opponents")
			for wave: int in range(4):
				for scout: Node in opponents.get_children():
					scout.call(&"die")
				await _frames(44)
			var boss: Node = opponents.get_node_or_null(^"Boss")
			if boss == null:
				_expect(false, "Natural Victory fixture reaches Suited")
				session.queue_free()
				await _frames(3)
				return
			boss.call(&"take_damage", 360)
			stage.get_node(^"Player").call(&"add_ultimate", 100)
			var casts_before: int = _cast_count
			_draw_stroke(PackedVector2Array([
				Vector2(550, 430), Vector2(605, 330), Vector2(545, 330), Vector2(600, 230),
			]))
			_expect(_cast_count == casts_before + 1 and boss.get(&"current_hp") == 0,
				"A native Lightning stroke defeats Suited")
			_repeat_combat_stroke()
			_expect(_cast_count == casts_before + 1, "A second drag after lethal Lightning cannot cast")
			await _frames(64)
		else:
			_bus.game_over.emit()
			await _frames(3)
		var outcome: Node = _screen(session)
		var voice: AudioStreamPlayer = _playing_effect(audio, cue)
		_expect(outcome.scene_file_path.ends_with("/outcome_screen.tscn") and bool(outcome.call(&"is_intro_playing"))
			and voice != null and _cues.get(cue, 0) == emitted_before + 1,
			"The production session begins the %s animation and its approved cue once" % cue)
		if voice == null or not outcome.has_method(&"is_intro_playing"):
			session.queue_free()
			await _frames(3)
			return
		var finished: Array[bool] = []
		voice.finished.connect(func() -> void: finished.append(true), CONNECT_ONE_SHOT)
		var intro_duration: float = outcome.call(&"get_victory_celebration_duration") if is_victory \
			else outcome.call(&"get_defeat_intro_duration")
		var clip_duration: float = voice.stream.get_length()
		var observed_start_ms: int = Time.get_ticks_msec()
		var highlight_during_anim: Control = outcome.find_child("OutcomeButtonHighlight", true, false) as Control
		# The audio driver and SceneTree timer can advance at different rates under load.
		var deadline_ms: int = observed_start_ms + ceili((maxf(intro_duration, clip_duration) + 2.0) * 1000.0)
		var next_spam_ms: int = observed_start_ms
		var checked_midpoint: bool = false
		while (is_instance_valid(outcome) and Time.get_ticks_msec() < deadline_ms
			and (finished.is_empty() or bool(outcome.call(&"is_intro_playing")))):
			var now_ms: int = Time.get_ticks_msec()
			if bool(outcome.call(&"is_intro_playing")) and now_ms >= next_spam_ms and (is_victory or not checked_midpoint):
				_repeat_combat_stroke()
				next_spam_ms = now_ms + 100
				if not checked_midpoint and now_ms - observed_start_ms >= 2500:
					checked_midpoint = true
					_key(KEY_TAB)
					_key(KEY_RIGHT)
					_expect(bool(outcome.call(&"is_intro_playing")), "Drawing and focus navigation cannot skip the storyboard")
					_expect(highlight_during_anim == null or not highlight_during_anim.visible,
						"MOTION-FIX-01 MT-05: Easel highlight remains hidden while %s animates" % cue)
					if not is_victory:
						_mouse(true)
			await process_frame
		_expect(checked_midpoint, "Repeated mouse strokes cannot end the storyboard before its midpoint")
		_expect(is_instance_valid(outcome), "The outcome stays active until its animation and cue finish")
		if not is_instance_valid(outcome):
			session.queue_free()
			await _frames(3)
			return
		var celebration_elapsed_ms: int = Time.get_ticks_msec() - observed_start_ms
		if is_victory:
			_expect(celebration_elapsed_ms >= 3850,
				"MOTION-FIX-01 Option B: Victory Beats 1-2 play for the approved 4.00s celebration before Ending")
			var hero_nat: Control = outcome.find_child("OutcomeHeroActor", true, false) as Control
			var mascot_nat: Control = outcome.find_child("OutcomeMascotActor", true, false) as Control
			var panel_nat: Control = outcome.find_child("PanelStage", true, false) as Control
			var ending: DialogueOverlay = outcome.get_node_or_null(^"EndingDialogue") as DialogueOverlay
			_expect(ending != null and ending.sequence.is_active(),
				"Natural Victory opens the ending dialogue after the 4.00s celebration")
			_expect(hero_nat != null and hero_nat.is_visible_in_tree()
				and mascot_nat != null and mascot_nat.is_visible_in_tree()
				and panel_nat != null and not panel_nat.visible,
				"MOTION-FIX-01 MT-01/MT-03: Characters stay visible and easel stays hidden during natural Ending")
			if ending != null:
				var line_label: Label = ending.find_child("DialogueText", true, false) as Label
				_expect(line_label != null and line_label.text == "WE DID IT!",
					"Ending begins with the finalized celebration line")
				for index: int in range(8):
					_key(KEY_SPACE)
					_key(KEY_SPACE, false, false)
				await _frames(2)
				_expect(_screen(session) == outcome and outcome.get_node_or_null(^"EndingDialogue") == null
					and bool(outcome.call(&"is_post_ending_playing")),
					"MOTION-FIX-01 Option B: Ending completion triggers post-ending Beat 3 exit + Beat 4 easel rise")
				var post_start_ms: int = Time.get_ticks_msec()
				var post_duration: float = outcome.call(&"get_victory_post_ending_duration")
				var post_deadline_ms: int = post_start_ms + ceili((post_duration + 2.0) * 1000.0)
				var checked_post_input: bool = false
				var captured_exit_x: float = 0.0
				while (is_instance_valid(outcome) and Time.get_ticks_msec() < post_deadline_ms
					and bool(outcome.call(&"is_post_ending_playing"))):
					var elapsed_post: int = Time.get_ticks_msec() - post_start_ms
					if mascot_nat != null and mascot_nat.is_visible_in_tree():
						captured_exit_x = maxf(captured_exit_x, mascot_nat.position.x)
					if not checked_post_input and elapsed_post >= 500:
						checked_post_input = true
						_repeat_combat_stroke()
						_key(KEY_TAB)
						# Repeated unblock call must remain idempotent and never restart post-ending.
						outcome.call(&"set_navigation_blocked", false)
						_expect(bool(outcome.call(&"is_post_ending_playing"))
							and not bool(outcome.call(&"is_navigation_ready"))
							and (highlight_during_anim == null or not highlight_during_anim.visible),
							"MOTION-FIX-01: Post-ending blocks premature navigation and keeps highlight hidden")
					await process_frame
				var post_elapsed_ms: int = Time.get_ticks_msec() - post_start_ms
				_expect(checked_post_input and post_elapsed_ms >= 2150
					and not bool(outcome.call(&"is_post_ending_playing"))
					and bool(outcome.call(&"is_navigation_ready")),
					"MOTION-FIX-01 Option B: Post-ending Beat 3 exit + Beat 4 easel rise complete naturally (2.30s)")
				_expect(mascot_nat != null and not mascot_nat.is_visible_in_tree()
					and (captured_exit_x >= root.get_visible_rect().size.x - 120.0 or mascot_nat.position.x >= root.get_visible_rect().size.x),
					"MOTION-FIX-01 MT-02: Kuroneko clears the viewport cleanly on Beat 3 exit")
		var menu_button: Button = outcome.find_child("MainMenuButton", true, false) as Button
		_expect(_screen(session) == outcome and not bool(outcome.call(&"is_intro_playing"))
			and bool(outcome.call(&"is_navigation_ready"))
			and menu_button != null and not menu_button.disabled and menu_button.is_visible_in_tree()
			and (highlight_during_anim == null or highlight_during_anim.visible),
			"The %s choreography finishes naturally with navigation and highlight enabled" % cue)
		_expect(finished == [true] and not _has_effect(audio, cue) and _cues.get(cue, 0) == emitted_before + 1,
			"The complete %s cue finishes naturally without replaying" % cue)
		print("OUTCOME PLAYBACK: %s celebration/intro %.2fs, cue %.2fs" % [cue, intro_duration, clip_duration])
		if menu_button == null:
			session.queue_free()
			await _frames(3)
			return
		var menu_position: Vector2 = menu_button.get_global_transform_with_canvas() * (menu_button.size * 0.5)
		if not is_victory:
			_easel_mouse(false, menu_position)
			await _frames(2)
			_expect(_screen(session) == outcome, "A held intro click cannot activate the Defeat easel")
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = menu_position
		root.push_input(motion, true)
		_easel_mouse(true, menu_position)
		_easel_mouse(false, menu_position)
		await _frames(4)
		_expect(_screen(session).scene_file_path.ends_with("/main_menu.tscn"),
			"A fresh easel click navigates to the saved Main Menu")
	session.queue_free()
	await _frames(3)


func _pause_intermission(session: Node, stage: Node, next_count: int, expected_charge: int, wave_number: int = 0) -> void:
	var opponents: Node = stage.get_node(^"Opponents")
	var timer: Timer = stage.get_node(^"WaveIntermission") as Timer
	var player: Node = stage.get_node(^"Player")
	var starting_hp: int = player.get(&"current_hp")
	var notice: Label = stage.find_child("EncounterNotice", true, false) as Label
	var incoming: String = "Final Boss incoming" if wave_number == 0 else "Wave %d incoming" % wave_number
	_expect(incoming in notice.text, "Intermission identifies the incoming encounter")
	if next_count == 3:
		_key(KEY_H)
		var guide_time: float = timer.time_left
		await _frames(44)
		_expect(paused and guide_time > 0.0 and is_equal_approx(timer.time_left, guide_time)
			and opponents.get_child_count() == 0, "Guide pause freezes the entire wave intermission")
		_key(KEY_H)
	_key(KEY_ESCAPE)
	await _frames(4)
	var time_left: float = timer.time_left
	_expect(paused and session.get_child_count() == 3 and time_left > 0.0
		and opponents.get_child_count() == 0, "Pause opens while the next spawn is pending")
	await _frames(44)
	_expect(is_equal_approx(timer.time_left, time_left) and opponents.get_child_count() == 0,
		"The next spawn remains frozen for the whole pause")
	_key(KEY_ESCAPE)
	await _frames(44)
	_expect(not paused and opponents.get_child_count() == next_count and timer.is_stopped(),
		"Resuming advances the encounter exactly once")
	_expect(player.get(&"current_hp") == starting_hp and player.get(&"ultimate_points") == expected_charge,
		"Intermission and next-wave entry preserve the player's HP and charge")


func _check_and_clear_wave(session: Node, stage: Node, count: int, hp: int, expected_charge: int) -> void:
	var opponents: Node = stage.get_node(^"Opponents")
	var player: Node2D = stage.get_node(^"Player") as Node2D
	var selector: Node = player.get_node(^"TargetSelector")
	var spawned: Array[Node] = opponents.get_children()
	var candidates: Array[Node2D] = selector.call(&"get_candidates")
	_expect(spawned.size() == count and not opponents.has_node(^"Boss")
		and candidates.size() == count, "All Wave %d enemies are targetable at spawn" % (count - 2))
	if spawned.size() != count or opponents.has_node(^"Boss"):
		return
	var start_lock: Node2D = selector.get(&"current_target") as Node2D
	var visited: Array[Node2D] = []
	var allowed: int = 0
	for scout: Node in spawned:
		_expect(scout.get(&"current_hp") == hp and scout.get(&"max_hp") == hp, "Later-wave scout uses its configured HP")
		allowed += int(scout.get(&"attacks_enabled"))
		visited.append(selector.get(&"current_target") as Node2D)
		selector.call(&"cycle_target")
	_expect(allowed == 3 and not bool(spawned[3].get(&"attacks_enabled")),
		"Only three normals can attack while the other scouts remain targetable")
	_expect(start_lock != null and selector.get(&"current_target") == start_lock
		and visited.all(func(enemy: Node2D) -> bool: return enemy != null and visited.count(enemy) == 1),
		"Manual target cycling visits every live enemy once and wraps")

	var shooter: Node2D = spawned[0] as Node2D
	_expect(shooter.position.distance_to(player.position) > float(shooter.get(&"attack_range")),
		"The scheduled shooter starts outside the old attack range")
	await _frames(42)
	var shot: Node2D = stage.get_node(^"Projectiles").get_child(-1) as Node2D
	_expect(is_instance_valid(shot) and is_equal_approx((shot as CharacterBody2D).velocity.length(), 264.0)
		and is_equal_approx(shooter.get(&"windup_seconds"), 0.58)
		and is_equal_approx(shooter.get(&"recovery_seconds"), 0.848),
		"A distant scout fires after the original windup with the adjusted speed and interval")
	if count == 4 and is_instance_valid(shot):
		_key(KEY_H)
		var guide_position: Vector2 = shot.global_position
		var waiting_position: Vector2 = (spawned[3] as Node2D).global_position
		await _frames(8)
		_expect(paused and shot.global_position == guide_position
			and (spawned[3] as Node2D).global_position == waiting_position,
			"Guide pause freezes active projectiles and enemy movement")
		_key(KEY_H)
	_key(KEY_ESCAPE)
	await _frames(4)
	var frozen_position: Vector2 = shot.global_position if is_instance_valid(shot) else Vector2.ZERO
	await _frames(8)
	_expect(paused and session.get_child_count() == 3 and is_instance_valid(shot)
		and shot.global_position == frozen_position, "Pause freezes an active projectile in the later wave")
	_key(KEY_ESCAPE)
	await _frames(3)

	# COMBAT-POWER-01: earn POWER from real hits; defeats themselves award nothing.
	for index: int in range(2):
		_bus.spell_casted.emit(&"vertical")
		await _frames(22)
	shooter.call(&"die")
	_expect(bool(spawned[3].get(&"attacks_enabled")), "A waiting scout takes the open attack slot")
	for index: int in range(1, spawned.size()):
		spawned[index].call(&"die")
	await _frames(3)
	_expect(is_instance_valid(shot) and player.get(&"ultimate_points") == expected_charge
		and opponents.get_child_count() == 0 and selector.get(&"current_target") == null,
		"Clearing a wave leaves projectiles active, clears the lock and preserves accumulated charge")
	# The intermission fixture measures HP carryover with no incoming damage.
	for projectile: Node in stage.get_node(^"Projectiles").get_children():
		projectile.queue_free()


func _check_enemy_art(enemy: Node2D, preset: EnemyVisual.EnemyPreset) -> void:
	var visual: EnemyVisual = enemy.get_node(^"EnemyVisual") as EnemyVisual
	var collider: CollisionShape2D = enemy.get_node(^"CollisionShape2D") as CollisionShape2D
	var sprite: Sprite2D = visual.get_sprite()
	var boss: bool = preset == EnemyVisual.EnemyPreset.SUITED
	var expected_height: float = 160.0 if boss else 116.0
	var expected_radius: float = 40.0 if boss else 23.0
	var ring: Node2D = visual.get_node(^"TargetReticle") as Node2D
	_expect(enemy.scale == Vector2.ONE and is_equal_approx(visual.display_height, expected_height)
		and is_equal_approx((collider.shape as CircleShape2D).radius, expected_radius)
		and is_equal_approx(float(ring.get(&"radius")), expected_height * (0.52 if boss else 0.54))
		and ring.global_position == collider.global_position, "Scaled art, collider, and reticle use the expected stage bounds")
	_expect(enemy.get(&"projectile_muzzle_distance") == expected_radius + 9.0
		and enemy.get(&"telegraph_radius") == expected_radius + 8.0
		and enemy.get(&"stop_distance") == (100.0 if boss else 70.0), "Attack origin and pursuit clear the scaled body")
	_expect(Rect2(34, 130, 1212, 488).grow(-expected_height * 0.54).has_point(enemy.position),
		"The full reticle and body have room at spawn")
	_expect(visual.get_enemy_preset() == preset and visual.uses_artist_textures()
		and sprite != null and sprite.texture != null and not visual.is_silhouette_enabled(),
		"Enemy uses its assigned normal artist preset")
	if sprite == null or sprite.texture == null:
		return
	var art_bounds: Rect2i = sprite.texture.get_image().get_used_rect()
	var sprite_bounds: Rect2 = Rect2(sprite.get_rect().position + Vector2(art_bounds.position), Vector2(art_bounds.size))
	_expect(sprite_bounds.has_point(sprite.to_local(collider.global_position)),
		"Enemy art bounds include the collision origin")


func _test_on_hit_power_rules() -> void:
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var tuned: Node = scene.instantiate()
	tuned.set(&"basic_hit_charge", 20)
	tuned.call(&"set_intro_tutorial_enabled", false)
	root.add_child(tuned)
	_bus.spell_casted.emit(&"vertical")
	_expect(tuned.get_node(^"Player").get(&"ultimate_points") == 20,
		"The Inspector knob configures the on-hit POWER reward")
	tuned.queue_free()
	await _frames(3)

	var stage: Node = scene.instantiate()
	var waves: Array[DaytimeWave] = [DaytimeWave.new(1, 300)]
	stage.set(&"waves", waves)
	stage.call(&"set_intro_tutorial_enabled", false)
	root.add_child(stage)
	var player: Node = stage.get_node(^"Player")
	var opponents: Node = stage.get_node(^"Opponents")
	var scout: Node = opponents.get_child(0)
	scout.set(&"attacks_enabled", false)
	_expect(opponents.get_child_count() == 1 and scout.get(&"current_hp") == 300,
		"The isolated POWER fixture spawns one durable scout")
	for index: int in range(7):
		_bus.spell_casted.emit(&"vertical")
		await _frames(22)
	_expect(player.get(&"ultimate_points") == 100 and scout.get(&"current_hp") == 90,
		"Seven on-hit rewards from zero fill the meter and clamp it at 100")
	var ready_cues: int = _cues.get(&"ult_ready", 0)
	_bus.spell_casted.emit(&"vertical")
	_expect(player.get(&"ultimate_points") == 100 and scout.get(&"current_hp") == 60,
		"A further hit cannot exceed the 100 cap")
	_expect(_cues.get(&"ult_ready", 0) == ready_cues,
		"A hit while the meter stays full does not replay the ultimate-ready cue")
	_bus.spell_casted.emit(&"lightning")
	_expect(player.get(&"ultimate_points") == 0 and scout.get(&"current_hp") == 0,
		"Lethal Lightning spends the gauge and awards no on-hit or kill POWER")
	await _frames(22)
	_bus.spell_casted.emit(&"horizontal")
	_expect(player.get(&"ultimate_points") == 0,
		"An attack without a living target grants no POWER")
	await _frames(44)
	var boss: Node = opponents.get_node_or_null(^"Boss")
	_expect(is_instance_valid(boss), "The POWER fixture advances to the boss")
	if not is_instance_valid(boss):
		stage.queue_free()
		await _frames(3)
		return
	player.call(&"add_ultimate", 30)
	player.call(&"take_damage", 2)
	_bus.spell_casted.emit(&"love")
	_expect(player.get(&"current_hp") == 4 and player.get(&"ultimate_points") == 5,
		"Love restores exactly one of two missing hearts, spends its cost, and grants no POWER")
	_bus.enemy_defeated.emit(boss)
	_bus.enemy_defeated.emit(boss)
	_expect(player.get(&"ultimate_points") == 5,
		"Duplicate defeat notifications cannot grant POWER")
	stage.queue_free()
	await _frames(3)


func _test_training_clear_starts_combat() -> void:
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var stage: Node = scene.instantiate()
	root.add_child(stage)
	_finish_tutorial_intro()
	var tutorial: Node = stage.get_node(^"Tutorial")
	var player: Node = stage.get_node(^"Player")
	var opponents: Node = stage.get_node(^"Opponents")
	var notice: Label = stage.find_child("EncounterNotice", true, false) as Label
	_expect(notice.text == "Training   •   2 left" and stage.get(&"_wave_index") == -1,
		"Training is a distinct encounter before Combat Wave 1")
	var vertical_stroke: PackedVector2Array = PackedVector2Array([Vector2(560, 255), Vector2(560, 410)])
	for hit: int in range(4):
		_expect(bool(tutorial.call(&"blocks_aggression")), "Training remains safe through early practice hits")
		_draw_stroke(vertical_stroke)
		await _frames(22)
	_expect(opponents.get_child_count() == 0 and player.get(&"ultimate_points") == 60,
		"Four vertical Basic Attacks clear Training and earn exactly 60 POWER")
	_expect(not bool(tutorial.call(&"blocks_aggression")),
		"Clearing the practice roster exits safety without WASD, E, horizontal or T")
	_expect(notice.text.begins_with("Tutorial Complete") and stage.get(&"_wave_index") == -1,
		"Training displays a completion notice before the first combat spawn")
	await _frames(44)
	_expect(opponents.get_child_count() == 3 and notice.text.begins_with("Wave 1 / 4"),
		"The first of four combat waves spawns after training")
	for index: int in range(opponents.get_child_count()):
		var scout: Node = opponents.get_child(index)
		_expect(scout.is_physics_processing() and bool(scout.get(&"attacks_enabled")) == (index < 3),
			"Wave 1 pursues and uses the normal attack slots after early practice completion")
	stage.queue_free()
	await _frames(3)


func _test_two_wave_configuration() -> void:
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var stage: Node = scene.instantiate()
	var waves: Array[DaytimeWave] = [DaytimeWave.new(2, 60), DaytimeWave.new(3, 75)]
	stage.set(&"waves", waves)
	stage.call(&"set_intro_tutorial_enabled", false)
	root.add_child(stage)
	var player: Node = stage.get_node(^"Player")
	var opponents: Node = stage.get_node(^"Opponents")
	opponents.get_child(0).queue_free()
	await _frames(3)
	_expect(opponents.get_child_count() == 1 and player.get(&"ultimate_points") == 0,
		"An unexpectedly removed scout leaves the roster without awarding charge")
	opponents.get_child(0).call(&"die")
	await _frames(44)
	_expect(opponents.get_child_count() == 3 and not opponents.has_node(^"Boss")
		and player.get(&"ultimate_points") == 0, "The two-wave fallback advances after the remaining scout dies without awarding POWER")
	for index: int in range(opponents.get_child_count()):
		var scout: Node = opponents.get_child(index)
		_expect(scout.is_physics_processing() and bool(scout.get(&"attacks_enabled")) == (index < 3),
			"The fallback wave restores movement and the normal attack slots")
	for child: Node in opponents.get_children():
		child.call(&"die")
	await _frames(44)
	_expect(opponents.get_child_count() == 1 and opponents.has_node(^"Boss")
		and player.get(&"ultimate_points") == 0, "The fallback spawns the boss once without a third normal wave or kill reward")
	var boss: Node = opponents.get_node_or_null(^"Boss")
	_expect(boss != null and boss.is_physics_processing() and bool(boss.get(&"attacks_enabled")),
		"The fallback boss moves and attacks after safe practice ends")
	_key(KEY_T)
	_expect(boss != null and bool(boss.get(&"attacks_enabled")) and player.get(&"ultimate_points") == 0,
		"Dismissing optional guidance leaves boss attacks active without granting POWER")
	stage.queue_free()
	await _frames(3)


func _test_enemy_contact_and_spacing() -> void:
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var stage: Node = scene.instantiate()
	stage.call(&"set_intro_tutorial_enabled", false)
	root.add_child(stage)
	var player: Node2D = stage.get_node(^"Player") as Node2D
	var opponents: Node = stage.get_node(^"Opponents")
	var scout: Node2D = opponents.get_child(0) as Node2D
	player.position = scout.position - Vector2(130, 0)
	var platform: Sprite2D = (player.get_node(^"PlayerVisual") as PlayerVisual).get_platform_sprite()
	var collider: CollisionShape2D = player.get_node(^"CollisionShape2D") as CollisionShape2D
	var platform_offset: Vector2 = platform.global_position - player.global_position if platform != null else Vector2.ZERO
	_key(KEY_D, false, true, true)
	await _frames(57)
	_key(KEY_D, false, false, true)
	await _frames(23)
	print("CONTACT PASS-THROUGH: player %s scout %s gap %.2f" % [player.position, scout.position,
		player.position.distance_to(scout.position)])
	_expect(player.position.x > scout.position.x + 50.0,
		"Running through a telegraphing scout does not carry it along with the player")
	_expect(platform != null and platform.visible and (collider.shape as CircleShape2D).radius == 16.0
		and platform.global_position.is_equal_approx(player.global_position + platform_offset),
		"The visible platform follows Felice through live enemy contact with the original collider radius")

	# Fixtures isolate movement from projectile damage and enter the real four-scout wave.
	player.position = Vector2(305, 370)
	for wave: int in range(2):
		for enemy: Node in opponents.get_children():
			enemy.call(&"die")
		await _frames(44)
	for enemy: Node in opponents.get_children():
		enemy.set(&"attacks_enabled", false)
	var waiting_a: Node2D = opponents.get_child(2) as Node2D
	var waiting_b: Node2D = opponents.get_child(3) as Node2D
	await _frames(580)
	var idle_gap: float = waiting_a.position.distance_to(waiting_b.position)
	_expect(idle_gap >= 45.5, "Converging Wave 3 scouts respect their combined 46 px body diameter")
	_key(KEY_A, false, true, true)
	_key(KEY_W, false, true, true)
	await _frames(80)
	_key(KEY_A, false, false, true)
	_key(KEY_W, false, false, true)
	await _frames(75)
	var corner_scout: Vector2 = waiting_a.position
	var corner_player: Vector2 = player.position
	_key(KEY_D, false, true, true)
	await _frames(100)
	_key(KEY_D, false, false, true)
	var exit_gap: float = waiting_a.position.distance_to(waiting_b.position)
	print("WAVE 3 SPACING: idle %.2f, exit %.2f, scout moved %.2f" % [idle_gap, exit_gap,
		waiting_a.position.distance_to(corner_scout)])
	_expect(player.position.x > corner_player.x + 250.0 and waiting_a.position.distance_to(corner_scout) > 30.0,
		"Player escapes the corner and pursuing scouts follow")
	_expect(exit_gap >= 45.5, "Wave 3 scouts remain separated when the player leaves the corner")

	for enemy: Node in opponents.get_children():
		if enemy != waiting_a:
			enemy.queue_free()
	waiting_a.position = Vector2(57.1, 153.1)
	player.position = Vector2(72.1, 153.1)
	await _frames(60)
	var corner_gap: float = waiting_a.position.distance_to(player.position)
	print("CORNER CONTACT: gap %.2f at %s" % [corner_gap, waiting_a.position])
	_expect(corner_gap >= 53.0 and waiting_a.position.y > 153.1,
		"A compressed scout can recover down the wall when directly backing away is blocked")
	stage.queue_free()
	await _frames(3)


func _test_projectile_lifecycle() -> void:
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var stage: Node = scene.instantiate()
	stage.call(&"set_intro_tutorial_enabled", false)
	root.add_child(stage)
	var opponents: Node = stage.get_node(^"Opponents")
	var projectiles: Node = stage.get_node(^"Projectiles")
	var player: Node = stage.get_node(^"Player")
	await _frames(42)
	_expect(projectiles.get_child_count() > 0, "Wave 1 fires before the projectile lifecycle check")
	if projectiles.get_child_count() > 0:
		var shot: Node2D = projectiles.get_child(0) as Node2D
		var fired_position: Vector2 = shot.global_position
		for enemy: Node in opponents.get_children():
			enemy.call(&"die")
		await _frames(44)
		_expect(opponents.get_child_count() == 4 and is_instance_valid(shot)
			and shot.global_position.distance_to(fired_position) > 100.0,
			"The same fired projectile travels after all its source wave enemies die and Wave 2 spawns")
		var boundary_shot: Node2D = (load("res://src/components/enemy_shot.gd") as GDScript).new() as Node2D
		boundary_shot.set(&"arena_bounds", Rect2(34, 130, 1212, 488))
		boundary_shot.position = Vector2(1247, 400)
		projectiles.add_child(boundary_shot)
		await _frames(2)
		_expect(not is_instance_valid(boundary_shot), "A shot outside arena bounds expires immediately")
		player.call(&"take_damage", 5)
		_expect(projectiles.process_mode == Node.PROCESS_MODE_DISABLED,
			"Accepted Defeat disables projectile processing immediately")
		await _frames(2)
		_expect(projectiles.get_child_count() == 0, "Defeat clears remaining projectiles")
	stage.queue_free()
	await _frames(3)


func _test_distributed_lightning() -> void:
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var stage: Node = scene.instantiate()
	stage.call(&"set_intro_tutorial_enabled", false)
	root.add_child(stage)
	var player: Node = stage.get_node(^"Player")
	var selector: Node = stage.get_node(^"Player/TargetSelector")
	var opponents: Node = stage.get_node(^"Opponents")
	for enemy: Node in opponents.get_children():
		enemy.call(&"die")
	await _frames(44)
	_expect(opponents.get_child_count() == 4, "Wave 2 spawns 4 scouts for distributed Lightning check")
	# Move player out of lock-on range to verify Lightning does not require lock-on.
	selector.set(&"current_target", null)
	player.call(&"add_ultimate", 100)
	_bus.spell_casted.emit(&"lightning")
	_expect(player.get(&"ultimate_points") == 0, "Distributed Lightning spends 100 POWER once and awards 0 POWER")
	var all_split_ok: bool = opponents.get_child_count() == 4
	for enemy: Node in opponents.get_children():
		if enemy.get(&"current_hp") != 30:
			all_split_ok = false
	_expect(all_split_ok, "180 HP Lightning splits evenly (45 each) across all 4 living 75-HP scouts without lock-on")
	# Verify simultaneous Lightning kills advance cleanly to Wave 3 without stalling.
	player.call(&"add_ultimate", 100)
	_bus.spell_casted.emit(&"lightning")
	await _frames(44)
	_expect(opponents.get_child_count() == 5 and player.get(&"ultimate_points") == 0,
		"Simultaneous multi-enemy Lightning kills advance cleanly to Wave 3 with zero bonus POWER")
	stage.queue_free()
	await _frames(3)


func _test_basic_attack_cooldown(source: PackedScene) -> void:
	var session: Node = source.instantiate()
	root.add_child(session)
	await _frames(3)
	_screen(session).emit_signal(&"play_requested")
	await _finish_opening(session, true)
	await _frames(3)
	_key(KEY_T)
	await _frames(45)
	var stage: Node = _screen(session)
	var player: Node = stage.get_node(^"Player")
	var combat: Node = stage.get(&"_combat") as Node
	var opponents: Node = stage.get_node(^"Opponents")
	var scout: Node = opponents.get_child(0)
	var player_visual: PlayerVisual = player.get_node(^"PlayerVisual") as PlayerVisual
	var spell_notice: Label = stage.find_child("SpellNotice", true, false) as Label

	# 1. Accepted Horizontal starts shared 0.35s cooldown; Vertical & Horizontal rejected during cooldown.
	_bus.spell_casted.emit(&"horizontal")
	_expect(scout.get(&"current_hp") == 36 and player.get(&"ultimate_points") == 15
		and bool(combat.call(&"is_basic_on_cooldown"))
		and is_equal_approx(float(combat.call(&"get_basic_cooldown_remaining")), 0.35),
		"QA-17: Accepted Horizontal deals 24 HP, grants +15 POWER, and starts 0.35s shared cooldown")
	var resolved_before: int = _cues.get(&"attack_impact", 0)
	_bus.spell_casted.emit(&"vertical")
	_bus.spell_casted.emit(&"horizontal")
	_expect(scout.get(&"current_hp") == 36 and player.get(&"ultimate_points") == 15
		and _cues.get(&"attack_impact", 0) == resolved_before
		and spell_notice.visible and spell_notice.text == "Basic attack cooling down.",
		"QA-17: Rejected basics during cooldown deal 0 damage, grant 0 POWER, and emit concise rejection feedback")

	# 2. Healing and Lightning remain independent during active basic cooldown.
	player.call(&"take_damage", 1)
	player.call(&"add_ultimate", 25)
	_bus.spell_casted.emit(&"love")
	_expect(player.get(&"current_hp") == 5 and player_visual.get_current_pose() == PlayerVisual.Pose.HEAL_JOY,
		"QA-17: Healing resolves independently while basic attack cooldown is active")
	player.call(&"add_ultimate", 100)
	_bus.spell_casted.emit(&"lightning")
	_expect(player.get(&"ultimate_points") == 0 and scout.get(&"current_hp") == 0,
		"QA-17: Lightning resolves independently while basic attack cooldown is active")

	# Wait for cooldown expiration and confirm rejected attacks were NEVER queued.
	await _frames(45)
	var selector: Node = player.get_node(^"TargetSelector")
	scout = selector.get(&"current_target") as Node
	var hp_after_wait: int = int(scout.get(&"current_hp"))
	_expect(not bool(combat.call(&"is_basic_on_cooldown")) and hp_after_wait == 75,
		"QA-17: Cooldown expires cleanly without executing previously rejected queued attacks")

	# 3. Pause Menu and Moveset Guide freeze cooldown progression.
	_bus.spell_casted.emit(&"vertical")
	_expect(scout.get(&"current_hp") == 45 and bool(combat.call(&"is_basic_on_cooldown")),
		"QA-17: Vertical accepted immediately after cooldown expiration (30 HP)")
	await _frames(4)
	_key(KEY_ESCAPE)
	await _frames(3)
	var before_pause_cd: float = float(combat.call(&"get_basic_cooldown_remaining"))
	await _frames(10)
	_expect(paused and before_pause_cd > 0.0
		and is_equal_approx(float(combat.call(&"get_basic_cooldown_remaining")), before_pause_cd),
		"QA-17: Pause Menu freezes Basic Attack cooldown progression")
	_key(KEY_ESCAPE)
	await _frames(2)
	_key(KEY_H)
	await _frames(2)
	var before_guide_cd: float = float(combat.call(&"get_basic_cooldown_remaining"))
	await _frames(10)
	_expect(paused and before_guide_cd > 0.0
		and is_equal_approx(float(combat.call(&"get_basic_cooldown_remaining")), before_guide_cd),
		"QA-17: Moveset Guide modal pause freezes Basic Attack cooldown progression")
	_key(KEY_H)
	await _frames(23)
	_expect(not bool(combat.call(&"is_basic_on_cooldown")),
		"QA-17: Cooldown resumes and expires normally after unpausing")

	# 4. Restart resets cooldown state cleanly.
	_bus.spell_casted.emit(&"horizontal")
	_expect(bool(combat.call(&"is_basic_on_cooldown")), "Active cooldown set before Restart check")
	_bus.game_over.emit()
	await _frames(4)
	var outcome: Node = _screen(session)
	outcome.emit_signal(&"restart_requested")
	await _frames(4)
	var restarted_stage: Node = _screen(session)
	var restarted_combat: Node = restarted_stage.get(&"_combat") as Node
	_expect(not bool(restarted_combat.call(&"is_basic_on_cooldown"))
		and is_zero_approx(float(restarted_combat.call(&"get_basic_cooldown_remaining"))),
		"QA-17: Restart resets Basic Attack cooldown state to 0.0s")
	session.queue_free()
	await _frames(4)


func _test_boss_death_presentation(source: PackedScene) -> void:
	# 1. Verify delayed 1.00s Victory, boss shutdown, projectile clearing, duplicate-event safety, and pause freeze.
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var stage: Node = scene.instantiate()
	var one_wave: Array[DaytimeWave] = [DaytimeWave.new(1, 30)]
	stage.set(&"waves", one_wave)
	stage.call(&"set_intro_tutorial_enabled", false)
	root.add_child(stage)
	var opponents: Node = stage.get_node(^"Opponents")
	var projectiles: Node = stage.get_node(^"Projectiles")
	var player: Node = stage.get_node(^"Player")
	var wins_before: int = _wins
	var losses_before: int = _losses

	# Clear single scout wave to spawn Boss (ordinary scout defeat remains immediate 0.24s).
	opponents.get_child(0).call(&"die")
	await _frames(44)
	var boss: Node = opponents.get_node_or_null(^"Boss")
	_expect(is_instance_valid(boss), "QA-09 fixture spawns Suited boss cleanly")
	if not is_instance_valid(boss):
		stage.queue_free()
		await _frames(3)
		return
	# Inject an active hostile projectile before lethal damage to verify terminal cleanup.
	var live_shot: Node2D = (load("res://src/components/enemy_shot.gd") as GDScript).new() as Node2D
	live_shot.position = Vector2(700, 360)
	projectiles.add_child(live_shot)
	boss.call(&"take_damage", 450)
	var boss_timer: Timer = stage.get_node(^"BossDeathPresentation") as Timer
	_expect(_wins == wins_before and _losses == losses_before
		and not boss_timer.is_stopped()
		and projectiles.process_mode == Node.PROCESS_MODE_DISABLED
		and opponents.process_mode == Node.PROCESS_MODE_DISABLED,
		"QA-09: Lethal boss hit starts 1.00s timer and disables boss & projectiles immediately")
	await _frames(2)
	_expect(projectiles.get_child_count() == 0, "QA-09: Remaining hostile projectiles are cleared on boss defeat")
	# Duplicate defeat notifications & posthumous damage cannot fire duplicate outcomes or Defeat.
	_bus.enemy_defeated.emit(boss)
	player.call(&"take_damage", 5)
	_expect(_wins == wins_before and _losses == losses_before,
		"QA-09: Duplicate defeat or posthumous damage during animation cannot trigger premature Victory or Defeat")
	# Pausing freezes the pending boss death timer cleanly.
	var remaining_before_pause: float = boss_timer.time_left
	paused = true
	await _frames(10)
	_expect(is_equal_approx(boss_timer.time_left, remaining_before_pause),
		"QA-09: Pause freezes the pending BossDeathPresentation timer")
	paused = false
	await _frames(64)
	_expect(_wins == wins_before + 1 and _losses == losses_before,
		"QA-09: Unpaused boss death presentation emits exactly one stage_cleared after 1.00s")
	stage.queue_free()
	await _frames(3)

	# 2. Verify Restart / scene exit during pending boss death presentation safely cancels callbacks.
	var stage2: Node = scene.instantiate()
	var one_wave2: Array[DaytimeWave] = [DaytimeWave.new(1, 30)]
	stage2.set(&"waves", one_wave2)
	stage2.call(&"set_intro_tutorial_enabled", false)
	root.add_child(stage2)
	stage2.get_node(^"Opponents").get_child(0).call(&"die")
	await _frames(44)
	var boss2: Node = stage2.get_node(^"Opponents").get_node_or_null(^"Boss")
	var wins_before_cancel: int = _wins
	if is_instance_valid(boss2):
		boss2.call(&"take_damage", 450)
		await _frames(15)
		stage2.queue_free()
		await _frames(60)
		_expect(_wins == wins_before_cancel,
			"QA-09: Exiting/restarting stage during pending boss death animation cancels Victory safely")
	else:
		stage2.queue_free()
		await _frames(3)


func _test_wave_four_pressure() -> void:
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var stage: Node = scene.instantiate()
	stage.call(&"set_intro_tutorial_enabled", false)
	root.add_child(stage)
	var player: Node2D = stage.get_node(^"Player") as Node2D
	var opponents: Node = stage.get_node(^"Opponents")
	var projectiles: Node = stage.get_node(^"Projectiles")
	for wave: int in range(3):
		for enemy: Node in opponents.get_children():
			enemy.call(&"die")
		await _frames(44)
	var spawns: Array[Node] = opponents.get_children()
	var min_spawn_gap: float = INF
	for first: int in range(spawns.size()):
		for second: int in range(first + 1, spawns.size()):
			min_spawn_gap = minf(min_spawn_gap, (spawns[first] as Node2D).position.distance_to((spawns[second] as Node2D).position))
	_expect(spawns.size() == 6 and min_spawn_gap >= 80.0 and player.get(&"current_hp") == 5,
		"Wave 4 starts with six well-spaced enemies and time to react before damage")
	_key(KEY_A, false, true, true)
	_key(KEY_W, false, true, true)
	await _frames(75)
	_key(KEY_A, false, false, true)
	_key(KEY_W, false, false, true)
	var corner: Vector2 = player.position
	_key(KEY_D, false, true, true)
	var peak_shots: int = 0
	for sample: int in range(9):
		await _frames(10)
		peak_shots = maxi(peak_shots, projectiles.get_child_count())
	_key(KEY_D, false, false, true)
	print("BALANCE Wave 4: %.2f px spawn gap, %.2f px corner escape, %d hearts, %d sampled peak projectiles" % [
		min_spawn_gap, player.position.x - corner.x, player.get(&"current_hp"), peak_shots])
	_expect(player.position.x > corner.x + 330.0 and bool(player.call(&"is_alive")),
		"Felice can escape the corner along the wall while Wave 4 fires")
	_expect(peak_shots >= 3 and peak_shots <= 12, "Three scouts maintain bounded projectile pressure")
	stage.queue_free()
	await _frames(3)


func _test_contact_damage(source: PackedScene) -> void:
	var session: Node = source.instantiate()
	root.add_child(session)
	await _frames(3)
	_screen(session).emit_signal(&"play_requested")
	await _finish_opening(session, true)
	await _frames(4)
	var stage: Node = _screen(session)
	var player: Node2D = stage.get_node(^"Player") as Node2D
	var opponents: Node = stage.get_node(^"Opponents")
	var tutorial: Node = stage.get_node(^"Tutorial")
	for scout: Node2D in opponents.get_children():
		scout.position = player.position
	await _frames(3)
	_expect(player.get(&"current_hp") == 5, "Overlapping training bodies deal no contact damage during intro dialogue")
	_finish_tutorial_intro()
	await _frames(3)
	_expect(player.get(&"current_hp") == 5, "Overlapping training bodies deal no damage during practice")
	tutorial.call(&"finish_training_practice")
	await _frames(44)
	for scout: Node2D in opponents.get_children():
		scout.set(&"attacks_enabled", false)
		scout.set_physics_process(false)
	var first: Node2D = opponents.get_child(0) as Node2D
	var second: Node2D = opponents.get_child(1) as Node2D
	first.position = player.position + Vector2(40.0, 0.0)
	await _frames(2)
	_expect(player.get(&"current_hp") == 5, "Contact uses the two circle radii even when rendered artwork overlaps")
	first.position = player.position
	second.position = player.position
	await _frames(2)
	_expect(player.get(&"current_hp") == 4 and bool(tutorial.get(&"_heal_prompted")),
		"Two overlapping combat enemies apply one heart of damage and trigger first-damage Healing")
	_key(KEY_H)
	var protection: float = stage.get(&"_contact_protection_left")
	await _frames(65)
	_expect(paused and is_equal_approx(stage.get(&"_contact_protection_left"), protection) and player.get(&"current_hp") == 4,
		"Guide pause freezes both contact damage and its protection timer")
	_key(KEY_H)
	var shot_script: GDScript = load("res://src/components/enemy_shot.gd") as GDScript
	var shot: CharacterBody2D = shot_script.new() as CharacterBody2D
	shot.position = player.position - Vector2(70, 0)
	shot.velocity = Vector2(240, 0)
	shot.set(&"damage", 5)
	stage.add_child(shot)
	await _frames(18)
	_expect(player.get(&"current_hp") == 3, "A real projectile still damages the player during contact protection")
	await _frames(34)
	_expect(player.get(&"current_hp") == 3, "Continuous overlap cannot drain HP inside the shared one-second window")
	await _frames(14)
	_expect(player.get(&"current_hp") == 2, "Continuous overlap deals one new contact hit after protection expires")
	session.queue_free()
	await _frames(3)


func _test_tutorial_skip() -> void:
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var stage: Node = scene.instantiate()
	root.add_child(stage)
	_skip_dialogue()
	var tutorial: Label = stage.find_child("TutorialHint", true, false) as Label
	var opponents: Node = stage.get_node(^"Opponents")
	var player: Node2D = stage.get_node(^"Player") as Node2D
	var scout: Node2D = opponents.get_child(0) as Node2D
	opponents.get_child(1).queue_free()
	var contact_position: Vector2 = player.position + Vector2(50.0, 0.0)
	scout.position = contact_position
	Input.action_press(&"move_right")
	await _frames(22)
	Input.action_release(&"move_right")
	_expect(scout.position == contact_position, "Walking into a safe scout does not push it away from its position")
	_expect(tutorial != null and tutorial.text == HORIZONTAL_HINT,
		"The lesson can teach spells when only one target remains")
	if tutorial == null:
		stage.queue_free()
		await _frames(3)
		return

	var casts_before_skip: int = _cast_count
	_mouse(true)
	_extend()
	_key(KEY_T)
	_mouse(false)
	await _frames(2)
	_expect(not tutorial.visible and _cast_count == casts_before_skip,
		"Skipping consumes the key and discards an in-progress gesture")
	_expect(not is_instance_valid(scout) and opponents.get_child_count() == 0 and player.get(&"ultimate_points") == 0,
		"Mid-stroke dismissal retires the practice roster and awards no POWER")
	await _frames(44)
	var live_scout: Node2D = player.get_node(^"TargetSelector").get(&"current_target") as Node2D
	_expect(opponents.get_child_count() == 3 and bool(live_scout.get(&"attacks_enabled")),
		"Mid-stroke dismissal starts the first combat wave")
	var pursuit_start: Vector2 = live_scout.position
	await _frames(45)
	_expect(live_scout.position.x < pursuit_start.x, "Combat Wave 1 restores pursuit between volleys")
	_mouse(true)
	_extend()
	_mouse(false)
	_expect(_cast_count == casts_before_skip + 1 and live_scout.get(&"current_hp") == 36,
		"A fresh gesture works in Combat Wave 1 after dismissing the tutorial")
	stage.queue_free()
	await _frames(3)


func _test_optional_advanced() -> void:
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var stage: Node = scene.instantiate()
	var waves: Array[DaytimeWave] = [DaytimeWave.new(1, 300)]
	stage.set(&"waves", waves)
	root.add_child(stage)
	var player: Node = stage.get_node(^"Player")
	var opponents: Node = stage.get_node(^"Opponents")
	var scout: Node = opponents.get_child(0)
	var hint: Label = stage.find_child("TutorialHint", true, false) as Label
	var overlay: DialogueOverlay = stage.get_node(^"Tutorial/TutorialDialogue") as DialogueOverlay
	var combat: Node = stage.get(&"_combat") as Node
	_bus.spell_casted.emit(&"vertical")
	_expect(scout.get(&"current_hp") == 60 and player.get(&"ultimate_points") == 0, "Blocking dialogue rejects even a published cast")
	_finish_tutorial_intro()
	opponents.get_child(1).queue_free()
	_bus.spell_casted.emit(&"vertical")
	_expect(scout.get(&"current_hp") == 30 and hint.text.begins_with("Move with WASD"),
		"Out-of-order positive hits are observed without bypassing movement")
	Input.action_press(&"move_right")
	await _frames(22)
	Input.action_release(&"move_right")
	_expect(hint.text == HORIZONTAL_HINT, "One target waives E and retains the earlier vertical hit")
	combat.set(&"horizontal_damage", 0)
	_bus.spell_casted.emit(&"horizontal")
	_expect(hint.text == HORIZONTAL_HINT and player.get(&"ultimate_points") == 15 and not bool(scout.get(&"attacks_enabled")),
		"Zero damage neither charges POWER nor completes the safe lesson")
	combat.set(&"horizontal_damage", 24)
	_bus.spell_casted.emit(&"horizontal")
	_expect(player.get(&"ultimate_points") == 30 and not scout.is_queued_for_deletion() and hint.visible,
		"QA-23: Landing both basics keeps Safe Training active until the practice enemy is defeated")
	scout.call(&"die")
	await _frames(2)
	_expect(not hint.visible and not overlay.sequence.is_active(),
		"Defeating the remaining training enemy completes Safe Training and enters transition")
	await _frames(44)
	_expect("+15 POWER" in hint.text and not ("heart" in hint.text.to_lower()) and not overlay.blocks_input,
		"Wave 1 begins non-blocking POWER guidance and keeps Healing contextual")
	var caption: Label = overlay.find_child("DialogueText", true, false) as Label
	_bus.spell_casted.emit(&"lightning")
	_expect(player.get(&"ultimate_points") == 30 and caption.text.begins_with("That's BASIC ATTACK"),
		"Rejected Lightning cannot trigger the narrative reaction")
	scout = opponents.get_child(0)
	for index: int in range(5):
		_bus.spell_casted.emit(&"vertical")
		await _frames(22)
	_expect(player.get(&"ultimate_points") == 100 and scout.get(&"current_hp") == 150
		and "Full POWER" in hint.text and not ("3-stroke" in hint.text.to_lower()),
		"Only earned full POWER unlocks actionable Lightning guidance without misleading 3-stroke copy")
	overlay.sequence.advance()
	_expect(caption.text == "Now, let's do ULTIMATE!", "The full gauge unlocks Quinta's Lightning instruction")
	_draw_stroke(PackedVector2Array([
		Vector2(550, 565), Vector2(605, 465), Vector2(545, 465), Vector2(600, 365),
	]))
	var tutorial_speaker: Label = overlay.find_child("Speaker", true, false) as Label
	_expect(player.get(&"ultimate_points") == 0 and scout.get(&"current_hp") == 0
		and caption.text == "...!!" and tutorial_speaker != null and tutorial_speaker.text == "Felice",
		"A real bottom-to-top Lightning gesture during the non-blocking caption deals full 180 HP to the solo scout and shows Felice's reaction")
	overlay.sequence.advance()
	_expect(caption.text.begins_with("That's ULTIMATE") and not ("HEART" in caption.text),
		"Kuroneko celebrates Ultimate without prematurely triggering healing guidance while undamaged")
	stage.queue_free()
	await _frames(3)


func _test_contextual_healing_tutorial(source: PackedScene) -> void:
	# 1. Verify PatternRecognizer supports both Lightning directions & upper-notch Heart outline.
	var recognizer: PatternRecognizer = PatternRecognizer.new()
	var lightning_top_down: PackedVector2Array = PackedVector2Array([
		Vector2(600, 260), Vector2(545, 360), Vector2(605, 360), Vector2(550, 460),
	])
	var lightning_bottom_up: PackedVector2Array = PackedVector2Array([
		Vector2(550, 460), Vector2(605, 360), Vector2(545, 360), Vector2(600, 260),
	])
	var heart_from_notch: PackedVector2Array = PackedVector2Array([
		Vector2(560, 310), Vector2(515, 270), Vector2(475, 305), Vector2(495, 375),
		Vector2(560, 440), Vector2(625, 375), Vector2(645, 305), Vector2(605, 270),
		Vector2(564, 312),
	])
	_expect(recognizer.recognize(lightning_top_down) == &"lightning"
		and recognizer.recognize(lightning_bottom_up) == &"lightning"
		and recognizer.recognize(heart_from_notch) == &"love",
		"BATCH-DIALOGUE-02: Both Lightning directions and upper-notch Heart outline recognize cleanly")

	# 2. Verify RA-04 (blocking tutorial clears bottom HUD & top HUD) and RA-03 (caption clears Hearts/Notices/Hint).
	var session: Node = source.instantiate()
	root.add_child(session)
	await _frames(3)
	_screen(session).emit_signal(&"play_requested")
	await _finish_opening(session, true)
	await _frames(4)
	var stage: Node = _screen(session)
	var tutorial_overlay: DialogueOverlay = stage.get_node_or_null(^"Tutorial/TutorialDialogue") as DialogueOverlay
	var tutorial_box: Control = tutorial_overlay.find_child("DialogueBox", true, false) as Control if tutorial_overlay != null else null
	var ult_container: Control = stage.find_child("UltContainer", true, false) as Control
	var hearts_row: Control = stage.find_child("HeartsRow", true, false) as Control
	var encounter_lbl: Control = stage.find_child("EncounterNotice", true, false) as Control
	var guide: ControlsGuide = stage.get_node(^"ControlsGuide") as ControlsGuide
	await _frames(2)
	_expect(tutorial_box != null and ult_container != null and hearts_row != null and encounter_lbl != null,
		"BATCH-DIALOGUE-02: Artist Tutorial bubble and HUD controls exist in live stage")
	if tutorial_box != null and ult_container != null and hearts_row != null and encounter_lbl != null:
		var modal_rect: Rect2 = tutorial_box.get_global_rect()
		_expect(not modal_rect.intersects(ult_container.get_global_rect())
			and not modal_rect.intersects(guide.get_guide_rect())
			and not modal_rect.intersects(hearts_row.get_global_rect())
			and not modal_rect.intersects(encounter_lbl.get_global_rect()),
			"BATCH-DIALOGUE-02 RA-04: Blocking Tutorial speech bubble clears POWER gauge, Controls Guide, Hearts, and EncounterNotice")

	# Complete Tutorial Intro and Safe Practice cleanly into Step.ADVANCED.
	_finish_tutorial_intro()
	var player: Node = stage.get_node(^"Player")
	var hint: Label = stage.find_child("TutorialHint", true, false) as Label
	var tutorial_node: Node = stage.get_node(^"Tutorial")
	# Safe practice must NOT trigger healing guidance even if damage is zero or early.
	tutorial_node.call(&"observe_damage", 20)
	_expect(not bool(tutorial_node.get(&"_heal_prompted")),
		"BATCH-DIALOGUE-02: Safe practice never triggers contextual healing guidance")
	# Clear the two training enemies with four vertical hits.
	var vertical_stroke: PackedVector2Array = PackedVector2Array([Vector2(560, 255), Vector2(560, 410)])
	for _hit: int in range(4):
		_draw_stroke(vertical_stroke)
		await _frames(22)
	await _frames(2)
	_expect(not tutorial_overlay.sequence.is_active() and not hint.visible,
		"The completion transition has no contextual caption or hint")
	await _frames(44)
	_expect(not bool(tutorial_node.call(&"blocks_aggression")) and tutorial_overlay.sequence.is_active()
		and not tutorial_overlay.blocks_input,
		"Combat Wave 1 starts the non-blocking contextual caption")
	var caption_label: Label = tutorial_overlay.find_child("DialogueText", true, false) as Label
	var caption_rect: Rect2 = tutorial_box.get_global_rect() if tutorial_box != null else Rect2()
	var hint_rect: Rect2 = hint.get_global_rect() if hint != null else Rect2()
	_expect(not caption_rect.intersects(hearts_row.get_global_rect())
		and not caption_rect.intersects(encounter_lbl.get_global_rect())
		and not caption_rect.intersects(hint_rect)
		and not caption_rect.intersects(ult_container.get_global_rect()),
		"BATCH-DIALOGUE-02 RA-03: Non-blocking Tutorial caption clears Hearts, EncounterNotice, TutorialHint, and POWER gauge")

	# 3. Simultaneous milestone test: First damage arrives while tutorial_power caption is still active!
	for enemy: Node in stage.get_node(^"Opponents").get_children():
		enemy.set(&"attacks_enabled", false)
		enemy.set_physics_process(false)
	# Spend/reset POWER to 0 to verify insufficient POWER still shows guidance without granting artificial POWER.
	player.set(&"ultimate_points", 0)
	var hp_before: int = int(player.get(&"current_hp"))
	player.call(&"take_damage", 0)
	_expect(int(player.get(&"current_hp")) == hp_before and not bool(tutorial_node.get(&"_heal_prompted")),
		"BATCH-DIALOGUE-02: Zero damage does not trigger contextual healing")
	player.call(&"take_damage", 1)
	_expect(int(player.get(&"current_hp")) == hp_before - 1
		and int(player.get(&"ultimate_points")) == 0
		and caption_label.text.begins_with("That's BASIC ATTACK")
		and bool(tutorial_node.get(&"_heal_caption_pending"))
		and "25 POWER" in hint.text and "top notch" in hint.text,
		"BATCH-DIALOGUE-02: First damage during an active caption queues healing without clobbering or granting artificial POWER")

	# Advancing the active tutorial_power caption presents the queued contextual Healing caption once!
	tutorial_overlay.sequence.advance()
	await _frames(2)
	_expect(tutorial_overlay.sequence.is_active() and not tutorial_overlay.blocks_input
		and "HEART" in caption_label.text and "25 POWER" in caption_label.text
		and "upper inward notch" in caption_label.text
		and int(player.get(&"ultimate_points")) == 0,
		"BATCH-DIALOGUE-02: Queued contextual Healing caption appears cleanly once active caption finishes")
	await _frames(2)
	var heal_caption_rect: Rect2 = tutorial_box.get_global_rect() if tutorial_box != null else Rect2()
	var heal_diag_rect: Rect2 = tutorial_node.call(&"get_diagram_rect")
	_expect(tutorial_node.call(&"get_active_diagram") == &"love"
		and heal_diag_rect.size.is_equal_approx(Vector2(144.0, 144.0))
		and heal_diag_rect.position.y > heal_caption_rect.end.y
		and heal_diag_rect.end.y < ult_container.get_global_rect().position.y,
		"BATCH-GUIDE: Contextual Healing displays Quinta's heart diagram cleanly between speech bubble and POWER gauge")

	# Modal Controls Guide (H) & Pause (Esc) respect active contextual Healing caption.
	var timer: Timer = tutorial_node.get(&"_caption_timer") as Timer
	_key(KEY_H)
	var guide_remaining: float = timer.time_left
	await _frames(15)
	_expect(paused and not tutorial_overlay.visible
		and (tutorial_node.call(&"get_diagram_rect") as Rect2) == Rect2()
		and is_equal_approx(timer.time_left, guide_remaining),
		"Modal Controls Guide hides Healing and freezes the caption's remaining time")
	_key(KEY_H)
	_expect(not paused and tutorial_overlay.visible
		and (tutorial_node.call(&"get_diagram_rect") as Rect2).size.is_equal_approx(Vector2(144.0, 144.0)),
		"BATCH-DIALOGUE-02: Closing Modal Controls Guide restores active Healing caption and diagram")
	_key(KEY_ESCAPE)
	await _frames(3)
	var paused_remaining: float = timer.time_left
	await _frames(15)
	_expect(paused and tutorial_overlay.layer == DialogueOverlay.CAPTION_LAYER
		and is_equal_approx(timer.time_left, paused_remaining),
		"Pause Menu freezes the caption countdown below the PauseOverlay layer")
	_key(KEY_ESCAPE)
	await _frames(2)
	_expect(not paused and tutorial_overlay.visible,
		"BATCH-DIALOGUE-02: Resuming from Pause preserves active Healing caption")

	_draw_stroke(heart_from_notch)
	_expect(tutorial_overlay.sequence.is_active() and tutorial_node.call(&"get_active_diagram") == &"love",
		"A Heart rejected for insufficient POWER leaves the Healing caption active")
	player.call(&"add_ultimate", 25)
	_draw_stroke(heart_from_notch)
	_expect(not tutorial_overlay.sequence.is_active()
		and player.get(&"current_hp") == hp_before and player.get(&"ultimate_points") == 0
		and tutorial_node.call(&"get_active_diagram") == &""
		and (tutorial_node.call(&"get_diagram_rect") as Rect2) == Rect2(),
		"A successful Heart closes the Healing caption and clears its diagram immediately")
	player.call(&"take_damage", 1)
	await _frames(2)
	_expect(not tutorial_overlay.sequence.is_active() and int(player.get(&"ultimate_points")) == 0,
		"BATCH-DIALOGUE-02: Repeated damage does not replay Healing guidance or grant POWER")

	# Earned full POWER activates the Ultimate caption and Quinta's Lightning diagram cleanly.
	player.call(&"add_ultimate", 100)
	await _frames(2)
	var ult_caption_rect: Rect2 = tutorial_box.get_global_rect() if tutorial_box != null else Rect2()
	var ult_diag_rect: Rect2 = tutorial_node.call(&"get_diagram_rect")
	_expect(tutorial_overlay.sequence.is_active()
		and tutorial_node.call(&"get_active_diagram") == &"lightning"
		and ult_diag_rect.size.is_equal_approx(Vector2(128.0, 128.0))
		and ult_diag_rect.position.y > ult_caption_rect.end.y
		and ult_diag_rect.end.y < ult_container.get_global_rect().position.y,
		"BATCH-GUIDE: Earned full POWER displays Quinta's lightning diagram cleanly between speech bubble and POWER gauge")
	_expect(is_equal_approx(timer.wait_time, 8.0) and timer.time_left > 7.5,
		"A contextual prompt is given eight seconds of gameplay time")
	await create_timer(7.1, false).timeout
	_expect(tutorial_overlay.sequence.is_active(), "The prompt remains visible before the timeout without a cast")
	await create_timer(1.05, false).timeout
	_expect(not tutorial_overlay.sequence.is_active() and tutorial_node.call(&"get_active_diagram") == &""
		and (tutorial_node.call(&"get_diagram_rect") as Rect2) == Rect2(),
		"The Ultimate caption and its diagram clear on timeout without casting")

	# Lethal damage enters terminal outcome cleanly and Restart bypasses tutorial completely.
	player.call(&"take_damage", 200)
	await _frames(3)
	var defeat: Node = _screen(session)
	_expect(defeat.scene_file_path.ends_with("/outcome_screen.tscn"),
		"BATCH-DIALOGUE-02: Terminal defeat cleanly ends stage after contextual healing")
	defeat.emit_signal(&"restart_requested")
	await _frames(4)
	var restarted: Node = _screen(session)
	var restarted_player: Node = restarted.get_node(^"Player")
	_expect(restarted.get_node_or_null(^"Tutorial") == null,
		"BATCH-DIALOGUE-02: Restart bypasses tutorial and contextual healing")
	restarted_player.call(&"take_damage", 1)
	await _frames(2)
	_expect(restarted.get_node_or_null(^"Tutorial") == null,
		"BATCH-DIALOGUE-02: Damage after Restart never spawns tutorial healing guidance")
	session.queue_free()
	await _frames(3)

	# 4. Verify T dismissal prevents later damage from triggering healing, and lethal first hit skips healing.
	var stage_t: Node = (load("res://src/levels/daytime_stage.tscn") as PackedScene).instantiate()
	root.add_child(stage_t)
	_finish_tutorial_intro()
	_key(KEY_T)
	var player_t: Node = stage_t.get_node(^"Player")
	var overlay_t: DialogueOverlay = stage_t.get_node(^"Tutorial/TutorialDialogue") as DialogueOverlay
	await _frames(44)
	player_t.call(&"take_damage", 1)
	await _frames(2)
	_expect(not overlay_t.sequence.is_active() and not overlay_t.visible
		and (stage_t.get_node(^"Tutorial").call(&"get_diagram_rect") as Rect2) == Rect2(),
		"BATCH-DIALOGUE-02: T dismissal prevents subsequent damage from triggering healing guidance or diagrams")
	stage_t.queue_free()
	await _frames(3)

	var stage_lethal: Node = (load("res://src/levels/daytime_stage.tscn") as PackedScene).instantiate()
	root.add_child(stage_lethal)
	_finish_tutorial_intro()
	var tut_lethal: Node = stage_lethal.get_node(^"Tutorial")
	var overlay_lethal: DialogueOverlay = stage_lethal.get_node(^"Tutorial/TutorialDialogue") as DialogueOverlay
	tut_lethal.call(&"finish_training_practice")
	await _frames(44)
	overlay_lethal.sequence.advance()
	await _frames(2)
	var player_lethal: Node = stage_lethal.get_node(^"Player")
	player_lethal.call(&"take_damage", 200)
	await _frames(2)
	_expect(not overlay_lethal.sequence.is_active() and not bool(tut_lethal.get(&"_heal_prompted")),
		"BATCH-DIALOGUE-02: Lethal first damage does not trigger contextual healing guidance")
	stage_lethal.queue_free()
	await _frames(3)


func _test_late_tutorial_cutoff() -> void:
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var stage: Node = scene.instantiate()
	root.add_child(stage)
	_finish_tutorial_intro()
	var tutorial: Node = stage.get_node(^"Tutorial")
	var overlay: DialogueOverlay = tutorial.get_node(^"TutorialDialogue") as DialogueOverlay
	var hint: Label = stage.find_child("TutorialHint", true, false) as Label
	var player: Node = stage.get_node(^"Player")
	var opponents: Node = stage.get_node(^"Opponents")
	tutorial.call(&"finish_training_practice")
	await _frames(44)
	for enemy: Node in opponents.get_children():
		enemy.call(&"die")
	await _frames(44)
	player.call(&"add_ultimate", 100)
	overlay.sequence.advance()
	player.call(&"take_damage", 1)
	_expect(stage.get(&"_wave_index") == 1 and overlay.visible and hint.visible
		and tutorial.call(&"get_active_diagram") == &"lightning" and bool(tutorial.get(&"_heal_caption_pending")),
		"Wave 2 can show Lightning while first-damage Healing is queued")
	for enemy: Node in opponents.get_children():
		enemy.call(&"die")
	await _frames(44)
	var timer: Timer = tutorial.get(&"_caption_timer") as Timer
	_expect(stage.get(&"_wave_index") == 2 and not overlay.sequence.is_active() and not overlay.visible
		and not hint.visible and hint.text.is_empty() and timer.is_stopped()
		and not bool(tutorial.get(&"_heal_caption_pending")) and tutorial.call(&"get_active_diagram") == &""
		and (tutorial.call(&"get_diagram_rect") as Rect2) == Rect2(),
		"Wave 3 entry retires captions, hints, timers, diagrams and queued guidance")
	for wave: int in range(2):
		for enemy: Node in opponents.get_children():
			enemy.call(&"die")
		await _frames(44)
	var boss: Node = opponents.get_node(^"Boss")
	boss.call(&"take_damage", 264)
	_bus.spell_casted.emit(&"lightning")
	player.call(&"take_damage", 1)
	_bus.spell_casted.emit(&"lightning")
	var notice: Label = stage.find_child("SpellNotice", true, false) as Label
	var encounter: Label = stage.find_child("EncounterNotice", true, false) as Label
	_expect(boss.get(&"current_hp") == 6 and not overlay.sequence.is_active() and not overlay.visible
		and not hint.visible and tutorial.call(&"get_active_diagram") == &"" and timer.is_stopped(),
		"At Suited 6/450, damage and Lightning cannot reopen tutorial guidance")
	_expect(notice.visible and notice.text == "Fill the gauge to cast Lightning."
		and encounter.text.begins_with("Final Boss"), "Spell rejection and encounter notices still work at Suited")
	stage.queue_free()
	await _frames(3)


func _finish_tutorial_intro() -> void:
	for index: int in range(3):
		_key(KEY_SPACE)
		_key(KEY_SPACE, false, false)


func _test_configured_music(source: PackedScene, audio: AUDIO_SCRIPT) -> void:
	# 1. Verify full BGM transition lifecycle with explicit custom track overrides + Web activation gate.
	var session: Node = source.instantiate()
	var music: Node = session.get_node(^"DaytimeAudio")
	var menu_track: AudioStream = audio.get_stream(&"main_menu_bgm")
	var stage_track: AudioStream = audio.get_stream(&"gameplay_bgm")
	music.set(&"main_menu_music", menu_track)
	music.set(&"gameplay_music", stage_track)
	root.add_child(session)
	await _frames(3)
	var player_count: int = audio.get_child_count()
	_expect(audio._music_player.has_stream_playback() and audio._music_player.stream == menu_track
		and audio.get_current_music_id() == &"configured_menu_music",
		"An explicitly configured test session starts Adventure on Main Menu")
	_screen(session).emit_signal(&"play_requested")
	await _finish_opening(session, true)
	await _frames(4)
	_expect(audio._music_player.has_stream_playback() and audio._music_player.stream == menu_track
		and audio.get_current_music_id() == &"configured_menu_music",
		"Safe tutorial keeps Adventure playing seamlessly from Opening")
	_finish_tutorial_intro()
	_key(KEY_T)
	await create_timer(0.65).timeout
	_expect(audio._music_player.has_stream_playback() and audio._music_player.stream == stage_track
		and audio.get_current_music_id() == &"configured_gameplay_music"
		and audio.get_child_count() == player_count,
		"Leaving safe tutorial transitions smoothly into River Dance on the same single music player")
	_key(KEY_H)
	_expect(paused and audio._music_player.has_stream_playback()
		and audio.get_current_music_id() == &"configured_gameplay_music",
		"Controls Guide pause preserves continuous battle music")
	_bus.stage_cleared.emit()
	await create_timer(0.45).timeout
	_expect(not paused and not audio._music_player.has_stream_playback()
		and audio.get_current_music_id() == &"" and _has_effect(audio, &"victory"),
		"Victory fades out battle music completely while playing the Victory SFX stinger")
	session.queue_free()
	await _frames(3)

	# 2. Verify simulated Web audio startup gate: silent until genuine user input, then plays Adventure.
	var web_session: Node = source.instantiate()
	var web_audio: Node = web_session.get_node(^"DaytimeAudio")
	audio._playback_enabled = false
	root.add_child(web_session)
	web_audio.set(&"_activated", false)
	web_audio.set_process_input(true)
	audio.stop_music()
	await _frames(3)
	_expect(not audio._music_player.has_stream_playback(),
		"BATCH-BGM-01: Simulated Web session stays silent before genuine user input")
	_key(KEY_SPACE, true)
	await _frames(2)
	_expect(not audio._music_player.has_stream_playback(),
		"BATCH-BGM-01: Echoed key cannot activate Web audio")
	_key(KEY_SPACE, false, true)
	_key(KEY_SPACE, false, false)
	await _frames(2)
	_expect(audio._music_player.has_stream_playback()
		and audio.get_current_music_id() == &"configured_menu_music",
		"BATCH-BGM-01: Genuine player input unlocks Web audio and starts Adventure")
	web_session.queue_free()
	await _frames(3)


func _has_effect(audio: AUDIO_SCRIPT, id: StringName) -> bool:
	return _playing_effect(audio, id) != null


func _playing_effect(audio: AUDIO_SCRIPT, id: StringName) -> AudioStreamPlayer:
	for voice: AudioStreamPlayer in audio._sfx_players:
		if voice.bus == &"SFX" and voice.has_stream_playback() and voice.stream == audio.get_stream(id):
			return voice
	return null


func _screen(session: Node) -> Node:
	return session.get_child(1)


func _finish_opening(session: Node, skip: bool) -> void:
	await _frames(2)
	var opening: DialogueOverlay = _screen(session) as DialogueOverlay
	_expect(opening != null and opening.sequence.is_active()
		and session.get_child_count() == 2 and not paused,
		"Opening owns the active session slot before any gameplay or pause state exists")
	if opening == null:
		return
	if skip:
		_skip_dialogue()
		return

	var world: TextureRect = opening.get_node(^"PaintedWorld") as TextureRect
	var speaker: Label = opening.find_child("Speaker", true, false) as Label
	var body: Label = opening.find_child("DialogueText", true, false) as Label
	var casts_before: int = _cast_count
	_mouse(false)
	_key(KEY_SPACE, true)
	_expect(not world.visible and speaker.text == "???" and body.text == "Felice...",
		"Opening starts dark and ignores an inherited release and a held-key echo")
	_mouse(true)
	_extend()
	_expect(body.text == "Felice...", "A held click does not advance until released")
	_mouse(false)
	_expect(not world.visible and body.text == "FELICE, WAKE UP!", "Left click advances one dark-screen line")
	_key(KEY_SPACE)
	_key(KEY_SPACE, true)
	_key(KEY_SPACE, false, false)
	_expect(world.visible and body.text == "Who... Are you?" and speaker.text == "Felice",
		"Space advances exactly once and reveals the painted world on Opening - 4")
	_key(KEY_SPACE)
	_key(KEY_SPACE, false, false)
	_expect(speaker.text == "Kuroneko" and "AI World" in body.text,
		"STORY-FINAL-01: Opening - 5 introduces Kuroneko and the AI World lore")
	_key(KEY_SPACE)
	_key(KEY_SPACE, false, false)
	_expect(speaker.text == "Felice" and body.text == "AI... WORLD???",
		"STORY-FINAL-01: Opening - 6 advances to dual-portrait AI World reaction")
	for index: int in range(3):
		_key(KEY_SPACE)
		_key(KEY_SPACE, false, false)
	_expect(not opening.sequence.is_active() and _cast_count == casts_before,
		"Finishing the 7-line sequence consumes dialogue input instead of drawing spells")


func _skip_dialogue() -> void:
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE, false, false)


func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame


func _key(code: Key, echo: bool = false, pressed: bool = true, native: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	if native:
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	else:
		root.push_input(event)


func _mouse(pressed: bool, position: Vector2 = Vector2.INF, double_click: bool = false) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(420.0 if pressed else 560.0, 375.0) if position == Vector2.INF else position
	event.pressed = pressed
	event.double_click = double_click
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _easel_mouse(pressed: bool, viewport_position: Vector2) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = viewport_position
	event.global_position = viewport_position
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(event, true)


func _extend() -> void:
	_draw_motion(Vector2(420, 375), Vector2(540, 375))


func _repeat_combat_stroke() -> void:
	_mouse(true)
	_extend()
	_mouse(false)


func _draw_stroke(points: PackedVector2Array) -> void:
	_mouse(true, points[0])
	for index: int in range(1, points.size()):
		_draw_motion(points[index - 1], points[index])
	_mouse(false, points[points.size() - 1])


func _draw_motion(start: Vector2, end: Vector2) -> void:
	for index: int in range(1, 12):
		var event: InputEventMouseMotion = InputEventMouseMotion.new()
		event.position = start.lerp(end, float(index) / 12.0)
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
