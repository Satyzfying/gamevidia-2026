extends SceneTree

## VIS-04 Automated Validation Suite & Standalone Interactive Preview Harness.
##
## Automated headless test run (default):
##   Godot --headless --path . --script res://tests/combat_feedback_test.gd
##
## Interactive visual QA preview (TEST FIXTURE — NOT PRODUCTION GAMEPLAY):
##   Godot --path . --script res://tests/combat_feedback_test.gd -- --preview

const BACKGROUND_SCENE: PackedScene = preload("res://src/effects/daytime_background.tscn")
const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
const COMBAT_FEEDBACK_SCRIPT: GDScript = preload("res://src/effects/combat_feedback.gd")

const PREVIEW_CAMERA_BASE_OFFSET: Vector2 = Vector2(8.0, -6.0)
const PREVIEW_TARGET_BASE_MODULATE: Color = Color(0.92, 0.86, 0.98, 1.0)
const PREVIEW_PLAYER_BASE_MODULATE: Color = Color(0.95, 0.97, 1.0, 1.0)


class PreviewFixtureStage extends Node2D:
	var feedback: CombatFeedback = null
	var camera: Camera2D = null
	var player_dummy: Node2D = null
	var target_dummy: Node2D = null
	var status_label: Label = null
	var _rapid_hit_tween: Tween = null

	func _ready() -> void:
		var background: Node = BACKGROUND_SCENE.instantiate()
		add_child(background)

		camera = Camera2D.new()
		camera.name = &"PreviewCamera"
		camera.position = Vector2(640.0, 360.0)
		camera.offset = PREVIEW_CAMERA_BASE_OFFSET
		camera.enabled = true
		add_child(camera)
		camera.make_current()

		feedback = COMBAT_FEEDBACK_SCRIPT.new() as CombatFeedback
		feedback.name = &"CombatFeedback"
		add_child(feedback)

		player_dummy = _create_actor_dummy(
			&"PlayerDummy",
			Vector2(360.0, 395.0),
			Color(0.27, 0.44, 0.78, 1.0),
			PREVIEW_PLAYER_BASE_MODULATE,
			"Player Dummy"
		)
		_spawn_target_dummy()
		_build_fixture_overlay()

	func _process(_delta: float) -> void:
		if status_label == null or feedback == null:
			return
		var target_state: String = "ALIVE" if is_instance_valid(target_dummy) else "FREED (press R)"
		var target_mod: String = _format_color(target_dummy.modulate) if is_instance_valid(target_dummy) else "--"
		var cam_off: String = "(%.1f, %.1f)" % [camera.offset.x, camera.offset.y] if is_instance_valid(camera) else "--"
		status_label.text = (
			"Active Effects: %d  |  Active Flashes: %d  |  Active Shakes: %d  |  "
			+ "Target: %s  Modulate: %s  |  Camera Offset: %s (base 8.0, -6.0)"
		) % [
			feedback.get_active_effect_count(),
			feedback.get_active_hit_flash_count(),
			feedback.get_active_camera_shake_count(),
			target_state,
			target_mod,
			cam_off,
		]

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mouse_event: InputEventMouseButton = event as InputEventMouseButton
			if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
				var world_point: Vector2 = get_global_mouse_position()
				feedback.play_impact(world_point)
				feedback.show_damage(world_point, 15)
			return

		if not (event is InputEventKey):
			return
		var key_event: InputEventKey = event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return

		match key_event.keycode:
			KEY_1:
				_trigger_normal_hit()
			KEY_2:
				_trigger_rapid_hits()
			KEY_3:
				var dmg_pos: Vector2 = _get_target_or_default_pos()
				feedback.show_damage(dmg_pos, 35)
			KEY_4:
				if is_instance_valid(player_dummy):
					feedback.show_heal(player_dummy.global_position + Vector2(0.0, -28.0), 22)
			KEY_5:
				_trigger_ultimate_hit()
			KEY_6:
				_trigger_free_target_mid_effect()
			KEY_7:
				_cancel_rapid_hits()
				feedback.clear_all_effects()
			KEY_C:
				feedback.shake_camera(camera, 9.0, 0.22)
			KEY_R:
				_cancel_rapid_hits()
				feedback.clear_all_effects()
				if not is_instance_valid(target_dummy):
					_spawn_target_dummy()
			KEY_ESCAPE:
				get_tree().quit(0)

	func _trigger_normal_hit() -> void:
		var hit_pos: Vector2 = _get_target_or_default_pos()
		if is_instance_valid(target_dummy):
			feedback.play_hit(target_dummy)
		feedback.play_impact(hit_pos)
		feedback.show_damage(hit_pos + Vector2(0.0, -24.0), 24)
		feedback.shake_camera(camera, 5.0, 0.14)

	func _trigger_rapid_hits() -> void:
		_cancel_rapid_hits()
		_rapid_hit_tween = create_tween()
		for hit_idx: int in range(5):
			var dmg: int = 12 + hit_idx * 4
			_rapid_hit_tween.tween_callback(_fire_single_rapid_hit.bind(dmg))
			if hit_idx < 4:
				_rapid_hit_tween.tween_interval(0.065)

	func _fire_single_rapid_hit(amount: int) -> void:
		var hit_pos: Vector2 = _get_target_or_default_pos()
		if is_instance_valid(target_dummy):
			feedback.play_hit(target_dummy)
		feedback.play_impact(hit_pos)
		feedback.show_damage(hit_pos + Vector2(0.0, -24.0), amount)
		feedback.shake_camera(camera, 4.5, 0.12)

	func _trigger_ultimate_hit() -> void:
		var hit_pos: Vector2 = _get_target_or_default_pos()
		if is_instance_valid(target_dummy):
			feedback.play_hit(target_dummy, 0.24)
		feedback.play_ultimate(hit_pos)
		feedback.show_damage(hit_pos + Vector2(0.0, -34.0), 120)
		feedback.shake_camera(camera, 11.0, 0.24)

	func _trigger_free_target_mid_effect() -> void:
		if not is_instance_valid(target_dummy):
			_spawn_target_dummy()
		var hit_pos: Vector2 = target_dummy.global_position
		feedback.play_hit(target_dummy, 0.25)
		feedback.play_impact(hit_pos)
		feedback.show_damage(hit_pos + Vector2(0.0, -24.0), 99)
		target_dummy.queue_free()
		target_dummy = null

	func _cancel_rapid_hits() -> void:
		if _rapid_hit_tween != null and _rapid_hit_tween.is_valid():
			_rapid_hit_tween.kill()
		_rapid_hit_tween = null

	func _spawn_target_dummy() -> void:
		target_dummy = _create_actor_dummy(
			&"TargetDummy",
			Vector2(860.0, 385.0),
			Color(0.56, 0.28, 0.50, 1.0),
			PREVIEW_TARGET_BASE_MODULATE,
			"Target Dummy"
		)

	func _get_target_or_default_pos() -> Vector2:
		if is_instance_valid(target_dummy):
			return target_dummy.global_position
		return Vector2(860.0, 385.0)

	func _create_actor_dummy(
		node_name: StringName,
		pos: Vector2,
		fill_color: Color,
		base_modulate: Color,
		caption: String
	) -> Node2D:
		var actor: Node2D = Node2D.new()
		actor.name = node_name
		actor.position = pos
		actor.modulate = base_modulate
		add_child(actor)

		var body: ColorRect = ColorRect.new()
		body.name = "Body"
		body.position = Vector2(-48.0, -48.0)
		body.size = Vector2(96.0, 96.0)
		body.color = fill_color
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.focus_mode = Control.FOCUS_NONE
		actor.add_child(body)

		var accent: ColorRect = ColorRect.new()
		accent.name = "InnerHighlight"
		accent.position = Vector2(-36.0, -36.0)
		accent.size = Vector2(72.0, 26.0)
		accent.color = fill_color.lightened(0.28)
		accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
		accent.focus_mode = Control.FOCUS_NONE
		actor.add_child(accent)

		var lbl: Label = Label.new()
		lbl.name = "Caption"
		lbl.text = caption
		lbl.position = Vector2(-72.0, 54.0)
		lbl.size = Vector2(144.0, 26.0)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.focus_mode = Control.FOCUS_NONE
		lbl.add_theme_font_size_override(&"font_size", 16)
		lbl.add_theme_color_override(&"font_color", Color(0.98, 0.99, 1.0, 1.0))
		lbl.add_theme_color_override(&"font_outline_color", Color(0.10, 0.13, 0.20, 0.95))
		lbl.add_theme_constant_override(&"outline_size", 4)
		actor.add_child(lbl)
		return actor

	func _build_fixture_overlay() -> void:
		var hud_layer: CanvasLayer = CanvasLayer.new()
		hud_layer.name = &"PreviewOverlay"
		hud_layer.layer = 20
		add_child(hud_layer)

		var banner_panel: PanelContainer = PanelContainer.new()
		banner_panel.position = Vector2(20.0, 16.0)
		banner_panel.size = Vector2(1240.0, 64.0)
		banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var panel_style: StyleBoxFlat = StyleBoxFlat.new()
		panel_style.bg_color = Color(0.08, 0.11, 0.17, 0.86)
		panel_style.border_color = Color(0.93, 0.67, 0.40, 0.92)
		panel_style.set_border_width_all(2)
		panel_style.set_corner_radius_all(10)
		banner_panel.add_theme_stylebox_override(&"panel", panel_style)
		hud_layer.add_child(banner_panel)

		var margin: MarginContainer = MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override(&"margin_left", 16)
		margin.add_theme_constant_override(&"margin_top", 8)
		margin.add_theme_constant_override(&"margin_right", 16)
		margin.add_theme_constant_override(&"margin_bottom", 8)
		banner_panel.add_child(margin)

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override(&"separation", 4)
		margin.add_child(vbox)

		var title: Label = Label.new()
		title.text = "VIS-04 COMBAT FEEDBACK PREVIEW  (TEST FIXTURE — NOT PRODUCTION GAMEPLAY)"
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_theme_font_size_override(&"font_size", 17)
		title.add_theme_color_override(&"font_color", Color(0.98, 0.85, 0.42, 1.0))
		vbox.add_child(title)

		status_label = Label.new()
		status_label.text = "Initializing preview fixture..."
		status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		status_label.add_theme_font_size_override(&"font_size", 14)
		status_label.add_theme_color_override(&"font_color", Color(0.93, 0.96, 1.0, 1.0))
		vbox.add_child(status_label)

		var controls_panel: PanelContainer = PanelContainer.new()
		controls_panel.position = Vector2(20.0, 624.0)
		controls_panel.size = Vector2(1240.0, 76.0)
		controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		controls_panel.add_theme_stylebox_override(&"panel", panel_style.duplicate() as StyleBoxFlat)
		hud_layer.add_child(controls_panel)

		var ctrl_margin: MarginContainer = MarginContainer.new()
		ctrl_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctrl_margin.add_theme_constant_override(&"margin_left", 16)
		ctrl_margin.add_theme_constant_override(&"margin_top", 8)
		ctrl_margin.add_theme_constant_override(&"margin_right", 16)
		ctrl_margin.add_theme_constant_override(&"margin_bottom", 8)
		controls_panel.add_child(ctrl_margin)

		var help_lbl: Label = Label.new()
		help_lbl.text = (
			"[1] Normal Hit   [2] Rapid 5-Hit Burst   [3] Damage (-35)   [4] Heal (+22)   [5] Ultimate Impact\n"
			+ "[6] Free Target Mid-Effect   [7] Clear All Effects   [C] Camera Shake Only   [R] Respawn/Reset   [LMB] Click Impact   [Esc] Quit"
		)
		help_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		help_lbl.add_theme_font_size_override(&"font_size", 15)
		help_lbl.add_theme_color_override(&"font_color", Color(0.96, 0.98, 1.0, 1.0))
		ctrl_margin.add_child(help_lbl)

	func _format_color(col: Color) -> String:
		return "(%.2f, %.2f, %.2f, %.2f)" % [col.r, col.g, col.b, col.a]


