extends SceneTree

const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
const MENU_SCENE: PackedScene = preload("res://src/ui/menus/main_menu.tscn")
const OUTCOME_SCENE: PackedScene = preload("res://src/ui/menus/outcome_screen.tscn")


class FixtureHud extends Node:
	var initial_hp: int = -1
	var redraw_count: int = 0

	func _ready() -> void:
		var binding: HudBinding = get_node(^"HudBinding") as HudBinding
		initial_hp = binding.current_hp
		binding.state_changed.connect(_redraw)

	func _redraw() -> void:
		redraw_count += 1


class FixtureStage extends Node2D:
	func _enter_tree() -> void:
		var bus: EVENT_BUS_SCRIPT = get_node("/root/EventBus") as EVENT_BUS_SCRIPT
		bus.player_hp_changed.emit(80, 120)

	func _ready() -> void:
		var bus: EVENT_BUS_SCRIPT = get_node("/root/EventBus") as EVENT_BUS_SCRIPT
		bus.ult_bar_changed.emit(12, 50)
		bus.phase_changed.emit(true)
		bus.target_switched.emit(get_node(^"InitialTarget") as Node2D)


var _event_bus: EVENT_BUS_SCRIPT
var _failures: int = 0
var _updates: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_event_bus = root.get_node(^"EventBus") as EVENT_BUS_SCRIPT
	await _test_target_hp_contract()
	await _test_updates_and_reentry()
	var controller: SessionController = SessionController.new()
	controller.main_menu_scene = MENU_SCENE
	controller.gameplay_scene = _pack_gameplay_wrapper()
	controller.outcome_scene = OUTCOME_SCENE
	root.add_child(controller)
	await _test_session_flow(controller)
	controller.queue_free()
	await process_frame
	_expect_listener_count(0)
	if _failures == 0:
		print("SYS-03 PASS")
	quit(0 if _failures == 0 else 1)


func _test_target_hp_contract() -> void:
	var binding: HudBinding = HudBinding.new()
	var seen: Array[Vector2i] = []
	binding.state_changed.connect(func() -> void:
		seen.append(Vector2i(binding.target_current_hp, binding.target_max_hp)))
	root.add_child(binding)
	var first: Node2D = _spawn_enemy(60)
	var second: Node2D = _spawn_enemy(90)
	_expect(binding.target_current_hp == 0 and binding.target_max_hp == 0,
		"No target HP is cached before selection")

	_event_bus.target_switched.emit(first)
	_expect(binding.target == first and binding.target_current_hp == 60 and binding.target_max_hp == 60,
		"Selecting an Enemy initializes the cached HP immediately")
	_expect(first.get_signal_connection_list(&"hp_changed").size() == 1, "The active target has one HP subscription")

	var count_before: int = seen.size()
	first.call(&"take_damage", 15)
	_expect(binding.target_current_hp == 45 and binding.target_max_hp == 60,
		"Non-lethal damage updates the cached HP")
	_expect(seen.size() == count_before + 1 and seen.back() == Vector2i(45, 60),
		"One HP change emits one state notification")

	_event_bus.target_switched.emit(second)
	_expect(binding.target == second and binding.target_current_hp == 90 and binding.target_max_hp == 90,
		"Switching targets loads the new Enemy's HP immediately")
	_expect(first.get_signal_connection_list(&"hp_changed").is_empty(), "The previous target is disconnected")
	count_before = seen.size()
	first.call(&"take_damage", 10)
	_expect(binding.target == second and binding.target_current_hp == 90 and seen.size() == count_before,
		"Damage to the old target cannot reach the cache")

	second.call(&"take_damage", 30)
	_expect(binding.target_current_hp == 60 and binding.target_max_hp == 90,
		"The switched target keeps reporting its own HP")

	first.queue_free()
	await process_frame
	_expect(binding.target == second and binding.target_current_hp == 60,
		"Deleting an inactive target leaves the active cache intact")

	second.call(&"take_damage", 999)
	_expect(binding.target == null and binding.target_current_hp == 0 and binding.target_max_hp == 0,
		"A lethal hit clears the target and both cached values")
	_expect(seen.has(Vector2i(0, 90)) and seen.back() == Vector2i(0, 0),
		"The lethal HP update arrives before the target is cleared")
	_expect(second.get_signal_connection_list(&"hp_changed").is_empty(), "Defeat removes the HP subscription")

	var third: Node2D = _spawn_enemy(40)
	_event_bus.target_switched.emit(third)
	_event_bus.target_switched.emit(third)
	_expect(third.get_signal_connection_list(&"hp_changed").size() == 1,
		"Reselecting the same target does not duplicate its subscription")
	count_before = seen.size()
	third.call(&"take_damage", 10)
	_expect(binding.target_current_hp == 30 and seen.size() == count_before + 1,
		"A single HP change produces a single notification")

	third.queue_free()
	await process_frame
	_expect(binding.target == null and binding.target_current_hp == 0 and binding.target_max_hp == 0,
		"Freeing the active target clears the cached HP")

	_event_bus.target_switched.emit(null)
	_expect(binding.target == null and binding.target_current_hp == 0 and binding.target_max_hp == 0,
		"A null target keeps the cache empty")

	var mock: Node2D = Node2D.new()
	root.add_child(mock)
	_event_bus.target_switched.emit(mock)
	_expect(binding.target == mock and binding.target_current_hp == 0 and binding.target_max_hp == 0,
		"A non-Enemy target is accepted without HP data or a subscription")

	root.remove_child(binding)
	_expect(binding.target == null and binding.target_current_hp == 0 and binding.target_max_hp == 0,
		"HUD exit clears the cached target HP")
	binding.queue_free()
	mock.queue_free()
	await process_frame


