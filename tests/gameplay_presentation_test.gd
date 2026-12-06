extends SceneTree

const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
const BACKGROUND_SCENE: PackedScene = preload("res://src/effects/daytime_background.tscn")
const HUD_SCENE: PackedScene = preload("res://src/ui/hud/gameplay_hud.tscn")
const MENU_SCENE: PackedScene = preload("res://src/ui/menus/main_menu.tscn")
const OUTCOME_SCENE: PackedScene = preload("res://src/ui/menus/outcome_screen.tscn")


class FixtureStage extends Node2D:
	@export var preview: bool = false
	var mouse_presses: int = 0
	var _bus: EVENT_BUS_SCRIPT
	var _scout: Node2D
	var _boss: Node2D

	func _enter_tree() -> void:
		_bus = get_node("/root/EventBus") as EVENT_BUS_SCRIPT
		_bus.player_hp_changed.emit(80, 120)

	func _ready() -> void:
		_scout = _add_target(&"Scout", Vector2(420, 330), Color("386285"))
		_boss = _add_target(&"Boss", Vector2(740, 360), Color("734b69"))
		_bus.ult_bar_changed.emit(12, 50)
		_bus.phase_changed.emit(true)
		_bus.target_switched.emit(_scout)
		if preview:
			_add_preview_label("QA fixture · 1 Reset HUD · 2 Low HP · 3 Ultimate ready (phase badge hidden by default)",
				Vector2(26, 636))
			_add_preview_label("4 Target boss · 5 Remove boss · V Victory · B Defeat",
				Vector2(26, 666))

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			mouse_presses += 1
		if not event is InputEventKey or not event.pressed or event.echo:
			return
		match event.keycode:
			KEY_1:
				_bus.player_hp_changed.emit(80, 120)
				_bus.ult_bar_changed.emit(12, 50)
				_bus.phase_changed.emit(true)
				_bus.target_switched.emit(_scout)
			KEY_2:
				_bus.player_hp_changed.emit(20, 120)
				_bus.phase_changed.emit(false)
			KEY_3:
				_bus.ult_bar_changed.emit(50, 50)
				_bus.phase_changed.emit(true)
			KEY_4:
				if is_instance_valid(_boss):
					_bus.target_switched.emit(_boss)
			KEY_5:
				if is_instance_valid(_boss):
					_boss.queue_free()
			KEY_V:
				_bus.stage_cleared.emit()
			KEY_B:
				_bus.game_over.emit()

	func _add_target(target_name: StringName, point: Vector2, color: Color) -> Node2D:
		var target: Node2D = Node2D.new()
		target.name = target_name
		target.position = point
		add_child(target)
		if preview:
			var tile: ColorRect = ColorRect.new()
			tile.size = Vector2(96, 70)
			tile.color = color
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			target.add_child(tile)
			_add_preview_label(String(target_name), point + Vector2(12, 74))
		return target

	func _add_preview_label(text: String, point: Vector2) -> void:
		var label: Label = Label.new()
		label.text = text
		label.position = point
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override(&"font_color", Color("192e48"))
		label.add_theme_font_size_override(&"font_size", 18)
		add_child(label)


class ReactiveTargetFixture extends Node2D:
	signal hp_changed(current_hp: int, max_hp: int)

	var current_hp: int = 60
	var max_hp: int = 60

	func apply_damage(amount: int) -> void:
		current_hp = clampi(current_hp - amount, 0, max_hp)
		hp_changed.emit(current_hp, max_hp)


var _bus: EVENT_BUS_SCRIPT
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_bus = root.get_node(^"EventBus") as EVENT_BUS_SCRIPT
	var preview: bool = OS.get_cmdline_user_args().has("--preview")
	var controller: SessionController = _make_controller(preview)
	if preview:
		root.title = "INT-03 QA fixture"
		root.add_child(controller)
		print("INT-03 QA fixture ready. Choose START to enter the fixture stage.")
		return

	_check_saved_resources()
	await _check_standalone_hud()
	await _check_reactive_target_hp()
	root.add_child(controller)
	await _check_session(controller)
	controller.queue_free()
	await process_frame
	_expect(_bus.stage_cleared.get_connections().is_empty() and _bus.game_over.get_connections().is_empty(),
		"Terminals disconnect at session exit")
	_check_hud_listeners(0)
	if _failures == 0:
		print("INT-03 PRESENTATION PASS")
	quit(0 if _failures == 0 else 1)


