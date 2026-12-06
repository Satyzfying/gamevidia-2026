extends SceneTree

## VIS-07 + VIS-08 Consolidated Presentation Validation & Interactive Preview Harness.
##
## Automated headless test run (default):
##   Godot --headless --path . --script res://tests/presentation_master_test.gd
##
## Interactive visual QA preview (STANDALONE PRESENTATION FIXTURE — NOT PRODUCTION GAMEPLAY):
##   Godot --path . --script res://tests/presentation_master_test.gd -- --preview

const BACKGROUND_SCENE: PackedScene = preload("res://src/effects/daytime_background.tscn")
const HUD_SCENE: PackedScene = preload("res://src/ui/hud/gameplay_hud.tscn")
const MENU_SCENE: PackedScene = preload("res://src/ui/menus/main_menu.tscn")
const OUTCOME_SCENE: PackedScene = preload("res://src/ui/menus/outcome_screen.tscn")
const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
const PLAYER_VISUAL_SCRIPT: GDScript = preload("res://src/effects/player_visual.gd")
const MASCOT_VISUAL_SCRIPT: GDScript = preload("res://src/effects/mascot_visual.gd")
const COMBAT_FEEDBACK_SCRIPT: GDScript = preload("res://src/effects/combat_feedback.gd")
const PAUSE_MENU_SCRIPT: GDScript = preload("res://src/ui/menus/pause_menu.gd")
const SPELL_DRAWER_PATH: String = "res://src/components/spell_drawer.gd"