var _failures: int = 0
var _completed_tests: int = 0
var _assertion_count: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if OS.get_cmdline_user_args().has("--preview"):
		root.title = "VIS-04 Combat Feedback Preview (Test Fixture)"
		var stage: PreviewFixtureStage = PreviewFixtureStage.new()
		stage.name = &"PreviewFixtureStage"
		root.add_child(stage)
		print("VIS-04 interactive preview fixture ready. Press 1-7, C, R, Left Click, or Esc.")
		return

	await _test_non_interference_and_eventbus_isolation()
	await _test_hit_flash_single_and_rapid_overlapping()
	await _test_freed_target_mid_flash_safety()
	await _test_floating_damage_and_heal_numbers()
	await _test_impact_and_ultimate_bursts_and_world_coords()
	await _test_bounded_effect_caps()
	await _test_camera_shake_restoration_and_safety()
	await _test_scene_exit_and_restart_safety()

	_expect(_completed_tests == 8, "All 8 VIS-04 test groups completed (%d/8)" % _completed_tests)
	if _failures == 0 and _completed_tests == 8 and _assertion_count > 0:
		print("VIS-04 COMBAT FEEDBACK PASS (%d assertions across %d test groups)" % [_assertion_count, _completed_tests])
	quit(0 if (_failures == 0 and _completed_tests == 8) else 1)