func _make_controller(preview: bool) -> SessionController:
	var wrapper: Node = Node.new()
	var hud: Node = HUD_SCENE.instantiate()
	var background: Node = BACKGROUND_SCENE.instantiate()
	var stage: FixtureStage = FixtureStage.new()
	stage.name = &"Stage"
	stage.preview = preview
	for child: Node in [hud, background, stage]:
		wrapper.add_child(child)
		child.owner = wrapper
	var gameplay: PackedScene = PackedScene.new()
	_expect(gameplay.pack(wrapper) == OK, "Pack the in-memory session wrapper")
	wrapper.free()
	var controller: SessionController = SessionController.new()
	controller.main_menu_scene = MENU_SCENE
	controller.gameplay_scene = gameplay
	controller.outcome_scene = OUTCOME_SCENE
	return controller


func _check_saved_resources() -> void:
	_check_uid(BACKGROUND_SCENE.resource_path, "uid://dwmagnu7vhorb")
	_check_uid(HUD_SCENE.resource_path, "uid://by8of1tnk8pls")
	var background: DaytimeBackground = BACKGROUND_SCENE.instantiate() as DaytimeBackground
	var backdrop: Sprite2D = background.get_node(^"StaticBackground") as Sprite2D
	var parallax: Parallax2D = background.get_node(^"CloudParallax") as Parallax2D
	var cloud: Sprite2D = parallax.get_node(^"CloudSprite") as Sprite2D
	_expect(backdrop.owner == background and parallax.owner == background and cloud.owner == background,
		"Background owns its saved children")
	_expect(background.layer == -100 and not cloud.centered and parallax.ignore_camera_scroll,
		"Background is saved behind gameplay with anchored clouds")
	_check_uid(background.get_script().resource_path, "uid://bey5yseqmab8y")
	background.free()


func _check_standalone_hud() -> void:
	var hud: GameplayHud = HUD_SCENE.instantiate() as GameplayHud
	var binding: HudBinding = hud.get_node(^"HudBinding") as HudBinding
	_expect(hud.layer == 10 and binding.owner == hud and not hud.use_preview_values_when_unbound,
		"Saved HUD has the real binding and preview values disabled")
	_check_uid(hud.get_script().resource_path, "uid://bnr0lguemnkyg")
	_check_uid(binding.get_script().resource_path, "uid://d82v4l0jk25w")
	root.add_child(hud)
	await process_frame
	_expect(hud.is_bound_to_controller(), "Standalone scene binds to SYS-03")
	var phase_panel: PanelContainer = hud.find_child("PhasePanel", true, false) as PanelContainer
	_expect(not hud.show_phase_indicator and phase_panel != null and not phase_panel.visible,
		"Production HUD hides the phase indicator by default")
	_expect(_label(hud, "HpValueLabel").text == "-- / --" and _label(hud, "UltValueLabel").text == "-- / --",
		"Standalone scene awaits actual gameplay state")
	hud.set_phase_indicator_visible(true)
	_expect(phase_panel != null and phase_panel.visible and _label(hud, "PhaseLabel").text == "STANDBY",
		"Optional phase indicator displays STANDBY when explicitly enabled")
	hud.set_phase_indicator_visible(false)
	_expect(phase_panel != null and not phase_panel.visible,
		"Optional phase indicator hides again when disabled")
	_check_controls(hud)
	hud.queue_free()
	await process_frame
	_check_hud_listeners(0)