class MasterPreviewStage extends Node2D:
	var hud: GameplayHud = null
	var background: DaytimeBackground = null
	var rotating_body: Node2D = null
	var body_marker: Polygon2D = null
	var player_visual: PlayerVisual = null
	var mascot_visual: MascotVisual = null
	var combat_feedback: CombatFeedback = null
	var spell_drawer: Node2D = null
	var pause_menu: PauseMenu = null
	var status_label: Label = null

	var _bus: EVENT_BUS_SCRIPT = null
	var _ult_ready: bool = false
	var _spin_parent: bool = false
	var _stroke_count: int = 0
	var _last_action: String = "Ready"

	func _ready() -> void:
		_bus = get_node("/root/EventBus") as EVENT_BUS_SCRIPT

		hud = HUD_SCENE.instantiate() as GameplayHud
		add_child(hud)

		background = BACKGROUND_SCENE.instantiate() as DaytimeBackground
		add_child(background)

		# Simulated rotating parent body (mirrors Izzat's Player when face_velocity is true)
		rotating_body = Node2D.new()
		rotating_body.name = &"SimulatedPlayerBody"
		rotating_body.position = Vector2(640.0, 368.0)
		add_child(rotating_body)

		# Subtle visual ring showing the underlying rotating parent & collider radius (16px)
		body_marker = Polygon2D.new()
		body_marker.name = &"ParentRotationIndicator"
		body_marker.color = Color(0.20, 0.72, 0.56, 0.35)
		body_marker.polygon = PackedVector2Array([
			Vector2(28.0, 0.0), Vector2(12.0, -10.0), Vector2(-16.0, -10.0),
			Vector2(-16.0, 10.0), Vector2(12.0, 10.0),
		])
		body_marker.z_index = -1
		rotating_body.add_child(body_marker)

		player_visual = PLAYER_VISUAL_SCRIPT.new() as PlayerVisual
		player_visual.name = &"PlayerVisual"
		player_visual.display_height = 148.0
		rotating_body.add_child(player_visual)

		mascot_visual = MASCOT_VISUAL_SCRIPT.new() as MascotVisual
		mascot_visual.name = &"MascotVisual"
		mascot_visual.display_height = 60.0
		mascot_visual.companion_offset = Vector2(68.0, -56.0)
		rotating_body.add_child(mascot_visual)

		combat_feedback = COMBAT_FEEDBACK_SCRIPT.new() as CombatFeedback
		combat_feedback.name = &"CombatFeedback"
		add_child(combat_feedback)

		var drawer_script: GDScript = load(SPELL_DRAWER_PATH) as GDScript
		spell_drawer = drawer_script.new() as Node2D
		spell_drawer.name = &"PreviewSpellDrawer"
		spell_drawer.top_level = true
		Signal(spell_drawer, &"stroke_drawn").connect(_on_stroke_drawn)
		add_child(spell_drawer)

		pause_menu = PAUSE_MENU_SCRIPT.new() as PauseMenu
		pause_menu.name = &"PauseMenu"
		# Uses the default non-overlapping production placement (-100, 100) beneath TargetPanel.
		pause_menu.pause_requested.connect(_on_pause_requested)
		pause_menu.resume_requested.connect(_on_resume_requested)
		pause_menu.quit_requested.connect(_on_quit_requested)
		add_child(pause_menu)

		_build_preview_overlay()

		# Publish clean preview values through EventBus -> HudBinding
		_bus.player_hp_changed.emit(80, 100)
		_bus.ult_bar_changed.emit(30, 50)
		_bus.phase_changed.emit(true)
		_bus.target_switched.emit(rotating_body)

	func _process(delta: float) -> void:
		if _spin_parent and rotating_body != null:
			rotating_body.rotation += delta * 2.4
		_update_status_text()

	func _unhandled_input(event: InputEvent) -> void:
		if get_tree().paused:
			return
		if not (event is InputEventKey):
			return
		var key_event: InputEventKey = event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return

		match key_event.keycode:
			KEY_1:
				_ult_ready = false
				player_visual.set_pose(PlayerVisual.Pose.IDLE)
				mascot_visual.set_pose(MascotVisual.Pose.IDLE)
				_bus.ult_bar_changed.emit(30, 50)
				_last_action = "Pose -> IDLE"
			KEY_2:
				player_visual.play_attack_pose(0.35)
				_last_action = "Pose -> ATTACK (0.35s timed)"
			KEY_3:
				_ult_ready = not _ult_ready
				player_visual.set_ultimate_ready(_ult_ready)
				mascot_visual.set_ultimate_ready(_ult_ready)
				_bus.ult_bar_changed.emit(50 if _ult_ready else 25, 50)
				_last_action = "Ultimate Ready -> %s" % str(_ult_ready)
			KEY_F:
				var flip: bool = not player_visual.is_facing_left()
				player_visual.set_facing_left(flip)
				mascot_visual.set_facing_left(flip)
				_last_action = "Facing Left -> %s" % str(flip)
			KEY_M:
				mascot_visual.set_float_enabled(not mascot_visual.float_enabled)
				_last_action = "Mascot Float -> %s" % str(mascot_visual.float_enabled)
			KEY_T:
				_spin_parent = not _spin_parent
				if not _spin_parent:
					rotating_body.rotation = 0.0
				_last_action = "Parent Spin Test -> %s (visuals remain upright!)" % str(_spin_parent)
			KEY_H:
				combat_feedback.play_hit(player_visual.get_sprite())
				combat_feedback.play_impact(rotating_body.global_position)
				combat_feedback.show_damage(rotating_body.global_position + Vector2(0.0, -48.0), 20)
				_last_action = "Hit Flash on PlayerVisual sprite"
			KEY_U:
				pause_menu.hide_unavailable_buttons = not pause_menu.hide_unavailable_buttons
				_last_action = "Pause hide_unavailable_buttons -> %s" % str(pause_menu.hide_unavailable_buttons)
			KEY_Q:
				get_tree().paused = false
				get_tree().quit(0)

	func _on_stroke_drawn(_points: PackedVector2Array) -> void:
		_stroke_count += 1
		_last_action = "SpellDrawer captured stroke #%d" % _stroke_count

	func _on_pause_requested() -> void:
		get_tree().paused = true
		pause_menu.open_pause()
		_last_action = "PAUSED (SceneTree.paused = true)"
		_update_status_text()

	func _on_resume_requested() -> void:
		pause_menu.close_pause()
		get_tree().paused = false
		_last_action = "RESUMED (SceneTree.paused = false)"
		_update_status_text()

	func _on_quit_requested() -> void:
		pause_menu.close_pause()
		get_tree().paused = false
		_last_action = "quit_requested emitted! (Would route to SessionController/MainMenu; press Q to exit preview)"
		_update_status_text()

	func _update_status_text() -> void:
		if status_label == null:
			return
		var pose_names: Array[String] = ["IDLE", "ATTACK", "ULT_READY"]
		var p_pose: String = pose_names[int(player_visual.get_current_pose())]
		var m_pose: String = "ULT_READY" if mascot_visual.is_ultimate_ready() else "IDLE"
		status_label.text = (
			"Player: %s (rot=%.1f deg)  |  Mascot: %s (float=%s)  |  ParentRot=%.0f deg  |  Strokes=%d  |  Last: %s"
		) % [
			p_pose,
			rad_to_deg(player_visual.global_rotation),
			m_pose,
			"ON" if mascot_visual.float_enabled else "OFF",
			rad_to_deg(rotating_body.rotation),
			_stroke_count,
			_last_action,
		]

	func _build_preview_overlay() -> void:
		var layer_ui: CanvasLayer = CanvasLayer.new()
		layer_ui.name = &"PreviewInfoLayer"
		layer_ui.layer = 15
		layer_ui.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(layer_ui)

		var footer: PanelContainer = PanelContainer.new()
		footer.position = Vector2(18.0, 652.0)
		footer.size = Vector2(1244.0, 58.0)
		footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.08, 0.11, 0.17, 0.86)
		style.border_color = Color(0.93, 0.67, 0.40, 0.90)
		style.set_border_width_all(2)
		style.set_corner_radius_all(8)
		footer.add_theme_stylebox_override(&"panel", style)
		layer_ui.add_child(footer)

		var margin: MarginContainer = MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_theme_constant_override(&"margin_left", 12)
		margin.add_theme_constant_override(&"margin_top", 5)
		margin.add_theme_constant_override(&"margin_right", 12)
		margin.add_theme_constant_override(&"margin_bottom", 5)
		footer.add_child(margin)

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_theme_constant_override(&"separation", 2)
		margin.add_child(vbox)

		status_label = Label.new()
		status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		status_label.add_theme_font_size_override(&"font_size", 13)
		status_label.add_theme_color_override(&"font_color", Color(0.98, 0.88, 0.48, 1.0))
		vbox.add_child(status_label)

		var keys_lbl: Label = Label.new()
		keys_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		keys_lbl.text = (
			"STANDALONE QA FIXTURE (NOT PRODUCTION): [1] Idle  [2] Attack  [3] Ult Ready  [F] Flip  "
			+ "[M] Float  [T] Spin Parent  [H] Hit Flash  [LMB Drag] Draw Spell  [Esc / Pause Btn] Pause  [U] Hide Disabled  [Q] Quit"
		)
		keys_lbl.add_theme_font_size_override(&"font_size", 12)
		keys_lbl.add_theme_color_override(&"font_color", Color(0.94, 0.97, 1.0, 1.0))
		vbox.add_child(keys_lbl)


