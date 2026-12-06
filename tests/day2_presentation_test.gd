extends SceneTree

## Consolidated Day 2 Presentation & Audio Verification Suite + Interactive QA Harness.
## Covers AUD-01, VIS-09 (EnemyVisual), VIS-10 (Spell Visual Feedback),
## VIS-11 (ControlsGuide), VIS-12 (OutcomeScreen polish), and REL-ASSET-01.
##
## Automated headless run:
##   godot --headless --path <repo> --script res://tests/day2_presentation_test.gd
##
## Interactive visual & audio QA preview:
##   godot --path <repo> --script res://tests/day2_presentation_test.gd -- --preview

const MUSIC_ASSETS: Dictionary = {
	&"main_menu_bgm": "res://assets/audio/music/main_menu_bgm.ogg",
	&"gameplay_bgm": "res://assets/audio/music/gameplay_bgm.ogg",
}

const SFX_ASSETS: Dictionary = {
	&"ui_click": "res://assets/audio/sfx/ui_click.ogg",
	&"target_switch": "res://assets/audio/sfx/target_switch.ogg",
	&"invalid_gesture": "res://assets/audio/sfx/invalid_gesture.ogg",
	&"ult_ready": "res://assets/audio/sfx/ult_ready.ogg",
	&"spell_cast": "res://assets/audio/sfx/spell_cast.ogg",
	&"attack_impact": "res://assets/audio/sfx/attack_impact.ogg",
	&"enemy_hit": "res://assets/audio/sfx/enemy_hit.ogg",
	&"player_hit": "res://assets/audio/sfx/player_hit.ogg",
	&"heal": "res://assets/audio/sfx/heal.ogg",
	&"ultimate_attack": "res://assets/audio/sfx/ultimate_attack.ogg",
	&"enemy_defeat": "res://assets/audio/sfx/enemy_defeat.ogg",
	&"victory": "res://assets/audio/sfx/victory.ogg",
	&"game_over": "res://assets/audio/sfx/game_over.ogg",
}

var _passed: int = 0
var _failed: int = 0
var _is_preview: bool = false


func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--preview":
			_is_preview = true
			break
	if _is_preview:
		call_deferred("_start_preview")
	else:
		call_deferred("_run_automated_suite")