func _check_reactive_target_hp() -> void:
	var hud: GameplayHud = HUD_SCENE.instantiate() as GameplayHud
	root.add_child(hud)
	await process_frame
	var target_value: Label = _label(hud, "TargetValueLabel")
	var target_hp: Label = _label(hud, "TargetHpLabel")
	_expect(target_hp != null and not target_hp.visible and target_hp.text == "",
		"TargetHpLabel stays hidden with empty text before a reactive target is selected")

	var scout_a: ReactiveTargetFixture = ReactiveTargetFixture.new()
	scout_a.name = &"Scout 1"
	scout_a.max_hp = 60
	scout_a.current_hp = 60
	var scout_b: ReactiveTargetFixture = ReactiveTargetFixture.new()
	scout_b.name = &"Scout 2"
	scout_b.max_hp = 90
	scout_b.current_hp = 90
	root.add_child(scout_a)
	root.add_child(scout_b)

	_bus.target_switched.emit(scout_a)
	_expect(target_value.text == "Scout 1" and target_hp.visible and target_hp.text == "HP 60 / 60",
		"Reactive target selection initializes TargetHpLabel from HudBinding")
	scout_a.apply_damage(24)
	_expect(target_hp.visible and target_hp.text == "HP 36 / 60",
		"Reactive target damage updates TargetHpLabel via HudBinding")
	_bus.target_switched.emit(scout_b)
	_expect(target_value.text == "Scout 2" and target_hp.visible and target_hp.text == "HP 90 / 90",
		"Switching targets updates TargetHpLabel immediately")
	scout_a.apply_damage(10)
	_expect(target_hp.visible and target_hp.text == "HP 90 / 90",
		"Stale HP updates from a previous target never leak into TargetHpLabel")
	_bus.enemy_defeated.emit(scout_b)
	_expect(target_value.text == "None" and not target_hp.visible and target_hp.text == "",
		"Target defeat clears TargetHpLabel cleanly")
	_bus.target_switched.emit(scout_a)
	_expect(target_hp.visible and target_hp.text == "HP 26 / 60",
		"Reselecting a damaged target shows its live HP")
	scout_a.queue_free()
	scout_b.queue_free()
	await process_frame
	_expect(target_value.text == "None" and not target_hp.visible and target_hp.text == "",
		"Freed target clears TargetHpLabel without stale HP")
	_check_controls(hud)
	hud.queue_free()
	await process_frame
	_check_hud_listeners(0)


func _check_session(controller: SessionController) -> void:
	await process_frame
	_check_hud_listeners(0)
	_expect(controller.get_child(0) is MainMenu, "Session begins at the artist Main Menu")
	_key(KEY_ENTER)
	await process_frame
	var previous_stage_id: int = 0
	var outcomes: Array[Key] = [KEY_V, KEY_B, KEY_V]
	for outcome_index: int in range(outcomes.size()):
		var wrapper: Node = controller.get_child(0)
		var stage: FixtureStage = wrapper.get_node_or_null(^"Stage") as FixtureStage
		if stage == null:
			_expect(false, "Expected a fresh gameplay wrapper")
			return
		var hud: GameplayHud = wrapper.get_node(^"GameplayHud") as GameplayHud
		var binding: HudBinding = hud.get_node(^"HudBinding") as HudBinding
		_expect(stage.get_instance_id() != previous_stage_id, "Restart uses a fresh stage")
		previous_stage_id = stage.get_instance_id()
		_check_initial_presentation(wrapper, hud, binding)
		await _check_live_input(stage, hud, binding)
		var result_key: Key = outcomes[outcome_index]
		_key(result_key)
		await process_frame
		_expect(not is_instance_id_valid(previous_stage_id), "Old stage and presentation are freed")
		_check_hud_listeners(0)
		var outcome: OutcomeScreen = controller.get_child(0) as OutcomeScreen
		if outcome == null:
			_expect(false, "Outcome scene loads from the fixture event")
			return
		var expected_title: String = "Victory" if result_key == KEY_V else "Defeat"
		_expect(_label(outcome, "OutcomeTitleLabel").text == expected_title, "Shows " + expected_title)
		_bus.player_hp_changed.emit(1, 120)
		_key(KEY_ESCAPE)
		if outcome_index == outcomes.size() - 1:
			_key(KEY_DOWN)
			_key(KEY_ENTER)
		else:
			_key(KEY_SPACE)
		await process_frame
	_expect(controller.get_child(0) is MainMenu, "Returns to the saved Main Menu")