var _failures: int = 0
var _assertions: int = 0
var _completed_groups: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if OS.get_cmdline_user_args().has("--preview"):
		root.title = "VIS-07 + VIS-08 Presentation QA Preview (Standalone Fixture)"
		var stage: MasterPreviewStage = MasterPreviewStage.new()
		stage.name = &"MasterPreviewStage"
		root.add_child(stage)
		print("VIS-07 + VIS-08 consolidated preview fixture ready.")
		return

	_test_asset_uids_and_dimensions()
	await _test_player_and_mascot_presentation()
	await _test_pause_menu_signals_focus_and_paused_tree()
	await _test_pause_ui_isolation_from_spell_drawer()
	await _test_session_controller_integration_and_cleanup()

	paused = false
	_expect(_completed_groups == 5, "All 5 VIS-07/VIS-08 test groups completed (%d/5)" % _completed_groups)
	if _failures == 0 and _completed_groups == 5:
		print("VIS-07 VIS-08 MASTER PRESENTATION PASS (%d assertions across %d groups)" % [_assertions, _completed_groups])
	quit(0 if (_failures == 0 and _completed_groups == 5) else 1)


func _test_asset_uids_and_dimensions() -> void:
	var expected: Dictionary = {
		"res://assets/sprites/player/player_idle.png": [Vector2(256.0, 256.0), "uid://bnlvga4ll25sl"],
		"res://assets/sprites/player/player_attack.png": [Vector2(256.0, 256.0), "uid://3in0e11twmre"],
		"res://assets/sprites/player/player_ult_ready.png": [Vector2(256.0, 256.0), "uid://cwiwhqa5ks86y"],
		"res://assets/sprites/mascot/mascot_idle.png": [Vector2(128.0, 128.0), "uid://debkdvdhsjm4u"],
		"res://assets/sprites/mascot/mascot_ult_ready.png": [Vector2(128.0, 128.0), "uid://btiaosx183fad"],
		"res://assets/sprites/ui/pause/pause_button.png": [Vector2(128.0, 128.0), "uid://5k0iuy0h4afv"],
		"res://assets/sprites/ui/pause/pause_menu_highlight.png": [Vector2(864.0, 96.0), "uid://nxy4abiwmyvu"],
	}
	for raw_path: Variant in expected.keys():
		var path: String = raw_path as String
		var info: Array = expected[path] as Array
		var size_vec: Vector2 = info[0] as Vector2
		var uid_text: String = info[1] as String
		var tex: Texture2D = load(path) as Texture2D
		_expect(tex != null and tex.get_size().is_equal_approx(size_vec),
			"Asset %s loads at %s" % [path, str(size_vec)])
		var id: int = ResourceUID.text_to_id(uid_text)
		_expect(ResourceLoader.get_resource_uid(path) == id and ResourceUID.has_id(id)
			and ResourceUID.get_id_path(id) == path, "UID round-trip for " + path)
	_completed_groups += 1