func _test_non_interference_and_eventbus_isolation() -> void:
	var bus: EVENT_BUS_SCRIPT = root.get_node(^"EventBus") as EVENT_BUS_SCRIPT
	var before_spell_listeners: int = bus.spell_casted.get_connections().size()
	var fb: CombatFeedback = _create_fast_feedback()
	root.add_child(fb)
	await process_frame

	_expect(not fb.is_processing() and not fb.is_physics_processing(),
		"CombatFeedback disables idle _process and _physics_process")
	_expect(not fb.is_processing_input() and not fb.is_processing_unhandled_input(),
		"CombatFeedback disables input listeners")
	_expect(bus.spell_casted.get_connections().size() == before_spell_listeners,
		"CombatFeedback does not subscribe to EventBus.spell_casted")

	bus.spell_casted.emit(&"horizontal")
	await process_frame
	_expect(fb.get_active_effect_count() == 0 and fb.get_active_hit_flash_count() == 0,
		"EventBus.spell_casted does not automatically spawn hit feedback")
	_expect(is_equal_approx(Engine.time_scale, 1.0), "Engine.time_scale remains untouched")

	fb.queue_free()
	await process_frame
	_completed_tests += 1


func _test_hit_flash_single_and_rapid_overlapping() -> void:
	var fb: CombatFeedback = _create_fast_feedback()
	var target: Node2D = Node2D.new()
	var original_color: Color = Color(0.45, 0.72, 0.91, 0.85)
	target.modulate = original_color
	root.add_child(fb)
	root.add_child(target)
	await process_frame

	# Single hit flash
	fb.play_hit(target, 0.08)
	_expect(fb.get_active_hit_flash_count() == 1, "Single hit tracks 1 active flash")
	_expect(not target.modulate.is_equal_approx(original_color), "Hit flash visibly alters modulate")
	_expect(is_equal_approx(target.modulate.a, original_color.a), "Hit flash preserves original alpha")
	await _wait_seconds(0.14)
	_expect(target.modulate.is_equal_approx(original_color), "Single hit restores exact original modulate")
	_expect(fb.get_active_hit_flash_count() == 0, "Single hit cleans up state dictionary on completion")

	# 5 rapid overlapping hits
	for _hit: int in range(5):
		fb.play_hit(target, 0.08)
		_expect(fb.get_active_hit_flash_count() == 1, "Overlapping hits reuse single flash state entry")
		await process_frame
	await _wait_seconds(0.15)
	_expect(target.modulate.is_equal_approx(original_color),
		"Overlapping rapid hits still restore exact original modulate")
	_expect(fb.get_active_hit_flash_count() == 0, "Overlapping rapid hits clean up completely")

	target.queue_free()
	fb.queue_free()
	await process_frame
	_completed_tests += 1