func _check_initial_presentation(wrapper: Node, hud: GameplayHud, binding: HudBinding) -> void:
	_check_hud_listeners(1)
	_expect(binding.state_changed.get_connections().size() == 1, "The saved view subscribes once to SYS-03")
	_expect(_label(hud, "HpValueLabel").text == "80 / 120", "HUD captured HP during stage entry")
	var phase_panel: PanelContainer = hud.find_child("PhasePanel", true, false) as PanelContainer
	_expect(not hud.show_phase_indicator and phase_panel != null and not phase_panel.visible,
		"Production session HUD keeps the phase indicator hidden by default")
	hud.set_phase_indicator_visible(true)
	_expect(phase_panel != null and phase_panel.visible and _label(hud, "UltValueLabel").text == "12 / 50"
		and _label(hud, "PhaseLabel").text == "PLAYER TURN" and _label(hud, "TargetValueLabel").text == "Scout",
		"Stage ready updates ultimate, optional phase and target")
	var background: DaytimeBackground = wrapper.get_node(^"DaytimeBackground") as DaytimeBackground
	background.set_textures(null, null)
	var sky: ColorRect = background.get_node(^"PlaceholderSky") as ColorRect
	_expect(background.layer == -100 and sky.visible and sky.size.is_equal_approx(root.get_visible_rect().size),
		"Native placeholder fills the viewport behind gameplay")
	_check_controls(background)


func _check_live_input(stage: FixtureStage, hud: GameplayHud, binding: HudBinding) -> void:
	var hp_label: Label = _label(hud, "HpValueLabel")
	var mouse: InputEventMouseButton = InputEventMouseButton.new()
	mouse.position = hp_label.get_global_rect().get_center()
	mouse.global_position = mouse.position
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse, true)
	var release: InputEventMouseButton = mouse.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)
	_expect(stage.mouse_presses == 1, "Mouse passes through the HUD to gameplay")
	_key(KEY_2)
	_expect(hp_label.text == "20 / 120" and _label(hud, "PhaseLabel").text == "ENEMY TURN",
		"Keyboard reaches the stage and updates low HP and enemy phase")
	var hp_bar: ProgressBar = hud.find_child("HpBar", true, false) as ProgressBar
	var fill: StyleBoxFlat = hp_bar.get_theme_stylebox(&"fill") as StyleBoxFlat
	_expect(fill != null and fill.bg_color.is_equal_approx(GameplayHud.COLOR_HP_LOW), "Low HP uses its warning style")
	_key(KEY_3)
	_expect(_label(hud, "UltValueLabel").visible and _label(hud, "UltValueLabel").text == "READY!",
		"QA-21: Full ultimate displays READY! without numeric clutter")
	_key(KEY_4)
	_expect(_label(hud, "TargetValueLabel").text == "Boss" and not _label(hud, "TargetHpLabel").visible,
		"Target changes reach the view and hide HP for non-reactive targets")
	_key(KEY_5)
	await process_frame
	_expect(binding.target == null and _label(hud, "TargetValueLabel").text == "None"
		and not _label(hud, "TargetHpLabel").visible and _label(hud, "TargetHpLabel").text == "",
		"Freed target clears the view")


func _check_uid(path: String, uid: String) -> void:
	var id: int = ResourceUID.text_to_id(uid)
	_expect(ResourceLoader.get_resource_uid(path) == id and ResourceUID.has_id(id)
		and ResourceUID.get_id_path(id) == path, "UID round trip for " + path)


func _check_hud_listeners(count: int) -> void:
	var signals: Array[Signal] = [_bus.player_hp_changed, _bus.ult_bar_changed,
		_bus.phase_changed, _bus.target_switched, _bus.enemy_defeated]
	for event: Signal in signals:
		_expect(event.get_connections().size() == count, "%s has %d HUD listeners" % [event.get_name(), count])


func _check_controls(node: Node) -> void:
	if node is Control:
		_expect(node.mouse_filter == Control.MOUSE_FILTER_IGNORE and node.focus_mode == Control.FOCUS_NONE,
			"Decorative control ignores mouse and keyboard focus: " + String(node.name))
	for child: Node in node.get_children():
		_check_controls(child)


func _label(node: Node, label_name: String) -> Label:
	return node.find_child(label_name, true, false) as Label


func _key(code: Key) -> void:
	var press: InputEventKey = InputEventKey.new()
	press.keycode = code
	press.pressed = true
	root.push_input(press)
	var release: InputEventKey = InputEventKey.new()
	release.keycode = code
	root.push_input(release)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("INT-03 FAIL: " + message)