func _spawn_enemy(hp: int) -> Node2D:
	var enemy: Node2D = (load("res://src/entities/enemies/enemy.tscn") as PackedScene).instantiate() as Node2D
	enemy.set(&"max_hp", hp)
	enemy.set(&"tracking_enabled", false)
	root.add_child(enemy)
	return enemy


func _test_updates_and_reentry() -> void:
	var binding: HudBinding = HudBinding.new()
	binding.state_changed.connect(_record_update)
	root.add_child(binding)
	_expect_listener_count(1)
	_expect(_is_empty(binding), "A new HUD has no initial values")

	_event_bus.player_hp_changed.emit(45, 60)
	_event_bus.ult_bar_changed.emit(10, 30)
	_event_bus.phase_changed.emit(false)
	_expect(binding.current_hp == 45 and binding.max_hp == 60, "HP values update")
	_expect(binding.current_ult_points == 10 and binding.max_ult_points == 30, "Ultimate values update")
	_expect(binding.phase == HudBinding.Phase.ENEMY, "Enemy phase is distinct from unknown")
	_expect(_updates == 3, "Each changed value emits one notification")
	_event_bus.player_hp_changed.emit(45, 60)
	_expect(_updates == 3, "Repeated display values do not redraw")
	_event_bus.player_hp_changed.emit(100, 30)
	_event_bus.ult_bar_changed.emit(-1, 25)
	_expect(binding.current_hp == 30 and binding.max_hp == 30, "HP clamps to the changed maximum")
	_expect(binding.current_ult_points == 0 and binding.max_ult_points == 25, "Ultimate clamps at zero")
	_event_bus.ult_bar_changed.emit(15, -1)
	_expect(binding.current_ult_points == 0 and binding.max_ult_points == 0, "Invalid maximum hides its meter")

	var first_target: Node2D = Node2D.new()
	var second_target: Node2D = Node2D.new()
	root.add_child(first_target)
	root.add_child(second_target)
	_event_bus.target_switched.emit(first_target)
	_event_bus.target_switched.emit(second_target)
	first_target.queue_free()
	await process_frame
	_expect(binding.target == second_target, "Exiting former target cannot clear the current one")
	_event_bus.enemy_defeated.emit(second_target)
	_expect(binding.target == null, "Current target clears on defeat")
	_event_bus.target_switched.emit(second_target)
	_event_bus.target_switched.emit(null)
	_expect(binding.target == null, "Null target clears selection")
	_event_bus.target_switched.emit(second_target)
	second_target.queue_free()
	await process_frame
	_expect(binding.target == null, "Freeing the active target clears selection")

	var still_alive: Node2D = Node2D.new()
	root.add_child(still_alive)
	_event_bus.target_switched.emit(still_alive)
	root.remove_child(binding)
	_expect_listener_count(0)
	_expect(still_alive.tree_exiting.get_connections().is_empty(), "HUD exit removes target listener")
	_event_bus.player_hp_changed.emit(1, 4)
	_expect(_is_empty(binding), "Exit clears stale display values and ignores detached emissions")
	root.add_child(binding)
	_expect_listener_count(1)
	var previous_updates: int = _updates
	_event_bus.player_hp_changed.emit(2, 4)
	_expect(_updates == previous_updates + 1 and binding.current_hp == 2, "Re-entry responds once")
	binding.queue_free()
	still_alive.queue_free()
	await process_frame
	_expect_listener_count(0)