func _test_freed_target_mid_flash_safety() -> void:
	var fb: CombatFeedback = _create_fast_feedback()
	var target: Node2D = Node2D.new()
	root.add_child(fb)
	root.add_child(target)
	await process_frame

	fb.play_hit(target, 0.25)
	_expect(fb.get_active_hit_flash_count() == 1, "Flash active prior to target removal")
	target.queue_free()
	await process_frame
	await process_frame
	_expect(fb.get_active_hit_flash_count() == 0, "Freed target immediately cleans up active flash state")

	# Null / out-of-tree guards must be safe no-ops
	fb.play_hit(null)
	var detached: Node2D = Node2D.new()
	fb.play_hit(detached)
	_expect(fb.get_active_hit_flash_count() == 0, "Null and detached targets are ignored safely")
	detached.free()

	fb.queue_free()
	await process_frame
	_completed_tests += 1


func _test_floating_damage_and_heal_numbers() -> void:
	var fb: CombatFeedback = _create_fast_feedback()
	root.add_child(fb)
	await process_frame

	fb.show_damage(Vector2(500.0, 320.0), 42)
	var dmg_holder: Node2D = fb.get_child(0) as Node2D
	var dmg_label: Label = dmg_holder.get_node(^"NumberLabel") as Label
	var dmg_start_y: float = dmg_holder.global_position.y
	_expect(dmg_label.text == "-42", "Damage number formats as -42")
	_expect(dmg_label.mouse_filter == Control.MOUSE_FILTER_IGNORE and dmg_label.focus_mode == Control.FOCUS_NONE,
		"Damage label never intercepts mouse or focus")
	_expect(dmg_label.get_theme_color(&"font_color").is_equal_approx(CombatFeedback.COLOR_DAMAGE_TEXT),
		"Damage label uses distinct damage color")

	fb.show_heal(Vector2(360.0, 340.0), 25)
	var heal_holder: Node2D = fb.get_child(1) as Node2D
	var heal_label: Label = heal_holder.get_node(^"NumberLabel") as Label
	_expect(heal_label.text == "+25", "Heal number formats as +25")
	_expect(heal_label.get_theme_color(&"font_color").is_equal_approx(CombatFeedback.COLOR_HEAL_TEXT),
		"Heal label uses distinct heal color")
	_expect(not CombatFeedback.COLOR_HEAL_TEXT.is_equal_approx(CombatFeedback.COLOR_DAMAGE_TEXT),
		"Damage and heal colors are visually distinct")

	fb.show_damage(Vector2(520.0, 320.0), -18)
	var neg_label: Label = (fb.get_child(2) as Node2D).get_node(^"NumberLabel") as Label
	_expect(neg_label.text == "-18", "Negative damage input normalizes to -18")

	fb.show_damage(Vector2(540.0, 320.0), 0)
	var zero_label: Label = (fb.get_child(3) as Node2D).get_node(^"NumberLabel") as Label
	_expect(zero_label.text == "0", "Zero damage displays cleanly as 0")

	await _wait_seconds(0.08)
	if is_instance_valid(dmg_holder):
		_expect(dmg_holder.global_position.y < dmg_start_y, "Floating number rises upward")

	await _wait_seconds(0.24)
	_expect(fb.get_active_effect_count() == 0 and fb.get_child_count() == 0,
		"Floating damage and heal numbers auto-free completely after tween completion")

	fb.queue_free()
	await process_frame
	_completed_tests += 1