func _test_player_and_mascot_presentation() -> void:
	var bus: EVENT_BUS_SCRIPT = root.get_node(^"EventBus") as EVENT_BUS_SCRIPT
	var before_spell_conn: int = bus.spell_casted.get_connections().size()

	var parent_body: Node2D = Node2D.new()
	parent_body.position = Vector2(520.0, 360.0)
	var pv: PlayerVisual = PLAYER_VISUAL_SCRIPT.new() as PlayerVisual
	var mv: MascotVisual = MASCOT_VISUAL_SCRIPT.new() as MascotVisual
	mv.float_period = 0.24
	parent_body.add_child(pv)
	parent_body.add_child(mv)
	root.add_child(parent_body)
	await process_frame

	_expect(bus.spell_casted.get_connections().size() == before_spell_conn,
		"PlayerVisual and MascotVisual do not auto-subscribe to EventBus.spell_casted")
	bus.spell_casted.emit(&"horizontal")
	await process_frame
	_expect(pv.get_current_pose() == PlayerVisual.Pose.IDLE,
		"EventBus.spell_casted does not automatically change PlayerVisual pose")

	var ps: Sprite2D = pv.get_sprite()
	var plat: Sprite2D = pv.get_platform_sprite()
	var ms: Sprite2D = mv.get_sprite()
	_expect(ps != null and ps.centered and ps.texture.get_size().is_equal_approx(Vector2(256.0, 256.0)),
		"PlayerVisual starts with centered 256x256 idle sprite")
	_expect(plat != null and plat.visible and plat.centered
		and plat.texture.resource_path.ends_with("mascot_canvas_pad.png")
		and plat.get_index() < ps.get_index()
		and is_equal_approx(plat.position.x, ps.position.x) and plat.position.y > ps.position.y,
		"BATCH-PLATFORM: Artist flying platform renders behind PlayerSprite beneath Felice's boots")
	_expect(ms != null and ms.centered and ms.texture.get_size().is_equal_approx(Vector2(128.0, 128.0)),
		"MascotVisual starts with centered 128x128 idle sprite")

	# Stable alignment & scale across all pose switches
	var base_p_pos: Vector2 = ps.position
	var base_p_scale: Vector2 = ps.scale
	var base_plat_pos: Vector2 = plat.position
	var base_plat_scale: Vector2 = plat.scale
	pv.set_pose(PlayerVisual.Pose.ATTACK)
	_expect(ps.position.is_equal_approx(base_p_pos) and ps.scale.is_equal_approx(base_p_scale)
		and plat.position.is_equal_approx(base_plat_pos) and plat.scale.is_equal_approx(base_plat_scale)
		and ps.texture.resource_path.ends_with("player_attack.png"),
		"Player Attack pose preserves exact sprite and platform alignment")
	pv.set_pose(PlayerVisual.Pose.ULTIMATE_READY)
	_expect(ps.position.is_equal_approx(base_p_pos) and ps.scale.is_equal_approx(base_p_scale)
		and plat.position.is_equal_approx(base_plat_pos) and plat.scale.is_equal_approx(base_plat_scale)
		and ps.texture.resource_path.ends_with("player_idle.png"),
		"QA-03: Player Ultimate Ready keeps normal idle sprite (no heart aura) and exact platform alignment")
	pv.set_pose(PlayerVisual.Pose.IDLE)
	_expect(ps.texture.resource_path.ends_with("player_idle.png"), "Player returns cleanly to Idle")

	# Timed attack pose returns to IDLE, then returns to ULTIMATE_READY when ult is ready
	pv.play_attack_pose(0.08)
	_expect(pv.get_current_pose() == PlayerVisual.Pose.ATTACK, "play_attack_pose enters ATTACK")
	await create_timer(0.14).timeout
	await process_frame
	_expect(pv.get_current_pose() == PlayerVisual.Pose.IDLE, "Timed attack returns to IDLE when ult not ready")

	pv.set_ultimate_ready(true)
	mv.set_ultimate_ready(true)
	_expect(pv.get_current_pose() == PlayerVisual.Pose.ULTIMATE_READY and mv.is_ultimate_ready()
		and ms.texture.resource_path.ends_with("mascot_ult_ready.png"),
		"Ultimate ready updates both PlayerVisual and MascotVisual")
	pv.play_attack_pose(0.08)
	_expect(pv.get_current_pose() == PlayerVisual.Pose.ATTACK, "Attack pose overrides while active")
	await create_timer(0.14).timeout
	await process_frame
	_expect(pv.get_current_pose() == PlayerVisual.Pose.ULTIMATE_READY,
		"Timed attack returns to ULTIMATE_READY when ultimate is full")

	# Upright orientation under parent rotation
	parent_body.rotation = PI * 0.75
	await process_frame
	_expect(is_zero_approx(pv.global_rotation) and is_zero_approx(mv.global_rotation),
		"PlayerVisual and MascotVisual remain upright when parent rotates 135 deg")
	parent_body.rotation = -PI * 0.5
	await process_frame
	_expect(is_zero_approx(pv.global_rotation) and is_zero_approx(mv.global_rotation),
		"PlayerVisual and MascotVisual remain upright when parent rotates -90 deg")

	# Horizontal flip preserves uprightness
	pv.set_facing_left(true)
	mv.set_facing_left(true)
	_expect(ps.flip_h and ms.flip_h and not plat.flip_h and is_zero_approx(pv.global_rotation)
		and is_zero_approx(plat.global_rotation),
		"Facing flip toggles flip_h while keeping character and platform upright")
	pv.set_platform_visible(false)
	_expect(not plat.visible, "BATCH-PLATFORM: set_platform_visible(false) hides platform cleanly")
	pv.set_platform_visible(true)
	_expect(plat.visible, "BATCH-PLATFORM: set_platform_visible(true) restores platform visibility")

	# Mascot floating tween animates and cleans up cleanly
	await create_timer(0.07).timeout
	await process_frame
	_expect(not is_zero_approx(ms.position.y), "Mascot floating Tween animates sprite Y")
	mv.set_float_enabled(false)
	_expect(is_zero_approx(ms.position.y), "Disabling mascot float resets sprite offset cleanly")

	parent_body.queue_free()
	await process_frame
	_completed_groups += 1