func _test_session_flow(controller: SessionController) -> void:
	await process_frame
	_expect_listener_count(0)
	var menu: MainMenu = controller.get_child(0) as MainMenu
	if menu == null:
		_expect(false, "Session opens the saved Main Menu")
		return
	menu.play_requested.emit()
	await process_frame
	var binding: HudBinding = _expect_initialized_stage(controller)
	if binding == null:
		return
	var first_binding_id: int = binding.get_instance_id()
	var first_target_id: int = binding.target.get_instance_id() if binding.target != null else 0
	_event_bus.player_hp_changed.emit(1, 120)
	_event_bus.ult_bar_changed.emit(50, 50)
	_event_bus.phase_changed.emit(false)
	_event_bus.game_over.emit()
	await process_frame
	_expect_listener_count(0)
	_expect(not is_instance_id_valid(first_binding_id), "Old HUD is freed at outcome")
	var outcome: OutcomeScreen = controller.get_child(0) as OutcomeScreen
	if outcome == null:
		_expect(false, "Defeat opens the saved Outcome Screen")
		return
	_event_bus.player_hp_changed.emit(0, 120)
	outcome.restart_requested.emit()
	await process_frame
	binding = _expect_initialized_stage(controller)
	if binding == null:
		return
	_expect(binding.get_instance_id() != first_binding_id, "Restart creates a fresh HUD binding")
	_expect(binding.target != null and binding.target.get_instance_id() != first_target_id,
		"Restart selects the new gameplay instance's target")


func _pack_gameplay_wrapper() -> PackedScene:
	var wrapper: Node = Node.new()
	wrapper.name = &"GameplaySession"
	var hud: FixtureHud = FixtureHud.new()
	hud.name = &"Hud"
	wrapper.add_child(hud)
	hud.owner = wrapper
	var binding: HudBinding = HudBinding.new()
	binding.name = &"HudBinding"
	hud.add_child(binding)
	binding.owner = wrapper
	var stage: FixtureStage = FixtureStage.new()
	stage.name = &"Stage"
	wrapper.add_child(stage)
	stage.owner = wrapper
	var initial_target: Node2D = Node2D.new()
	initial_target.name = &"InitialTarget"
	stage.add_child(initial_target)
	initial_target.owner = wrapper
	var packed: PackedScene = PackedScene.new()
	_expect(packed.pack(wrapper) == OK, "Pack the in-memory gameplay wrapper")
	wrapper.free()
	return packed


func _expect_initialized_stage(controller: SessionController) -> HudBinding:
	_expect_listener_count(1)
	var wrapper: Node = controller.get_child(0)
	var hud: FixtureHud = wrapper.get_node_or_null(^"Hud") as FixtureHud
	var binding: HudBinding = wrapper.get_node_or_null(^"Hud/HudBinding") as HudBinding
	_expect(hud != null and binding != null, "Gameplay wrapper contains its HUD")
	if hud == null or binding == null:
		return null
	_expect(hud.initial_hp == 80 and binding.current_hp == 80 and binding.max_hp == 120,
		"HUD initial read includes HP published during stage entry")
	_expect(hud.redraw_count == 3, "HUD receives ultimate, phase, and target during stage ready")
	_expect(binding.current_ult_points == 12 and binding.max_ult_points == 50, "Initial ultimate is displayed")
	_expect(binding.phase == HudBinding.Phase.PLAYER, "Initial phase is displayed")
	_expect(binding.target != null and binding.target == wrapper.get_node(^"Stage/InitialTarget"),
		"Initial target comes from this stage")
	return binding


func _is_empty(binding: HudBinding) -> bool:
	return (binding.current_hp == 0 and binding.max_hp == 0
		and binding.current_ult_points == 0 and binding.max_ult_points == 0
		and binding.phase == HudBinding.Phase.UNKNOWN and binding.target == null)


func _expect_listener_count(expected: int) -> void:
	var signals: Array[Signal] = [_event_bus.player_hp_changed, _event_bus.ult_bar_changed,
		_event_bus.phase_changed, _event_bus.target_switched, _event_bus.enemy_defeated]
	for event: Signal in signals:
		_expect(event.get_connections().size() == expected, "%s has %d HUD listeners" % [event.get_name(), expected])


func _record_update() -> void:
	_updates += 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("SYS-03 FAIL: " + message)