func _test_impact_and_ultimate_bursts_and_world_coords() -> void:
	var offset_parent: Node2D = Node2D.new()
	offset_parent.position = Vector2(145.0, -60.0)
	var fb: CombatFeedback = _create_fast_feedback()
	offset_parent.add_child(fb)
	root.add_child(offset_parent)
	await process_frame

	var target_world_pos: Vector2 = Vector2(720.0, 355.0)
	fb.play_impact(target_world_pos)
	fb.play_ultimate(target_world_pos)
	_expect(fb.get_active_effect_count() == 2, "Impact and ultimate spawn 2 distinct burst nodes")

	var impact_node: Node2D = fb.get_child(0) as Node2D
	var ult_node: Node2D = fb.get_child(1) as Node2D
	_expect(impact_node.global_position.is_equal_approx(target_world_pos),
		"Impact burst lands at exact world_position even under offset parent")
	_expect(ult_node.global_position.is_equal_approx(target_world_pos),
		"Ultimate burst lands at exact world_position even under offset parent")
	_expect(ult_node.z_index > impact_node.z_index, "Ultimate burst layers distinctly above basic impact")

	await _wait_seconds(0.26)
	_expect(fb.get_active_effect_count() == 0 and fb.get_child_count() == 0,
		"Impact and ultimate bursts clean up completely after completion")
	_expect(is_equal_approx(Engine.time_scale, 1.0), "Bursts never mutate Engine.time_scale")

	offset_parent.queue_free()
	await process_frame
	_completed_tests += 1


func _test_bounded_effect_caps() -> void:
	var fb: CombatFeedback = _create_fast_feedback()
	fb.max_active_floating_numbers = 6
	fb.max_active_bursts = 6
	root.add_child(fb)
	await process_frame

	for idx: int in range(20):
		fb.show_damage(Vector2(400.0 + float(idx), 300.0), 10 + idx)
		fb.play_impact(Vector2(500.0 + float(idx), 300.0))

	_expect(fb.get_active_effect_count() <= 12,
		"Active effects remain strictly bounded by configured caps (got %d)" % fb.get_active_effect_count())

	fb.clear_all_effects()
	await process_frame
	_expect(fb.get_active_effect_count() == 0 and fb.get_child_count() == 0,
		"clear_all_effects() frees all active bursts and floating numbers cleanly")

	fb.queue_free()
	await process_frame
	_completed_tests += 1