func _test_pause_menu_signals_focus_and_paused_tree() -> void:
	var pm: PauseMenu = PAUSE_MENU_SCRIPT.new() as PauseMenu
	root.add_child(pm)
	await process_frame

	_expect(pm.layer == 20 and pm.process_mode == Node.PROCESS_MODE_ALWAYS,
		"PauseMenu uses layer 20 and PROCESS_MODE_ALWAYS")
	_expect(not pm.is_pause_open() and pm.get_pause_button().visible,
		"PauseMenu starts closed with corner Pause button visible")
	_expect(pm.get_pause_button().mouse_filter == Control.MOUSE_FILTER_STOP
		and pm.get_pause_button().focus_mode == Control.FOCUS_NONE,
		"PauseButton stops mouse clicks without stealing keyboard focus")

	var counts: Dictionary = {
		&"pause": 0, &"resume": 0, &"options": 0, &"art": 0, &"ai": 0, &"quit": 0,
	}
	pm.pause_requested.connect(func() -> void: counts[&"pause"] = (counts[&"pause"] as int) + 1)
	pm.resume_requested.connect(func() -> void: counts[&"resume"] = (counts[&"resume"] as int) + 1)
	pm.options_requested.connect(func() -> void: counts[&"options"] = (counts[&"options"] as int) + 1)
	pm.art_gallery_requested.connect(func() -> void: counts[&"art"] = (counts[&"art"] as int) + 1)
	pm.ai_gallery_requested.connect(func() -> void: counts[&"ai"] = (counts[&"ai"] as int) + 1)
	pm.quit_requested.connect(func() -> void: counts[&"quit"] = (counts[&"quit"] as int) + 1)

	# Pause button click while unpaused
	pm.get_pause_button().pressed.emit()
	_expect((counts[&"pause"] as int) == 1, "PauseButton emits pause_requested once")

	# Pause SceneTree and open overlay — verify Resume & Quit work while paused == true!
	paused = true
	pm.open_pause()
	await process_frame
	_expect(pm.is_pause_open() and not pm.get_pause_button().visible,
		"open_pause() shows overlay and hides corner button")

	var resume_btn: Button = pm.get_menu_button(&"resume")
	var options_btn: Button = pm.get_menu_button(&"options")
	var art_btn: Button = pm.get_menu_button(&"art_gallery")
	var ai_btn: Button = pm.get_menu_button(&"ai_gallery")
	var quit_btn: Button = pm.get_menu_button(&"quit")

	_expect(root.gui_get_focus_owner() == resume_btn, "Opening Pause focuses ResumeButton")
	_expect(pm.hide_unavailable_buttons and not options_btn.visible and not art_btn.visible and not ai_btn.visible,
		"Unavailable destinations (Options, Art Gallery, AI Gallery) are hidden by default for MVP")
	_expect(resume_btn.visible and quit_btn.visible,
		"Resume and Quit remain visible by default for MVP")
	_expect(options_btn.disabled and art_btn.disabled and ai_btn.disabled,
		"Unavailable destinations remain disabled by default")
	_expect(options_btn.focus_mode == Control.FOCUS_NONE and options_btn.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Unavailable destinations cannot take keyboard focus or clicks")

	# Keyboard navigation while SceneTree is paused skips unavailable buttons cleanly
	_send_key(KEY_DOWN)
	await process_frame
	_expect(root.gui_get_focus_owner() == quit_btn,
		"Down arrow skips disabled destinations directly to Quit while paused")
	_send_key(KEY_ENTER)
	await process_frame
	_expect((counts[&"quit"] as int) == 1, "Enter on Quit emits quit_requested while paused")

	_send_key(KEY_UP)
	await process_frame
	_expect(root.gui_get_focus_owner() == resume_btn, "Up arrow wraps back to Resume while paused")
	_send_key(KEY_SPACE)
	await process_frame
	_expect((counts[&"resume"] as int) == 1, "Space on Resume emits resume_requested while paused")

	_send_key(KEY_ESCAPE)
	await process_frame
	_expect((counts[&"resume"] as int) == 2, "Escape while open emits resume_requested while paused")

	# Optional destination enabling + dimmed-placeholder toggle
	pm.hide_unavailable_buttons = false
	_expect(options_btn.visible and art_btn.visible and ai_btn.visible and options_btn.disabled,
		"hide_unavailable_buttons = false displays disabled non-focusable placeholders")
	pm.hide_unavailable_buttons = true
	pm.set_destination_available(&"options", true)
	_expect(options_btn.visible and not options_btn.disabled and options_btn.focus_mode == Control.FOCUS_ALL
		and not art_btn.visible and not ai_btn.visible,
		"set_destination_available reveals and enables Options while other unavailable entries stay hidden")
	options_btn.pressed.emit()
	_expect((counts[&"options"] as int) == 1, "Enabled Options button emits options_requested")

	pm.close_pause()
	paused = false
	await process_frame
	_expect(not pm.is_pause_open() and pm.get_pause_button().visible, "close_pause restores unpaused view")

	pm.queue_free()
	await process_frame
	_completed_groups += 1


func _test_pause_ui_isolation_from_spell_drawer() -> void:
	var drawer_script: GDScript = load(SPELL_DRAWER_PATH) as GDScript
	var drawer: Node2D = drawer_script.new() as Node2D
	var pm: PauseMenu = PAUSE_MENU_SCRIPT.new() as PauseMenu
	root.add_child(drawer)
	root.add_child(pm)
	await process_frame

	var strokes: Array[int] = [0]
	Signal(drawer, &"stroke_drawn").connect(func(_pts: PackedVector2Array) -> void: strokes[0] += 1)
	var pauses: Array[int] = [0]
	pm.pause_requested.connect(func() -> void: pauses[0] += 1)

	# 1. Click directly on PauseButton -> pauses == 1, SpellDrawer strokes == 0!
	var pause_center: Vector2 = pm.get_pause_button().get_global_rect().get_center()
	_send_mouse_click(pause_center)
	await process_frame
	_expect(pauses[0] == 1, "Clicking PauseButton emits pause_requested")
	_expect(strokes[0] == 0, "Clicking PauseButton does NOT start or finish a SpellDrawer gesture")

	# 2. While Pause overlay is open, clicking backdrop and clicking Resume -> strokes still == 0!
	pm.open_pause()
	await process_frame
	_send_mouse_click(Vector2(200.0, 200.0))
	await process_frame
	_expect(strokes[0] == 0, "Clicking Pause overlay backdrop does NOT leak to SpellDrawer")
	var resume_center: Vector2 = pm.get_menu_button(&"resume").get_global_rect().get_center()
	var resumes: Array[int] = [0]
	pm.resume_requested.connect(func() -> void:
		resumes[0] += 1
		pm.close_pause()
	)
	_send_mouse_click(resume_center)
	await process_frame
	_expect(resumes[0] == 1 and not pm.is_pause_open(), "Clicking Resume button closes Pause cleanly")
	_expect(strokes[0] == 0, "Clicking Resume does NOT leak a release into SpellDrawer")

	# 3. Clicking & dragging in open arena while unpaused -> SpellDrawer captures stroke == 1!
	_send_mouse_drag(Vector2(300.0, 350.0), Vector2(540.0, 350.0))
	await process_frame
	_expect(strokes[0] == 1, "Normal unpaused arena drag still reaches SpellDrawer cleanly")

	drawer.queue_free()
	pm.queue_free()
	await process_frame
	_completed_groups += 1


func _test_session_controller_integration_and_cleanup() -> void:
	var bus: EVENT_BUS_SCRIPT = root.get_node(^"EventBus") as EVENT_BUS_SCRIPT

	var wrapper: Node = Node.new()
	var hud: GameplayHud = HUD_SCENE.instantiate() as GameplayHud
	var bg: DaytimeBackground = BACKGROUND_SCENE.instantiate() as DaytimeBackground
	var pv: PlayerVisual = PLAYER_VISUAL_SCRIPT.new() as PlayerVisual
	pv.name = &"PlayerVisual"
	var mv: MascotVisual = MASCOT_VISUAL_SCRIPT.new() as MascotVisual
	mv.name = &"MascotVisual"
	var pm: PauseMenu = PAUSE_MENU_SCRIPT.new() as PauseMenu
	pm.name = &"PauseMenu"
	for child: Node in [hud, bg, pv, mv, pm]:
		wrapper.add_child(child)
		child.owner = wrapper

	var gameplay_packed: PackedScene = PackedScene.new()
	_expect(gameplay_packed.pack(wrapper) == OK, "Pack combined presentation wrapper for SessionController")
	wrapper.free()

	var controller: SessionController = SessionController.new()
	controller.main_menu_scene = MENU_SCENE
	controller.gameplay_scene = gameplay_packed
	controller.outcome_scene = OUTCOME_SCENE
	root.add_child(controller)
	await process_frame

	_expect(controller.get_child(0) is MainMenu, "SessionController starts at MainMenu")
	_send_key(KEY_ENTER)
	await process_frame
	var live_wrapper: Node = controller.get_child(0)
	var live_hud: GameplayHud = live_wrapper.get_node_or_null(^"GameplayHud") as GameplayHud
	var live_pause: PauseMenu = live_wrapper.get_node_or_null(^"PauseMenu") as PauseMenu
	_expect(live_pause != null
		and live_wrapper.get_node_or_null(^"PlayerVisual") is PlayerVisual
		and live_wrapper.get_node_or_null(^"MascotVisual") is MascotVisual,
		"Combined gameplay wrapper instantiates PauseMenu, PlayerVisual, and MascotVisual")

	# Verify default PauseButton placement does NOT overlap GameplayHud TargetPanel
	var target_panel: PanelContainer = live_hud.find_child("TargetPanel", true, false) as PanelContainer
	var pause_btn_rect: Rect2 = live_pause.get_pause_button().get_global_rect()
	var target_rect: Rect2 = target_panel.get_global_rect()
	_expect(live_pause.pause_button_top_right_offset.is_equal_approx(Vector2(-100.0, 100.0))
		and not pause_btn_rect.intersects(target_rect),
		"Default PauseButton rect %s does not overlap TargetPanel rect %s" % [str(pause_btn_rect), str(target_rect)])

	# Outcome -> clean teardown -> Main Menu
	bus.stage_cleared.emit()
	await process_frame
	_expect(controller.get_child(0) is OutcomeScreen, "Stage clear transitions cleanly to OutcomeScreen")
	_expect(bus.player_hp_changed.get_connections().is_empty(), "Stage exit cleans up HUD EventBus listeners")

	controller.queue_free()
	await process_frame
	_completed_groups += 1


func _send_key(code: Key) -> void:
	var press: InputEventKey = InputEventKey.new()
	press.keycode = code
	press.pressed = true
	root.push_input(press)
	var release: InputEventKey = InputEventKey.new()
	release.keycode = code
	release.pressed = false
	root.push_input(release)


func _send_mouse_click(pos: Vector2) -> void:
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.position = pos
	down.global_position = pos
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	root.push_input(down, true)
	var up: InputEventMouseButton = down.duplicate() as InputEventMouseButton
	up.pressed = false
	root.push_input(up, true)


func _send_mouse_drag(from_pos: Vector2, to_pos: Vector2) -> void:
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.position = from_pos
	down.global_position = from_pos
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	root.push_input(down, true)
	for step_idx: int in range(1, 6):
		var t: float = float(step_idx) / 5.0
		var pt: Vector2 = from_pos.lerp(to_pos, t)
		var motion: InputEventMouseMotion = InputEventMouseMotion.new()
		motion.position = pt
		motion.global_position = pt
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
	var up: InputEventMouseButton = InputEventMouseButton.new()
	up.position = to_pos
	up.global_position = to_pos
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	root.push_input(up, true)


func _expect(condition: bool, message: String) -> void:
	_assertions += 1
	if not condition:
		_failures += 1
		push_error("VIS-07/VIS-08 FAIL: " + message)