func _assert(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: %s" % message)


func _stop_audio_players(am: Node) -> void:
	for child: Node in am.get_children():
		if child is AudioStreamPlayer:
			(child as AudioStreamPlayer).stop()


func _assert_all_mouse_ignore(node: Node) -> bool:
	if node is Control and (node as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return false
	for child: Node in node.get_children():
		if not _assert_all_mouse_ignore(child):
			return false
	return true


func _run_automated_suite() -> void:
	root.size = Vector2i(1280, 720)
	await _test_aud01_audio_assets()
	await _test_vis09_enemy_visual()
	await _test_vis10_spell_feedback()
	await _test_vis11_controls_guide()
	await _test_vis12_outcome_screen()
	_test_rel_asset_01()

	await process_frame
	if _failed > 0:
		push_error("DAY 2 PRESENTATION FAILED: %d passed, %d failed" % [_passed, _failed])
		quit(1)
		return

	print("DAY 2 PRESENTATION PASS (%d assertions across 6 groups)" % _passed)
	quit(0)


func _test_aud01_audio_assets() -> void:
	var am_script: Script = ResourceLoader.load("res://src/core/audio_manager.gd") as Script
	_assert(am_script != null, "AUD-01: audio_manager.gd loads")
	if am_script == null:
		return

	var am: Node = am_script.new() as Node
	root.add_child(am)
	am.call("enable_audio")

	for music_id: StringName in MUSIC_ASSETS.keys():
		var path: String = str(MUSIC_ASSETS[music_id])
		var stream: AudioStream = ResourceLoader.load(path) as AudioStream
		var uid_id: int = ResourceLoader.get_resource_uid(path)
		_assert(stream is AudioStreamOggVorbis and stream.get_length() > 10.0, "AUD-01: music %s valid OGG" % String(music_id))
		_assert(uid_id != ResourceUID.INVALID_ID and ResourceUID.get_id_path(uid_id) == path, "AUD-01: music %s UID valid" % String(music_id))
		_assert(bool(am.call("register_stream", music_id, stream)), "AUD-01: music %s registers" % String(music_id))
		_assert(bool(am.call("play_music", music_id, true)), "AUD-01: music %s plays looping" % String(music_id))
	am.call("stop_music")

	for sfx_id: StringName in SFX_ASSETS.keys():
		var path: String = str(SFX_ASSETS[sfx_id])
		var stream: AudioStream = ResourceLoader.load(path) as AudioStream
		var uid_id: int = ResourceLoader.get_resource_uid(path)
		var is_non_looping: bool = stream is AudioStreamOggVorbis and not (stream as AudioStreamOggVorbis).loop
		_assert(is_non_looping and stream.get_length() > 0.0, "AUD-01: sfx %s non-looping OGG" % String(sfx_id))
		_assert(uid_id != ResourceUID.INVALID_ID and ResourceUID.get_id_path(uid_id) == path, "AUD-01: sfx %s UID valid" % String(sfx_id))
		_assert(bool(am.call("register_stream", sfx_id, stream)), "AUD-01: sfx %s registers" % String(sfx_id))
		_assert(bool(am.call("play_sfx", sfx_id)), "AUD-01: sfx %s plays via AudioManager" % String(sfx_id))
		_stop_audio_players(am)

	_stop_audio_players(am)
	am.queue_free()
	await process_frame


func _test_vis09_enemy_visual() -> void:
	var rotating_parent: Node2D = Node2D.new()
	rotating_parent.rotation = 1.25
	root.add_child(rotating_parent)

	var mob: EnemyVisual = EnemyVisual.new()
	rotating_parent.add_child(mob)
	await process_frame

	_assert(mob.get_archetype() == EnemyVisual.Archetype.MOB, "VIS-09: defaults to MOB")
	_assert(is_equal_approx(mob.display_height, EnemyVisual.DEFAULT_MOB_HEIGHT), "VIS-09: default MOB height")
	_assert(not mob.uses_artist_textures(), "VIS-09: fallback silhouette active without texture")
	_assert(is_zero_approx(mob.global_rotation), "VIS-09: keep_upright neutralizes parent rotation")

	_assert(mob.use_minimal_target_marker, "UI-CLEANUP-01: EnemyVisual defaults to minimal placeholder target marker")
	mob.set_targeted(true)
	_assert(mob.is_targeted(), "VIS-09: set_targeted(true) works")
	mob.set_facing_left(true)
	_assert(mob.is_facing_left(), "VIS-09: set_facing_left(true) works")

	mob.play_telegraph(0.08)
	_assert(mob.get_visual_state() == EnemyVisual.VisualState.TELEGRAPH, "VIS-09: telegraph state active")
	await create_timer(0.14).timeout
	_assert(mob.get_visual_state() == EnemyVisual.VisualState.IDLE, "VIS-09: telegraph returns to IDLE")

	mob.play_attack_lunge(0.08)
	_assert(mob.get_visual_state() == EnemyVisual.VisualState.ATTACK, "VIS-09: attack lunge state active")
	await create_timer(0.14).timeout
	_assert(mob.get_visual_state() == EnemyVisual.VisualState.IDLE, "VIS-09: attack lunge returns to IDLE")

	var boss: EnemyVisual = EnemyVisual.new()
	boss.set_archetype(EnemyVisual.Archetype.BOSS)
	root.add_child(boss)
	await process_frame
	_assert(boss.get_archetype() == EnemyVisual.Archetype.BOSS, "VIS-09: BOSS archetype set")
	_assert(is_equal_approx(boss.display_height, EnemyVisual.DEFAULT_BOSS_HEIGHT), "VIS-09: default BOSS height")
	boss.set_hp_display(450, 450)
	boss.set_targeted(true)
	boss.play_boss_defeat_effect(0.20)
	_assert(boss.get_visual_state() == EnemyVisual.VisualState.DEFEATED
		and not boss.is_targeted()
		and not boss.get_hp_bar_node().visible,
		"QA-09: play_boss_defeat_effect clears lock-on and overhead HP bar immediately")
	await create_timer(0.26).timeout
	await process_frame
	_assert(boss.get_visual_target().modulate.a <= 0.05,
		"QA-09: play_boss_defeat_effect smoothly fades boss visual to transparent")
	boss.reset_visual()

	# Verify confirmed ASSET-09 preset role/scale defaults (ROBOT & STRAWBERRY = normal enemy, SUITED = final boss)
	var robot_default: EnemyVisual = EnemyVisual.new()
	robot_default.set_enemy_preset(EnemyVisual.EnemyPreset.ROBOT)
	var berry_default: EnemyVisual = EnemyVisual.new()
	berry_default.set_enemy_preset(EnemyVisual.EnemyPreset.STRAWBERRY)
	var suited_default: EnemyVisual = EnemyVisual.new()
	suited_default.set_enemy_preset(EnemyVisual.EnemyPreset.SUITED)
	root.add_child(robot_default)
	root.add_child(berry_default)
	root.add_child(suited_default)
	await process_frame
	_assert(robot_default.get_archetype() == EnemyVisual.Archetype.MOB and is_equal_approx(robot_default.display_height, EnemyVisual.DEFAULT_MOB_HEIGHT), "ASSET-09: ROBOT defaults to normal enemy scale")
	_assert(berry_default.get_archetype() == EnemyVisual.Archetype.MOB and is_equal_approx(berry_default.display_height, EnemyVisual.DEFAULT_MOB_HEIGHT), "ASSET-09: STRAWBERRY defaults to normal enemy scale")
	_assert(suited_default.get_archetype() == EnemyVisual.Archetype.BOSS and is_equal_approx(suited_default.display_height, EnemyVisual.DEFAULT_BOSS_HEIGHT), "ASSET-09: SUITED defaults to final boss scale")
	_assert(suited_default.display_height > robot_default.display_height, "ASSET-09: SUITED boss scale exceeds normal enemy scale")
	robot_default.queue_free()
	berry_default.queue_free()
	suited_default.queue_free()
	await process_frame

	# Verify all 3 imported artist enemy presets (12 normalized 256x256 sprites) with custom height override
	var preset_checks: Array[int] = [
		EnemyVisual.EnemyPreset.ROBOT,
		EnemyVisual.EnemyPreset.STRAWBERRY,
		EnemyVisual.EnemyPreset.SUITED,
	]
	for preset_val: int in preset_checks:
		var ev: EnemyVisual = EnemyVisual.new()
		ev.display_height = 104.0
		ev.set_enemy_preset(preset_val as EnemyVisual.EnemyPreset)
		root.add_child(ev)
		await process_frame
		_assert(ev.uses_artist_textures() and ev.get_sprite().visible, "ASSET-08: preset %d renders artist sprite" % preset_val)
		_assert(ev.get_sprite().texture == ev.idle_texture and ev.idle_texture != null, "ASSET-08: preset %d defaults to pose_1" % preset_val)
		_assert(ev.idle_texture.get_size() == Vector2(256.0, 256.0), "ASSET-08: preset %d normalized 256x256" % preset_val)
		ev.set_pose_slot(EnemyVisual.PoseSlot.POSE_2)
		_assert(ev.get_sprite().texture == ev.pose_2_texture and ev.pose_2_texture != null, "ASSET-08: preset %d switches to pose_2" % preset_val)
		ev.play_pose_2(0.06)
		await create_timer(0.10).timeout
		_assert(ev.get_pose_slot() == EnemyVisual.PoseSlot.POSE_1, "ASSET-08: preset %d play_pose_2 returns to pose_1" % preset_val)
		ev.set_silhouette_enabled(true, true)
		_assert(ev.is_silhouette_enabled() and ev.get_sprite().texture == ev.silhouette_1_texture, "ASSET-08: preset %d silhouette_1 active" % preset_val)
		ev.play_silhouette_pulse(0.08, true)
		await create_timer(0.14).timeout
		_assert(not ev.is_silhouette_enabled() and ev.get_sprite().texture == ev.idle_texture, "ASSET-08: preset %d silhouette pulse restores pose_1" % preset_val)
		ev.queue_free()
	await process_frame

	var enemy_paths: Array[String] = [
		"res://assets/sprites/enemies/robot_pose_1.png",
		"res://assets/sprites/enemies/robot_pose_2.png",
		"res://assets/sprites/enemies/robot_silhouette_1.png",
		"res://assets/sprites/enemies/robot_silhouette_2.png",
		"res://assets/sprites/enemies/strawberry_pose_1.png",
		"res://assets/sprites/enemies/strawberry_pose_2.png",
		"res://assets/sprites/enemies/strawberry_silhouette_1.png",
		"res://assets/sprites/enemies/strawberry_silhouette_2.png",
		"res://assets/sprites/enemies/suited_pose_1.png",
		"res://assets/sprites/enemies/suited_pose_2.png",
		"res://assets/sprites/enemies/suited_silhouette_1.png",
		"res://assets/sprites/enemies/suited_silhouette_2.png",
	]
	for e_path: String in enemy_paths:
		var e_uid: int = ResourceLoader.get_resource_uid(e_path)
		_assert(e_uid != ResourceUID.INVALID_ID and ResourceUID.get_id_path(e_uid) == e_path, "ASSET-08: UID valid for %s" % e_path)

	var extra_paths: Array[String] = [
		"res://assets/sprites/player/player_attack_horizontal.png",
		"res://assets/sprites/player/player_attack_lightning.png",
		"res://assets/sprites/player/player_pose_vertical_clean.png",
		"res://assets/sprites/player/player_pose_horizontal_clean.png",
		"res://assets/sprites/player/player_pose_lightning_clean.png",
		"res://assets/sprites/player/player_pose_joy_clean.png",
		"res://assets/sprites/mascot/mascot_canvas_pad.png",
	]
	for p_path: String in extra_paths:
		var p_uid: int = ResourceLoader.get_resource_uid(p_path)
		_assert(p_uid != ResourceUID.INVALID_ID and ResourceUID.get_id_path(p_uid) == p_path, "ASSET-08: UID valid for %s" % p_path)

	var pv: PlayerVisual = PlayerVisual.new()
	root.add_child(pv)
	await process_frame
	pv.play_spell_pose(&"horizontal", 0.06)
	_assert(pv.get_current_pose() == PlayerVisual.Pose.ATTACK_HORIZONTAL and pv.get_sprite().texture == pv.horizontal_attack_texture, "ASSET-08: PlayerVisual horizontal spell pose")
	pv.play_spell_pose(&"lightning", 0.06)
	_assert(pv.get_current_pose() == PlayerVisual.Pose.ATTACK_LIGHTNING and pv.get_sprite().texture == pv.lightning_attack_texture, "ASSET-08: PlayerVisual lightning spell pose")
	pv.play_spell_pose(&"love", 0.06)
	_assert(pv.get_current_pose() == PlayerVisual.Pose.HEAL_JOY
		and pv.get_sprite().texture == pv.heal_joy_texture
		and pv.heal_joy_texture.resource_path.ends_with("player_ult_ready.png"),
		"QA-22: PlayerVisual love heal pose uses Quinta's original colorful-heart Felice sprite")
	await create_timer(0.10).timeout
	_assert(pv.get_current_pose() == PlayerVisual.Pose.IDLE, "ASSET-08: PlayerVisual returns cleanly to IDLE")
	pv.queue_free()
	await process_frame

	var test_tex: Texture2D = ResourceLoader.load("res://assets/sprites/mascot/mascot_idle.png") as Texture2D
	boss.idle_texture = test_tex
	_assert(boss.uses_artist_textures() and boss.get_sprite().visible, "VIS-09: artist texture drop-in activates sprite")

	boss.play_defeat_effect(0.06)
	await create_timer(0.10).timeout
	_assert(boss.get_visual_state() == EnemyVisual.VisualState.DEFEATED and is_instance_valid(boss), "VIS-09: defeat visual does not free node")
	boss.reset_visual()
	_assert(boss.get_visual_state() == EnemyVisual.VisualState.IDLE, "VIS-09: reset_visual restores IDLE")

	boss.queue_free()
	rotating_parent.queue_free()
	await process_frame


func _test_vis10_spell_feedback() -> void:
	var fb: CombatFeedback = CombatFeedback.new()
	fb.slash_duration = 0.08
	fb.lightning_duration = 0.08
	fb.heal_pulse_duration = 0.08
	fb.max_active_bursts = 6
	root.add_child(fb)

	fb.play_horizontal_slash(Vector2(200.0, 200.0))
	fb.play_vertical_slash(Vector2(260.0, 200.0))
	fb.play_lightning_strike(Vector2(320.0, 200.0))
	fb.play_heal_pulse(Vector2(380.0, 200.0))
	fb.play_enemy_telegraph(Vector2(440.0, 200.0), 48.0, 0.08)
	_assert(fb.get_active_effect_count() == 5, "VIS-10: all 5 spell visual types spawn cleanly")

	await create_timer(0.16).timeout
	await process_frame
	_assert(fb.get_active_effect_count() == 0, "VIS-10: spell visuals auto-free on completion")

	for idx: int in range(10):
		fb.play_spell_effect(&"horizontal" if idx % 2 == 0 else &"lightning", Vector2(300.0, 300.0))
	_assert(fb.get_active_effect_count() <= 6, "VIS-10: spell visuals respect max_active_bursts cap")

	fb.clear_all_effects()
	await process_frame
	_assert(fb.get_active_effect_count() == 0, "VIS-10: clear_all_effects removes active spell visuals")

	fb.play_spell_effect(&"vertical", Vector2(200.0, 200.0))
	fb.play_spell_effect(&"love", Vector2(240.0, 200.0))
	fb.play_spell_effect(&"fallback_unknown", Vector2(280.0, 200.0))
	_assert(fb.get_active_effect_count() == 3, "VIS-10: play_spell_effect handles known and unknown patterns")
	fb.clear_all_effects()

	fb.queue_free()
	await process_frame


func _test_vis11_controls_guide() -> void:
	var hud_scene: PackedScene = ResourceLoader.load("res://src/ui/hud/gameplay_hud.tscn") as PackedScene
	var hud: CanvasLayer = hud_scene.instantiate() as CanvasLayer
	var pause_menu: PauseMenu = PauseMenu.new()
	var guide: ControlsGuide = ControlsGuide.new()

	root.add_child(hud)
	root.add_child(pause_menu)
	root.add_child(guide)
	await process_frame
	await process_frame

	_assert(guide.layer == 12, "VIS-11: ControlsGuide renders on layer 12")
	_assert(guide.find_child("Diagram_horizontal", true, false) != null
		and guide.find_child("Diagram_vertical", true, false) != null
		and guide.find_child("Diagram_lightning", true, false) != null
		and guide.find_child("Diagram_love", true, false) != null,
		"FINAL-PRESENTATION-01: ControlsGuide integrates all 4 Quinta spell diagrams")
	var toggle_btn: TextureButton = guide.get_toggle_button()
	_assert(toggle_btn != null and toggle_btn.mouse_filter == Control.MOUSE_FILTER_STOP and toggle_btn.focus_mode == Control.FOCUS_NONE,
		"FINAL-PRESENTATION-01: MovesetButton uses MOUSE_FILTER_STOP and FOCUS_NONE")
	_assert(_assert_all_mouse_ignore(guide.find_child("ExpandedGuidePanel", true, false)),
		"VIS-11: all non-interactive Moveset banner controls use MOUSE_FILTER_IGNORE")
	_assert(guide.is_expanded(), "VIS-11: guide starts expanded by default")

	var g_rect: Rect2 = guide.get_guide_rect()
	_assert(g_rect.size.x >= 460.0 and g_rect.size.y >= 100.0, "VIS-11: expanded Moveset banner has readable bounds")

	var target_node: Node = hud.find_child("TargetPanel", true, false)
	if target_node is Control:
		_assert(not bool(hud.get(&"show_target_panel")) and not (target_node as Control).visible,
			"QA-18: Redundant upper-right TargetPanel is hidden by default")
		_assert(not bool(hud.get(&"style_target_panel")) and not (target_node as Control).has_theme_stylebox_override(&"panel"),
			"UI-CLEANUP-01: TargetPanel omits AI-designed card StyleBoxFlat by default")
	var hp_meta_node: CanvasItem = hud.find_child("HpMetaRow", true, false) as CanvasItem
	_assert(hp_meta_node == null or not hp_meta_node.visible, "FINAL-PRESENTATION-01: Stage HUD hides redundant player HP bar and numeric label")
	_assert(not bool(hud.get(&"show_ult_ready_glow")), "UI-CLEANUP-01: UltReadyGlow decorative gradient disabled by default")
	hud.call(&"set_ult_display", 100, 100)
	var ult_glow: CanvasItem = hud.find_child("UltReadyGlow", true, false) as CanvasItem
	var ult_icon: CanvasItem = hud.find_child("UltReadyIcon", true, false) as CanvasItem
	_assert(ult_glow != null and not ult_glow.visible and ult_icon != null and ult_icon.visible, "UI-CLEANUP-01: Full Ult shows Akbar Lightning emblem without decorative radial glow")

	var pause_btn: Control = pause_menu.get_pause_button()
	if pause_btn != null:
		_assert(not g_rect.intersects(pause_btn.get_global_rect()), "VIS-11: no overlap with PauseButton")
		_assert(not toggle_btn.get_global_rect().intersects(pause_btn.get_global_rect()), "FINAL-PRESENTATION-01: MovesetButton sits cleanly beside PauseButton")

	# Top-left HP hearts occupy x ~= 58..428, y ~= 52..114 on 1280x720
	_assert(g_rect.position.x > 460.0, "VIS-11: top Moveset banner stays cleanly right of top-left HP hearts")
	# Bottom-center artist Ult Gauge occupies y ~= 550..684
	_assert(g_rect.end.y < 320.0, "VIS-11: top Moveset banner stays cleanly above bottom-center Ultimate gauge")

	guide.highlight_pattern(&"lightning", 0.08)
	guide.toggle_expanded()
	await process_frame
	_assert(not guide.is_expanded() and guide.get_guide_rect().size.x < g_rect.size.x, "VIS-11: toggle_expanded collapses cleanly to MovesetButton")

	guide.set_guide_visible(false)
	_assert(not guide.is_guide_visible() and guide.get_guide_rect() == Rect2(), "VIS-11: set_guide_visible(false) hides guide")

	# BATCH-GUIDE: Verify Quinta's 4 imported transparent spell diagrams and untouched gesture contracts.
	var diagram_paths: Array[String] = [
		"res://assets/sprites/ui/spells/spell_diagram_horizontal.png",
		"res://assets/sprites/ui/spells/spell_diagram_vertical.png",
		"res://assets/sprites/ui/spells/spell_diagram_lightning.png",
		"res://assets/sprites/ui/spells/spell_diagram_heart.png",
	]
	for diag_path: String in diagram_paths:
		var diag_tex: Texture2D = ResourceLoader.load(diag_path) as Texture2D
		var diag_img: Image = diag_tex.get_image() if diag_tex != null else null
		_assert(diag_tex != null and diag_tex.get_size().is_equal_approx(Vector2(256.0, 256.0))
			and diag_img != null and is_zero_approx(diag_img.get_pixel(0, 0).a),
			"BATCH-GUIDE: Imported spell diagram is 256x256 transparent RGBA: %s" % diag_path.get_file())

	var recognizer: PatternRecognizer = PatternRecognizer.new()
	_assert(recognizer.recognize(PackedVector2Array([Vector2(20, 128), Vector2(236, 128)])) == &"horizontal"
		and recognizer.recognize(PackedVector2Array([Vector2(236, 128), Vector2(20, 128)])) == &"horizontal",
		"BATCH-GUIDE: Horizontal diagram stroke recognized in either direction")
	_assert(recognizer.recognize(PackedVector2Array([Vector2(128, 20), Vector2(128, 236)])) == &"vertical"
		and recognizer.recognize(PackedVector2Array([Vector2(128, 236), Vector2(128, 20)])) == &"vertical",
		"BATCH-GUIDE: Vertical diagram stroke recognized in either direction")
	var lightning_top: PackedVector2Array = PackedVector2Array([
		Vector2(170, 20), Vector2(74, 118), Vector2(190, 118), Vector2(82, 236),
	])
	var lightning_bottom: PackedVector2Array = PackedVector2Array([
		Vector2(82, 236), Vector2(190, 118), Vector2(74, 118), Vector2(170, 20),
	])
	_assert(recognizer.recognize(lightning_top) == &"lightning"
		and recognizer.recognize(lightning_bottom) == &"lightning",
		"BATCH-GUIDE: Lightning 3-segment diagram stroke recognized from either start")
	var heart_bottom_start: PackedVector2Array = PackedVector2Array([
		Vector2(114, 212), Vector2(52, 160), Vector2(26, 106), Vector2(36, 62),
		Vector2(76, 44), Vector2(112, 66), Vector2(128, 96), Vector2(144, 66),
		Vector2(180, 44), Vector2(220, 62), Vector2(230, 106), Vector2(204, 160),
		Vector2(142, 212),
	])
	_assert(recognizer.recognize(heart_bottom_start) == &"love",
		"BATCH-GUIDE: Heart diagram outline with inward top notch recognized as love")

	guide.queue_free()
	pause_menu.queue_free()
	hud.queue_free()
	await process_frame


func _test_vis12_outcome_screen() -> void:
	# ASSET-12: Verify updated Main Menu (29:52) MascotArt & refreshed coordinates.
	var menu_scene: PackedScene = ResourceLoader.load("res://src/ui/menus/main_menu.tscn") as PackedScene
	_assert(menu_scene != null, "ASSET-12: main_menu.tscn loads")
	if menu_scene != null:
		var menu: MainMenu = menu_scene.instantiate() as MainMenu
		root.add_child(menu)
		await process_frame
		var mascot_rect: TextureRect = menu.find_child("MascotArt", true, false) as TextureRect
		_assert(mascot_rect != null and mascot_rect.texture != null and mascot_rect.texture.resource_path == "res://assets/sprites/mascot/mascot_idle.png", "ASSET-12: MainMenu MascotArt reuses mascot_idle.png")
		if mascot_rect != null:
			var r: Rect2 = mascot_rect.get_global_rect()
			_assert(is_equal_approx(r.position.x, 338.0) and is_equal_approx(r.position.y, 66.0) and is_equal_approx(r.size.x, 218.0) and is_equal_approx(r.size.y, 218.0), "ASSET-12: MainMenu MascotArt matches 1280x720 rect (338,66,218x218)")
		menu.queue_free()
		await process_frame

	# ASSET-12 / ASSET-13: Verify official fonts, licenses, Victory portraits, and Quinta's original easel.
	for asset_path: String in [
		"res://assets/fonts/PermanentMarker-Regular.ttf",
		"res://assets/fonts/PermanentMarker-LICENSE.txt",
		"res://assets/fonts/Kavoon-Regular.ttf",
		"res://assets/fonts/Kavoon-OFL.txt",
		"res://assets/sprites/ui/outcome_player_victory.png",
		"res://assets/sprites/ui/outcome_mascot_victory.png",
		"res://assets/sprites/ui/outcome_easel.png",
		"res://assets/sprites/player/player_idle.png",
	]:
		_assert(FileAccess.file_exists(asset_path), "ASSET-12/13: exists %s" % asset_path)
	var easel_uid: int = ResourceLoader.get_resource_uid("res://assets/sprites/ui/outcome_easel.png")
	_assert(easel_uid != ResourceUID.INVALID_ID and ResourceUID.get_id_path(easel_uid) == "res://assets/sprites/ui/outcome_easel.png", "ASSET-13: outcome_easel.png UID valid")
	var easel_tex_loaded: Texture2D = ResourceLoader.load("res://assets/sprites/ui/outcome_easel.png") as Texture2D
	_assert(easel_tex_loaded != null and easel_tex_loaded.get_size() == Vector2(768.0, 1436.0), "ASSET-13: outcome_easel.png preserves trimmed proportional 768x1436 size")
	_assert(not FileAccess.file_exists("res://assets/sprites/ui/outcome_player_defeat_fallback.png"), "ASSET-12 Amendment: Removed temporary frowning Defeat fallback sprite")

	var scene: PackedScene = ResourceLoader.load("res://src/ui/menus/outcome_screen.tscn") as PackedScene
	_assert(scene != null, "VIS-12: outcome_screen.tscn loads")
	if scene == null:
		return

	var screen: OutcomeScreen = scene.instantiate() as OutcomeScreen
	screen.set_outcome(true)
	root.add_child(screen)
	await process_frame

	var backdrop: TextureRect = screen.find_child("ArtistBackdrop", true, false) as TextureRect
	var emblem: TextureRect = screen.find_child("OutcomeEmblem", true, false) as TextureRect
	var title_lbl: Label = screen.find_child("OutcomeTitleLabel", true, false) as Label
	var next_btn: Button = screen.find_child("NextStageButton", true, false) as Button
	var restart_btn: Button = screen.find_child("RestartButton", true, false) as Button
	var menu_btn: Button = screen.find_child("MainMenuButton", true, false) as Button
	var arc_layer: Control = screen.find_child("VictoryArcLayer", true, false) as Control
	var hero_actor: TextureRect = screen.find_child("OutcomeHeroActor", true, false) as TextureRect
	var mascot_actor: TextureRect = screen.find_child("OutcomeMascotActor", true, false) as TextureRect
	var content_panel: PanelContainer = screen.find_child("ContentPanel", true, false) as PanelContainer

	var easel_layer_main: Control = screen.find_child("EaselLayer", true, false) as Control
	var easel_rect_main: TextureRect = screen.find_child("OutcomeEaselTexture", true, false) as TextureRect
	var highlight_rect_main: TextureRect = screen.find_child("OutcomeButtonHighlight", true, false) as TextureRect

	_assert(not screen.apply_placeholder_theme, "UI-CLEANUP-01: OutcomeScreen disables AI-designed placeholder theme by default")
	_assert(screen.outcome_panel_texture != null and screen.outcome_panel_texture.resource_path == "res://assets/sprites/ui/outcome_easel.png", "ASSET-13: OutcomeScreen assigns Quinta's original outcome_easel.png by default")
	_assert(easel_layer_main != null and easel_layer_main.visible and easel_rect_main != null and easel_rect_main.texture == screen.outcome_panel_texture, "ASSET-13: EaselLayer renders Quinta's easel on Victory")
	_assert(content_panel != null and content_panel.get_theme_stylebox(&"panel") is StyleBoxEmpty, "ASSET-13: OutcomeScreen uses frameless StyleBoxEmpty over Quinta's painted canvas")
	_assert(restart_btn.get_theme_stylebox(&"normal") is StyleBoxEmpty and menu_btn.get_theme_stylebox(&"normal") is StyleBoxEmpty, "ASSET-13: Outcome buttons render frameless Kavoon text over painted canvas")
	_assert(next_btn != null and not next_btn.visible and next_btn.focus_mode == Control.FOCUS_NONE, "ASSET-12: NextStageButton stays hidden and non-focusable in 1-stage MVP")
	_assert(restart_btn.text == "Restart" and menu_btn.text == "Main Menu", "ASSET-12: Outcome buttons read Restart and Main Menu")
	_assert(backdrop != null and backdrop.visible and backdrop.texture != null, "VIS-12: artist daytime backdrop visible")
	_assert(emblem != null and not emblem.visible, "ASSET-13: Legacy temporary emblem hidden while artist easel is active")
	_assert(title_lbl != null and title_lbl.text == "Victory", "VIS-12: victory title preserved")
	_assert(screen.is_intro_playing(), "ASSET-12: Victory storyboard intro plays on enter")
	_assert(highlight_rect_main != null and not highlight_rect_main.visible, "MOTION-FIX-01 MT-05: Brush highlight hidden during Victory intro animation")
	_assert(is_equal_approx(screen.get_victory_intro_duration(), 6.30), "ASSET-12 Amendment: Standalone Victory default timing preserved (6.30s active)")
	_assert(is_equal_approx(screen.get_victory_celebration_duration(), 4.00) and is_equal_approx(screen.get_victory_post_ending_duration(), 2.30), "MOTION-FIX-01 Option B: Victory splits into 4.00s celebration + 2.30s post-ending")
	_assert(is_equal_approx(screen.victory_hold_duration, 3.00) and is_equal_approx(screen.victory_panel_rise_duration, 1.30), "ASSET-12 Amendment: Victory celebration hold (3.00s) and rise (1.30s) match reference")
	_assert(is_equal_approx(screen.get_defeat_intro_duration(), 3.20), "ASSET-12 Amendment: Defeat default timing matches Akbar preview (3.20s active)")
	_assert(is_equal_approx(screen.defeat_collapse_duration + screen.defeat_hold_duration, 1.90) and is_equal_approx(screen.defeat_settle_duration, 1.30), "ASSET-12 Amendment: Defeat collapse (1.90s) and settle (1.30s) match reference")
	_assert(arc_layer != null and arc_layer.get_child_count() == 8, "ASSET-12: VictoryArcLayer spawns all 8 V-I-C-T-O-R-Y-! bounce letters")
	_assert(hero_actor != null and hero_actor.texture == screen.victory_player_texture, "ASSET-12: Victory uses Quinta joyful expression (105:26)")
	_assert(mascot_actor != null and mascot_actor.texture == screen.victory_mascot_texture, "ASSET-12: Victory uses Quinta laughing mascot (56:8)")

	# Verify Escape skips without leaking into Restart or Main Menu navigation.
	var counts: Dictionary = {"restart": 0, "menu": 0}
	screen.restart_requested.connect(func() -> void: counts["restart"] = int(counts["restart"]) + 1)
	screen.main_menu_requested.connect(func() -> void: counts["menu"] = int(counts["menu"]) + 1)
	var skip_key: InputEventKey = InputEventKey.new()
	skip_key.keycode = KEY_ESCAPE
	skip_key.pressed = true
	root.push_input(skip_key)
	await process_frame
	_assert(not screen.is_intro_playing(), "ASSET-12: Escape skips Victory intro cleanly to resting state")
	_assert(int(counts["restart"]) == 0 and int(counts["menu"]) == 0, "ASSET-12: Skip input does not leak into navigation")
	_assert(restart_btn.has_focus() and restart_btn.mouse_filter == Control.MOUSE_FILTER_STOP, "ASSET-12: RestartButton focused and clickable after skip")
	await process_frame
	_assert(highlight_rect_main != null and highlight_rect_main.visible, "ASSET-13: Brush highlight visible behind focused RestartButton on Victory easel")
	var restart_center_y: float = restart_btn.get_global_rect().get_center().y
	var hl_center_y_restart: float = highlight_rect_main.position.y + highlight_rect_main.size.y * 0.5 if highlight_rect_main != null else -999.0
	_assert(absf(hl_center_y_restart - restart_center_y) < 4.0, "MOTION-FIX-01 MT-05: Brush highlight aligns immediately behind RestartButton after reveal")
	var hl_y_restart: float = highlight_rect_main.position.y if highlight_rect_main != null else 0.0
	menu_btn.grab_focus()
	await create_timer(0.16).timeout
	_assert(highlight_rect_main != null and highlight_rect_main.position.y > hl_y_restart, "ASSET-13: Brush highlight glides down to focused MainMenuButton")
	restart_btn.grab_focus()
	await process_frame

	# Verify duplicate navigation guard prevents double Restart / conflicting Main Menu emissions.
	restart_btn.pressed.emit()
	restart_btn.pressed.emit()
	menu_btn.pressed.emit()
	_assert(int(counts["restart"]) == 1 and int(counts["menu"]) == 0, "ASSET-12: Duplicate/conflicting navigation prevented once triggered")

	# Verify repeated set_outcome(false) resets navigation and only Escape skips.
	screen.set_outcome(false)
	await process_frame
	_assert(screen.is_intro_playing(), "ASSET-12: Repeated set_outcome(false) restarts Defeat storyboard")
	_assert(highlight_rect_main != null and not highlight_rect_main.visible, "MOTION-FIX-01 MT-05: Brush highlight hidden during Defeat intro animation")
	_assert(easel_layer_main != null and easel_layer_main.visible and easel_rect_main != null and easel_rect_main.texture == screen.outcome_panel_texture, "ASSET-13: EaselLayer uses Quinta's easel on Defeat as well")
	_assert(title_lbl != null and title_lbl.text == "Defeat", "ASSET-13: Final artist Defeat label displays 'Defeat'")
	_assert(hero_actor != null and hero_actor.texture == screen.defeat_player_texture and screen.defeat_player_texture.resource_path == "res://assets/sprites/player/player_idle.png", "ASSET-12 Amendment: Defeat reuses existing player_idle.png per Quinta direction")
	_assert(screen.defeat_flicker_enabled and screen.defeat_flicker_pulse_duration >= 0.34 and screen.defeat_flicker_min_alpha >= 0.15, "ASSET-12 Amendment: Defeat MC flicker uses gentle configurable non-strobe defaults")
	await create_timer(0.18).timeout
	_assert(hero_actor != null and hero_actor.modulate.a < 0.99, "ASSET-12 Amendment: Defeat MC opacity flickers smoothly during collapse")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(640.0, 360.0)
	root.push_input(click)
	click.pressed = false
	root.push_input(click)
	_assert(screen.is_intro_playing() and int(counts["menu"]) == 0, "Left-click cannot skip or navigate during Defeat")
	root.push_input(skip_key)
	await process_frame
	_assert(not screen.is_intro_playing() and int(counts["menu"]) == 0, "Escape skips Defeat without accidental navigation")
	_assert(hero_actor != null and is_equal_approx(hero_actor.modulate.a, 1.0), "ASSET-12 Amendment: Skipping mid-flicker restores MC opacity to 1.0")
	_assert(restart_btn.mouse_filter == Control.MOUSE_FILTER_STOP and menu_btn.mouse_filter == Control.MOUSE_FILTER_STOP, "ASSET-12: Both action buttons clickable after Defeat skip")
	menu_btn.pressed.emit()
	menu_btn.pressed.emit()
	_assert(int(counts["menu"]) == 1, "ASSET-12: Main Menu emits exactly once after repeated outcome init")

	screen.queue_free()
	await process_frame

	# ASSET-12 Amendment: Verify editable animation timing exports drive natural completion for Victory & Defeat.
	var timed_screen: OutcomeScreen = scene.instantiate() as OutcomeScreen
	timed_screen.victory_zoom_duration = 0.06
	timed_screen.victory_letter_delay = 0.0
	timed_screen.victory_letter_stagger = 0.005
	timed_screen.victory_letter_bounce_duration = 0.03
	timed_screen.victory_hold_duration = 0.04
	timed_screen.victory_exit_duration = 0.05
	timed_screen.victory_panel_rise_duration = 0.05
	timed_screen.defeat_collapse_duration = 0.06
	timed_screen.defeat_hold_duration = 0.02
	timed_screen.defeat_settle_duration = 0.06
	timed_screen.defeat_vignette_duration = 0.03
	_assert(is_equal_approx(timed_screen.get_victory_intro_duration(), 0.205), "ASSET-12 Amendment: Victory timing exports remain editable")
	_assert(is_equal_approx(timed_screen.get_defeat_intro_duration(), 0.14), "ASSET-12 Amendment: Defeat timing exports remain editable")
	timed_screen.set_outcome(true)
	root.add_child(timed_screen)
	await process_frame
	_assert(timed_screen.is_intro_playing(), "ASSET-12 Amendment: Timed Victory intro active on start")
	await create_timer(0.32).timeout
	_assert(not timed_screen.is_intro_playing(), "ASSET-12 Amendment: Timed Victory intro finishes naturally to resting state")
	timed_screen.set_outcome(false)
	await process_frame
	_assert(timed_screen.is_intro_playing(), "ASSET-12 Amendment: Timed Defeat intro active on start")
	var timed_hero: TextureRect = timed_screen.find_child("OutcomeHeroActor", true, false) as TextureRect
	await create_timer(0.03).timeout
	# Verify reset mid-flicker restores full opacity cleanly before testing natural completion.
	timed_screen.set_outcome(true)
	await process_frame
	_assert(timed_hero != null and is_equal_approx(timed_hero.modulate.a, 1.0), "ASSET-12 Amendment: Resetting mid-flicker restores MC opacity to 1.0")
	timed_screen.set_outcome(false)
	await process_frame
	await create_timer(0.24).timeout
	_assert(not timed_screen.is_intro_playing(), "ASSET-12 Amendment: Timed Defeat intro finishes naturally to resting state")
	_assert(timed_hero != null and is_equal_approx(timed_hero.modulate.a, 1.0), "ASSET-12 Amendment: Completing Defeat intro restores MC opacity to 1.0")
	var defeat_vig: ColorRect = timed_screen.find_child("DefeatVignette", true, false) as ColorRect
	_assert(defeat_vig != null and defeat_vig.visible, "ASSET-12 Amendment: Defeat vignette active at resting state")

	# ASSET-12 Amendment: Verify replaceable outcome_panel_texture slot + configurable layout/transforms.
	var custom_tex: Texture2D = ResourceLoader.load("res://assets/sprites/backgrounds/daytime_bg.png") as Texture2D
	timed_screen.outcome_panel_texture = custom_tex
	timed_screen.outcome_panel_rect_victory = Rect2(400.0, 20.0, 1120.0, 1000.0)
	timed_screen.outcome_content_offset = Vector2(12.0, -18.0)
	timed_screen.outcome_title_offset = Vector2(0.0, 16.0)
	timed_screen.outcome_button_group_offset = Vector2(0.0, 24.0)
	timed_screen.panel_resting_offset = Vector2(8.0, -6.0)
	timed_screen.panel_resting_scale = 0.95
	timed_screen.apply_panel_layout()
	var easel_layer: Control = timed_screen.find_child("EaselLayer", true, false) as Control
	var easel_tex_rect: TextureRect = timed_screen.find_child("OutcomeEaselTexture", true, false) as TextureRect
	var panel_stage: Control = timed_screen.find_child("PanelStage", true, false) as Control
	var title_offset: MarginContainer = timed_screen.find_child("OutcomeTitleOffset", true, false) as MarginContainer
	var btn_offset: MarginContainer = timed_screen.find_child("OutcomeButtonGroupOffset", true, false) as MarginContainer
	_assert(easel_layer != null and easel_layer.visible and easel_tex_rect != null and easel_tex_rect.texture == custom_tex, "ASSET-12 Amendment: Replaceable outcome_panel_texture slot activates cleanly")
	_assert(panel_stage != null and panel_stage.position == Vector2(8.0, -6.0) and panel_stage.scale.is_equal_approx(Vector2(0.95, 0.95)), "ASSET-12 Amendment: Outcome panel resting transforms remain configurable")
	_assert(title_offset != null and title_offset.get_theme_constant(&"margin_top") == 16 and btn_offset != null and btn_offset.get_theme_constant(&"margin_top") == 24, "ASSET-12 Amendment: Title and button positioning remain configurable for final art")
	# Verify clearing outcome_panel_texture to null cleanly restores native dev fallback panel.
	timed_screen.outcome_panel_texture = null
	timed_screen.apply_panel_layout()
	_assert(easel_layer != null and not easel_layer.visible, "ASSET-13: Clearing outcome_panel_texture cleanly restores native fallback panel")

	timed_screen.queue_free()
	await process_frame

	# MOTION-FIX-01 Option B: Verify split narrative Victory lifecycle, MT-01..MT-05, and idempotent unblock.
	var split_screen: OutcomeScreen = scene.instantiate() as OutcomeScreen
	split_screen.victory_zoom_duration = 0.05
	split_screen.victory_letter_delay = 0.0
	split_screen.victory_letter_stagger = 0.005
	split_screen.victory_letter_bounce_duration = 0.03
	split_screen.victory_hold_duration = 0.05
	split_screen.victory_exit_duration = 0.06
	split_screen.victory_panel_rise_duration = 0.06
	split_screen.set_outcome(true)
	split_screen.set_navigation_blocked(true)
	var split_counts: Dictionary = {"intro": 0}
	split_screen.intro_completed.connect(func() -> void: split_counts["intro"] = int(split_counts["intro"]) + 1)
	root.add_child(split_screen)
	await process_frame
	var split_panel: Control = split_screen.find_child("PanelStage", true, false) as Control
	var split_hero: TextureRect = split_screen.find_child("OutcomeHeroActor", true, false) as TextureRect
	var split_mascot: TextureRect = split_screen.find_child("OutcomeMascotActor", true, false) as TextureRect
	var split_hl: TextureRect = split_screen.find_child("OutcomeButtonHighlight", true, false) as TextureRect
	_assert(split_screen.is_intro_playing() and split_panel != null and not split_panel.visible
		and split_hl != null and not split_hl.visible,
		"MOTION-FIX-01 MT-01/MT-05: Split Victory hides easel and highlight during celebration")
	await create_timer(0.18).timeout
	_assert(not split_screen.is_intro_playing() and int(split_counts["intro"]) == 1
		and not split_screen.is_post_ending_playing() and not split_screen.is_navigation_ready(),
		"MOTION-FIX-01 Option B: Beats 1-2 complete and emit intro_completed once while holding for Ending")
	_assert(split_hero != null and split_hero.is_visible_in_tree()
		and split_mascot != null and split_mascot.is_visible_in_tree()
		and split_panel != null and not split_panel.visible,
		"MOTION-FIX-01 MT-01/MT-03: Felice and Kuroneko remain visible with easel hidden during Ending hold")
	split_screen.set_navigation_blocked(false)
	await process_frame
	_assert(split_screen.is_post_ending_playing() and not split_screen.is_navigation_ready()
		and split_hl != null and not split_hl.visible,
		"MOTION-FIX-01 Option B: Unblocking after Ending triggers Beat 3 exit + Beat 4 easel rise once")
	await create_timer(0.06).timeout
	_assert(split_mascot != null and split_mascot.position.x >= root.get_visible_rect().size.x,
		"MOTION-FIX-01 MT-02: Kuroneko exits completely past right viewport edge")
	await create_timer(0.14).timeout
	_assert(not split_screen.is_post_ending_playing() and split_screen.is_navigation_ready()
		and split_panel != null and split_panel.visible and split_hl != null and split_hl.visible,
		"MOTION-FIX-01 Option B: Post-ending finishes cleanly with easel and highlight enabled")
	split_screen.set_navigation_blocked(false)
	await process_frame
	_assert(not split_screen.is_post_ending_playing() and int(split_counts["intro"]) == 1,
		"MOTION-FIX-01: Repeated unblock is idempotent and never replays post-ending or duplicates callbacks")
	split_screen.queue_free()
	await process_frame


func _test_rel_asset_01() -> void:
	var menu_bg_path: String = "res://assets/sprites/ui/main_menu_bg.png"
	var menu_bg_tex: Texture2D = ResourceLoader.load(menu_bg_path) as Texture2D
	var menu_bg_uid: int = ResourceLoader.get_resource_uid(menu_bg_path)
	_assert(menu_bg_tex != null and menu_bg_tex.get_size() == Vector2(1280.0, 720.0), "ASSET-09: main_menu_bg.png is 1280x720")
	_assert(menu_bg_uid != ResourceUID.INVALID_ID and ResourceUID.get_id_path(menu_bg_uid) == menu_bg_path, "ASSET-09: main_menu_bg.png UID preserved")

	var icon_path: String = "res://assets/sprites/ui/game_icon.png"
	var icon_tex: Texture2D = ResourceLoader.load(icon_path) as Texture2D
	var uid_id: int = ResourceLoader.get_resource_uid(icon_path)
	_assert(icon_tex != null and icon_tex.get_size() == Vector2(512.0, 512.0), "BATCH-ICON: game_icon.png is 512x512 square")
	_assert(uid_id != ResourceUID.INVALID_ID and ResourceUID.get_id_path(uid_id) == icon_path and ResourceUID.id_to_text(uid_id) == "uid://olf54irvxhf4",
		"BATCH-ICON: game_icon.png UID preserved (uid://olf54irvxhf4)")
	if icon_tex != null:
		var icon_img: Image = icon_tex.get_image()
		_assert(icon_img != null and icon_img.get_pixel(0, 0).a <= 0.01 and icon_img.get_pixel(256, 256).a >= 0.95,
			"BATCH-ICON: game_icon.png preserves transparent background with opaque centered Kuroneko head")
	_assert(String(ProjectSettings.get_setting("application/config/icon", "")) == icon_path,
		"BATCH-ICON: project.godot application/config/icon points to game_icon.png")

	var release_files: Array[String] = [
		"res://docs/release/RELEASE_PRESENTATION.md",
		"res://docs/release/assets/itch_cover_630x500.png",
		"res://docs/release/assets/itch_banner_960x240.png",
		"res://docs/release/assets/game_logo.png",
	]
	for rel_path: String in release_files:
		_assert(FileAccess.file_exists(rel_path), "REL-ASSET-01: exists %s" % rel_path)
	_assert(not FileAccess.file_exists("res://docs/release/assets/main_menu_promo_1280x720.png"),
		"BATCH-ICON: obsolete temporary main_menu_promo_1280x720.png composite removed (RA-02)")


func _start_preview() -> void:
	var harness: _Day2PreviewHarness = _Day2PreviewHarness.new()
	root.add_child(harness)


class _Day2PreviewHarness extends Node2D:
	var _audio: Node = null
	var _camera: Camera2D = null
	var _player: PlayerVisual = null
	var _mascot: MascotVisual = null
	var _enemies: Array[EnemyVisual] = []
	var _feedback: CombatFeedback = null
	var _guide: ControlsGuide = null
	var _pause_menu: PauseMenu = null
	var _outcome_layer: CanvasLayer = null
	var _status_label: Label = null
	var _target_index: int = 0
	var _bgm_mode: int = 0
	var _first_defeated: bool = false

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_setup_audio()
		_setup_stage()
		_update_target_highlight()
		_update_status("Ready | 1-6 Spells/Defeat, P Pose2, S Silhouette, E Target, H Guide, B BGM, V/G Outcome, Esc Pause, Q Quit")

	func _setup_audio() -> void:
		var am_script: Script = ResourceLoader.load("res://src/core/audio_manager.gd") as Script
		if am_script == null:
			return
		_audio = am_script.new() as Node
		add_child(_audio)
		_audio.call("enable_audio")
		for id: StringName in MUSIC_ASSETS.keys():
			_audio.call("register_stream", id, ResourceLoader.load(str(MUSIC_ASSETS[id])))
		for id: StringName in SFX_ASSETS.keys():
			_audio.call("register_stream", id, ResourceLoader.load(str(SFX_ASSETS[id])))
		_audio.call("set_volume", &"Music", 0.55)
		_audio.call("set_volume", &"SFX", 0.85)

	func _setup_stage() -> void:
		var bg_scene: PackedScene = ResourceLoader.load("res://src/effects/daytime_background.tscn") as PackedScene
		if bg_scene != null:
			add_child(bg_scene.instantiate())

		_camera = Camera2D.new()
		_camera.position = Vector2(640.0, 360.0)
		add_child(_camera)
		_camera.make_current()

		_player = PlayerVisual.new()
		_player.position = Vector2(360.0, 420.0)
		add_child(_player)

		_mascot = MascotVisual.new()
		_mascot.position = Vector2(360.0, 420.0)
		add_child(_mascot)

		var enemy_specs: Array[Dictionary] = [
			{"preset": EnemyVisual.EnemyPreset.ROBOT, "pos": Vector2(675.0, 455.0), "h": 100.0},
			{"preset": EnemyVisual.EnemyPreset.STRAWBERRY, "pos": Vector2(835.0, 405.0), "h": 100.0},
			{"preset": EnemyVisual.EnemyPreset.SUITED, "pos": Vector2(1015.0, 415.0), "h": 144.0},
		]
		for spec: Dictionary in enemy_specs:
			var ev: EnemyVisual = EnemyVisual.new()
			ev.display_height = float(spec["h"])
			ev.set_enemy_preset(int(spec["preset"]) as EnemyVisual.EnemyPreset)
			ev.position = spec["pos"] as Vector2
			ev.set_facing_left(false)
			add_child(ev)
			_enemies.append(ev)

		_feedback = CombatFeedback.new()
		add_child(_feedback)

		var hud_scene: PackedScene = ResourceLoader.load("res://src/ui/hud/gameplay_hud.tscn") as PackedScene
		if hud_scene != null:
			var hud: Node = hud_scene.instantiate()
			hud.set(&"use_preview_values_when_unbound", true)
			add_child(hud)

		_guide = ControlsGuide.new()
		add_child(_guide)

		_pause_menu = PauseMenu.new()
		add_child(_pause_menu)
		_pause_menu.pause_requested.connect(_on_pause_requested)
		_pause_menu.resume_requested.connect(_on_resume_requested)
		_pause_menu.quit_requested.connect(func() -> void: get_tree().quit(0))

		var info_layer: CanvasLayer = CanvasLayer.new()
		info_layer.layer = 25
		add_child(info_layer)
		_status_label = Label.new()
		_status_label.position = Vector2(20.0, 96.0)
		_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_status_label.add_theme_font_size_override(&"font_size", 13)
		_status_label.add_theme_color_override(&"font_color", Color(1.0, 0.96, 0.80, 1.0))
		_status_label.add_theme_color_override(&"font_outline_color", Color(0.08, 0.10, 0.16, 0.95))
		_status_label.add_theme_constant_override(&"outline_size", 3)
		info_layer.add_child(_status_label)

	func _active_enemy() -> EnemyVisual:
		return _enemies[_target_index % _enemies.size()]

	func _update_target_highlight() -> void:
		for i: int in range(_enemies.size()):
			var is_sel: bool = (i == _target_index) and not (i == 0 and _first_defeated)
			_enemies[i].set_targeted(is_sel)

	func _play_sfx(id: StringName) -> void:
		if _audio != null:
			_audio.call("play_sfx", id)

	func _on_pause_requested() -> void:
		_play_sfx(&"ui_click")
		get_tree().paused = true
		_pause_menu.open_pause()

	func _on_resume_requested() -> void:
		_play_sfx(&"ui_click")
		_pause_menu.close_pause()
		get_tree().paused = false

	func _show_outcome_preview(is_victory: bool) -> void:
		_dismiss_outcome()
		var scene: PackedScene = ResourceLoader.load("res://src/ui/menus/outcome_screen.tscn") as PackedScene
		if scene == null:
			return
		_outcome_layer = CanvasLayer.new()
		_outcome_layer.layer = 30
		add_child(_outcome_layer)
		var screen: OutcomeScreen = scene.instantiate() as OutcomeScreen
		screen.set_outcome(is_victory)
		screen.restart_requested.connect(_dismiss_outcome)
		screen.main_menu_requested.connect(_dismiss_outcome)
		_outcome_layer.add_child(screen)
		_play_sfx(&"victory" if is_victory else &"game_over")
		_update_status("Previewing %s OutcomeScreen (click Restart/Main Menu to return)" % ("VICTORY" if is_victory else "GAME OVER"))

	func _dismiss_outcome() -> void:
		if _outcome_layer != null and is_instance_valid(_outcome_layer):
			_play_sfx(&"ui_click")
			_outcome_layer.queue_free()
		_outcome_layer = null

	func _update_status(msg: String) -> void:
		if _status_label != null:
			_status_label.text = "[DAY 2 QA] " + msg

	func _unhandled_key_input(event: InputEvent) -> void:
		if not (event is InputEventKey):
			return
		var k: InputEventKey = event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_Q:
			get_tree().quit(0)
			return
		if k.keycode == KEY_ESCAPE:
			if _outcome_layer != null:
				_dismiss_outcome()
			elif get_tree().paused:
				_on_resume_requested()
			else:
				_on_pause_requested()
			return
		if get_tree().paused or _outcome_layer != null:
			return

		var target: EnemyVisual = _active_enemy()
		match k.keycode:
			KEY_1:
				_player.play_spell_pose(&"horizontal", 0.34)
				target.play_pose_2(0.32)
				_feedback.play_horizontal_slash(target.global_position)
				_feedback.play_hit(target.get_visual_target())
				_feedback.show_damage(target.global_position + Vector2(0.0, -34.0), 22)
				_guide.highlight_pattern(&"horizontal")
				_play_sfx(&"spell_cast")
				_play_sfx(&"attack_impact")
				_update_status("Horizontal Slash + Player Horizontal Pose + Pose 2 + SFX")
			KEY_2:
				_player.play_spell_pose(&"vertical", 0.34)
				target.play_pose_2(0.32)
				_feedback.play_vertical_slash(target.global_position)
				_feedback.play_hit(target.get_visual_target())
				_feedback.show_damage(target.global_position + Vector2(0.0, -34.0), 30)
				_guide.highlight_pattern(&"vertical")
				_play_sfx(&"attack_impact")
				_play_sfx(&"enemy_hit")
				_update_status("Vertical Cleave + Player Vertical Pose + Pose 2 + SFX")
			KEY_3:
				_player.set_ultimate_ready(true)
				_mascot.set_ultimate_ready(true)
				_player.play_spell_pose(&"lightning", 0.42)
				target.play_silhouette_pulse(0.42, true)
				_feedback.play_lightning_strike(target.global_position)
				_feedback.play_ultimate(target.global_position)
				_feedback.play_hit(target.get_visual_target())
				_feedback.show_damage(target.global_position + Vector2(0.0, -48.0), 85)
				_feedback.shake_camera(_camera, 9.0, 0.22)
				_guide.highlight_pattern(&"lightning")
				_play_sfx(&"ultimate_attack")
				_update_status("Lightning Ultimate + Player Lightning Pose + Silhouette pulse + SFX")
			KEY_4:
				_player.play_spell_pose(&"love", 0.42)
				_feedback.play_heal_pulse(_player.global_position)
				_feedback.show_heal(_player.global_position + Vector2(0.0, -42.0), 25)
				_guide.highlight_pattern(&"love")
				_play_sfx(&"heal")
				_update_status("Love Heal Pulse + Player Joy Pose + heal SFX")
			KEY_5:
				target.play_telegraph(0.45)
				_feedback.play_enemy_telegraph(_player.global_position, 58.0, 0.45)
				_feedback.play_hit(_player.get_sprite())
				_feedback.show_damage(_player.global_position + Vector2(0.0, -42.0), 15)
				_play_sfx(&"player_hit")
				_update_status("Enemy Telegraph + Player Hit feedback")
			KEY_6:
				_first_defeated = not _first_defeated
				if _first_defeated:
					_enemies[0].play_defeat_effect()
					_play_sfx(&"enemy_defeat")
					_update_status("Enemy 1 Defeated visual + SFX (press 6 again to reset)")
				else:
					_enemies[0].reset_visual()
					_update_status("Enemy 1 reset to Pose 1")
				_update_target_highlight()
			KEY_P:
				var next_slot: EnemyVisual.PoseSlot = (
					EnemyVisual.PoseSlot.POSE_2
					if target.get_pose_slot() == EnemyVisual.PoseSlot.POSE_1
					else EnemyVisual.PoseSlot.POSE_1
				)
				target.set_pose_slot(next_slot)
				_update_status("Toggled target pose -> %s" % ("POSE_2" if next_slot == EnemyVisual.PoseSlot.POSE_2 else "POSE_1"))
			KEY_S:
				var next_sil: bool = not target.is_silhouette_enabled()
				target.set_silhouette_enabled(next_sil, true)
				_update_status("Toggled optional silhouette state -> %s" % ("ON (alternating)" if next_sil else "OFF"))
			KEY_E:
				_target_index = (_target_index + 1) % _enemies.size()
				_update_target_highlight()
				_play_sfx(&"target_switch")
				var names: Array[String] = ["Robot (Normal Enemy)", "Strawberry (Normal Enemy)", "Suited (Final Boss)"]
				_update_status("Target switched -> %s" % names[_target_index])
			KEY_B:
				_bgm_mode = (_bgm_mode + 1) % 3
				if _audio != null:
					if _bgm_mode == 1:
						_audio.call("play_music", &"main_menu_bgm", true)
						_update_status("BGM: Main Menu BGM (looping)")
					elif _bgm_mode == 2:
						_audio.call("play_music", &"gameplay_bgm", true)
						_update_status("BGM: Gameplay Battle BGM (looping)")
					else:
						_audio.call("stop_music")
						_update_status("BGM: Stopped")
			KEY_V:
				_show_outcome_preview(true)
			KEY_G:
				_show_outcome_preview(false)