func _test_camera_shake_restoration_and_safety() -> void:
	var fb: CombatFeedback = _create_fast_feedback()
	var cam: Camera2D = Camera2D.new()
	var base_offset: Vector2 = Vector2(14.0, -9.0)
	cam.offset = base_offset
	root.add_child(fb)
	root.add_child(cam)
	await process_frame

	# Single shake preserves base offset
	fb.shake_camera(cam, 8.0, 0.08)
	_expect(fb.get_active_camera_shake_count() == 1, "Single camera shake tracks 1 active shake")
	await process_frame
	_expect(not cam.offset.is_equal_approx(base_offset), "Active camera shake perturbs offset")
	await _wait_seconds(0.14)
	_expect(cam.offset.is_equal_approx(base_offset), "Camera offset restores exactly after single shake")
	_expect(fb.get_active_camera_shake_count() == 0, "Completed camera shake clears tracking state")

	# Overlapping shakes + external live offset change mid-shake
	fb.shake_camera(cam, 10.0, 0.12)
	await process_frame
	fb.shake_camera(cam, 12.0, 0.12)
	_expect(fb.get_active_camera_shake_count() == 1, "Overlapping shakes reuse single camera state")
	var external_shift: Vector2 = Vector2(5.0, 3.0)
	cam.offset += external_shift
	await _wait_seconds(0.18)
	_expect(cam.offset.is_equal_approx(base_offset + external_shift),
		"Additive shake preserves external mid-shake camera offset changes")
	_expect(fb.get_active_camera_shake_count() == 0, "Overlapping shakes clean up state")

	# Freed camera mid-shake safety
	var temp_cam: Camera2D = Camera2D.new()
	root.add_child(temp_cam)
	await process_frame
	fb.shake_camera(temp_cam, 10.0, 0.25)
	_expect(fb.get_active_camera_shake_count() == 1, "Temp camera shake active before removal")
	temp_cam.queue_free()
	await process_frame
	await process_frame
	_expect(fb.get_active_camera_shake_count() == 0, "Freed camera cleans up shake state safely")

	cam.queue_free()
	fb.queue_free()
	await process_frame
	_completed_tests += 1


func _test_scene_exit_and_restart_safety() -> void:
	# External surviving target & camera verify _exit_tree() restores visual state on teardown
	var surviving_target: Node2D = Node2D.new()
	var target_color: Color = Color(0.75, 0.65, 0.85, 1.0)
	surviving_target.modulate = target_color
	var surviving_cam: Camera2D = Camera2D.new()
	var cam_base: Vector2 = Vector2(-12.0, 7.0)
	surviving_cam.offset = cam_base
	root.add_child(surviving_target)
	root.add_child(surviving_cam)

	for cycle: int in range(2):
		var stage: Node2D = Node2D.new()
		var fb: CombatFeedback = _create_fast_feedback()
		stage.add_child(fb)
		root.add_child(stage)
		await process_frame

		fb.play_hit(surviving_target, 0.30)
		fb.show_damage(Vector2(600.0, 350.0), 30 + cycle)
		fb.show_heal(Vector2(400.0, 350.0), 15 + cycle)
		fb.play_impact(Vector2(600.0, 350.0))
		fb.play_ultimate(Vector2(600.0, 350.0))
		fb.shake_camera(surviving_cam, 10.0, 0.30)
		await process_frame

		stage.queue_free()
		await process_frame
		await process_frame

		_expect(surviving_target.modulate.is_equal_approx(target_color),
			"Cycle %d stage exit restores surviving target modulate" % cycle)
		_expect(surviving_cam.offset.is_equal_approx(cam_base),
			"Cycle %d stage exit restores surviving camera offset" % cycle)

	surviving_target.queue_free()
	surviving_cam.queue_free()
	await process_frame
	_completed_tests += 1


func _create_fast_feedback() -> CombatFeedback:
	var fb: CombatFeedback = COMBAT_FEEDBACK_SCRIPT.new() as CombatFeedback
	fb.default_hit_flash_duration = 0.08
	fb.damage_number_duration = 0.16
	fb.heal_number_duration = 0.18
	fb.impact_duration = 0.12
	fb.ultimate_duration = 0.16
	fb.default_shake_duration = 0.08
	return fb


func _wait_seconds(seconds: float) -> void:
	await create_timer(seconds).timeout
	await process_frame


func _expect(condition: bool, message: String) -> void:
	_assertion_count += 1
	if not condition:
		_failures += 1
		push_error("VIS-04 FAIL: " + message)
