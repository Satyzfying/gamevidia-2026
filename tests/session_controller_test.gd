extends SceneTree

const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")


class FixtureScene extends Node:
	@warning_ignore("unused_signal")
	signal play_requested()
	@warning_ignore("unused_signal")
	signal restart_requested()
	@warning_ignore("unused_signal")
	signal main_menu_requested()

	@export var clear_on_ready: bool = false

	var progress: int = 0
	var outcome_calls: int = 0
	var is_victory: bool = false

	func _ready() -> void:
		if clear_on_ready:
			var event_bus: EVENT_BUS_SCRIPT = get_node("/root/EventBus") as EVENT_BUS_SCRIPT
			event_bus.stage_cleared.emit()

	func set_outcome(victory: bool) -> void:
		outcome_calls += 1
		is_victory = victory


var _event_bus: EVENT_BUS_SCRIPT
var _failures: int = 0
var _scene_entries: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_event_bus = root.get_node("EventBus") as EVENT_BUS_SCRIPT
	await _test_session_flow()
	await _test_controller_reentry()
	if _failures == 0:
		print("SYS-01 PASS")
	quit(0 if _failures == 0 else 1)


func _test_session_flow() -> void:
	var controller: SessionController = _add_controller()
	await process_frame
	var menu: FixtureScene = _expect_scene(controller, &"MainMenu")
	if menu == null:
		return

	_event_bus.stage_cleared.emit()
	_event_bus.game_over.emit()
	await process_frame
	_expect(is_instance_valid(menu) and menu.get_parent() == controller, "Menu ignores terminal signals")

	menu.play_requested.emit()
	menu.play_requested.emit()
	await process_frame
	var stage: FixtureScene = _expect_scene(controller, &"Stage")
	if stage == null:
		return
	var stage_id: int = stage.get_instance_id()
	stage.progress = 42

	_event_bus.stage_cleared.emit()
	_event_bus.stage_cleared.emit()
	_event_bus.game_over.emit()
	await process_frame
	var outcome: FixtureScene = _expect_outcome(controller, true)
	if outcome == null:
		return
	_expect(not is_instance_id_valid(stage_id), "Stage instance is freed after victory")

	_event_bus.game_over.emit()
	_event_bus.stage_cleared.emit()
	await process_frame
	_expect(is_instance_valid(outcome) and outcome.get_parent() == controller, "Outcome ignores terminal signals")
	if not is_instance_valid(outcome):
		return

	outcome.restart_requested.emit()
	outcome.restart_requested.emit()
	outcome.main_menu_requested.emit()
	await process_frame
	stage = _expect_scene(controller, &"Stage")
	if stage == null:
		return
	_expect(stage.get_instance_id() != stage_id and stage.progress == 0, "Victory restart creates a fresh stage")
	stage_id = stage.get_instance_id()
	stage.progress = 7

	_event_bus.game_over.emit()
	_event_bus.game_over.emit()
	_event_bus.stage_cleared.emit()
	await process_frame
	outcome = _expect_outcome(controller, false)
	if outcome == null:
		return
	_expect(not is_instance_id_valid(stage_id), "Stage instance is freed after defeat")

	outcome.restart_requested.emit()
	await process_frame
	stage = _expect_scene(controller, &"Stage")
	if stage == null:
		return
	_expect(stage.get_instance_id() != stage_id and stage.progress == 0, "Defeat restart creates a fresh stage")

	_event_bus.stage_cleared.emit()
	await process_frame
	outcome = _expect_outcome(controller, true)
	if outcome == null:
		return
	outcome.main_menu_requested.emit()
	outcome.restart_requested.emit()
	await process_frame
	menu = _expect_scene(controller, &"MainMenu")
	if menu == null:
		return
	menu.play_requested.emit()
	await process_frame
	if _expect_scene(controller, &"Stage") == null:
		return
	_event_bus.game_over.emit()
	await process_frame
	outcome = _expect_outcome(controller, false)
	if outcome == null:
		return
	outcome.main_menu_requested.emit()
	await process_frame
	_expect_scene(controller, &"MainMenu")
	var expected_entries: Array[StringName] = [
		&"MainMenu", &"Stage", &"OutcomeScreen", &"Stage", &"OutcomeScreen",
		&"Stage", &"OutcomeScreen", &"MainMenu", &"Stage", &"OutcomeScreen", &"MainMenu",
	]
	_expect(_scene_entries == expected_entries, "Exactly one scene entry per accepted request")
	controller.queue_free()
	await process_frame


func _test_controller_reentry() -> void:
	var controller: SessionController = _add_controller(true)
	await process_frame
	var menu: FixtureScene = _expect_scene(controller, &"MainMenu")
	if menu == null:
		return

	menu.play_requested.emit()
	root.remove_child(controller)
	await process_frame
	_expect(controller.get_child(0) == menu, "Deferred request does not replace a scene after controller exits")
	root.add_child(controller)
	_expect(_event_bus.stage_cleared.get_connections().size() == 1, "One victory connection after re-entry")
	_expect(_event_bus.game_over.get_connections().size() == 1, "One defeat connection after re-entry")
	menu.play_requested.emit()
	await process_frame
	_expect_outcome(controller, true)

	controller.queue_free()
	await process_frame
	_expect(_event_bus.stage_cleared.get_connections().is_empty(), "Victory connection is removed on exit")
	_expect(_event_bus.game_over.get_connections().is_empty(), "Defeat connection is removed on exit")


func _add_controller(clear_on_ready: bool = false) -> SessionController:
	var controller: SessionController = SessionController.new()
	controller.main_menu_scene = _pack_scene(&"MainMenu")
	controller.gameplay_scene = _pack_scene(&"Stage", clear_on_ready)
	controller.outcome_scene = _pack_scene(&"OutcomeScreen")
	controller.child_entered_tree.connect(_record_scene_entry)
	root.add_child(controller)
	return controller


func _record_scene_entry(scene: Node) -> void:
	_scene_entries.append(scene.name)


func _pack_scene(scene_name: StringName, clear_on_ready: bool = false) -> PackedScene:
	var scene: FixtureScene = FixtureScene.new()
	scene.name = scene_name
	scene.clear_on_ready = clear_on_ready
	var packed_scene: PackedScene = PackedScene.new()
	_expect(packed_scene.pack(scene) == OK, "Pack %s" % scene_name)
	scene.free()
	return packed_scene


func _expect_scene(controller: SessionController, scene_name: StringName) -> FixtureScene:
	_expect(controller.get_child_count() == 1, "Exactly one active scene for %s" % scene_name)
	if controller.get_child_count() != 1:
		return null
	var scene: FixtureScene = controller.get_child(0) as FixtureScene
	if scene == null or scene.name != scene_name:
		_expect(false, "Expected %s, got %s" % [scene_name, controller.get_child(0).name])
		return null
	return scene


func _expect_outcome(controller: SessionController, victory: bool) -> FixtureScene:
	var outcome: FixtureScene = _expect_scene(controller, &"OutcomeScreen")
	if outcome != null:
		_expect(outcome.outcome_calls == 1 and outcome.is_victory == victory,
			"One %s outcome" % ("victory" if victory else "defeat"))
	return outcome


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("SYS-01 FAIL: " + message)
