extends SceneTree

const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")


class ScreenFixture extends Node:
	@warning_ignore("unused_signal")
	signal play_requested()
	@warning_ignore("unused_signal")
	signal restart_requested()
	@warning_ignore("unused_signal")
	signal main_menu_requested()

	var outcome_calls: int = 0
	var is_victory: bool = false

	func set_outcome(victory: bool) -> void:
		outcome_calls += 1
		is_victory = victory


class StageFixture extends Node2D:
	@warning_ignore("unused_signal")
	signal pause_requested()

	var movement_steps: int = 0
	var drawing_events: int = 0
	var enemy_attacks: int = 0
	var gameplay_deadlines: int = 0
	var spell_casts: int = 0
	var pause_preparations: int = 0
	var allow_pause: bool = true
	var unfinished_stroke: bool = true
	var prepared_while_paused: bool = false

	func _ready() -> void:
		var attack_timer: Timer = Timer.new()
		attack_timer.wait_time = 0.05
		attack_timer.timeout.connect(_attack)
		add_child(attack_timer)
		attack_timer.start()
		get_tree().create_timer(0.3, false).timeout.connect(_finish_deadline)

	func _physics_process(_delta: float) -> void:
		movement_steps += 1

	func _unhandled_input(event: InputEvent) -> void:
		var key_event: InputEventKey = event as InputEventKey
		if key_event != null and key_event.keycode == KEY_F8 and key_event.pressed:
			drawing_events += 1
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event != null and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			if not mouse_event.pressed and unfinished_stroke:
				unfinished_stroke = false
				spell_casts += 1

	func prepare_for_pause() -> bool:
		pause_preparations += 1
		prepared_while_paused = get_tree().paused
		if not allow_pause:
			return false
		unfinished_stroke = false
		return true

	func _attack() -> void:
		enemy_attacks += 1

	func _finish_deadline() -> void:
		gameplay_deadlines += 1


class PauseMenuFixture extends Control:
	signal resume_requested()
	@warning_ignore("unused_signal")
	signal main_menu_requested()
	@warning_ignore("unused_signal")
	signal restart_requested()

	var process_frames: int = 0
	var resume_button: Button

	func _ready() -> void:
		resume_button = Button.new()
		resume_button.text = "Resume"
		resume_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		resume_button.pressed.connect(_resume)
		add_child(resume_button)
		resume_button.grab_focus()

	func _process(_delta: float) -> void:
		process_frames += 1

	func _resume() -> void:
		resume_requested.emit()


var _bus: EVENT_BUS_SCRIPT
var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_bus = root.get_node(^"EventBus") as EVENT_BUS_SCRIPT
	await _test_pause_and_resume()
	await _test_paused_transitions()
	await _test_external_exit()
	if _failures == 0:
		print("SYS-04 PAUSE PASS (%d checks)" % _checks)
	quit(0 if _failures == 0 else 1)


func _test_pause_and_resume() -> void:
	var controller: SessionController = _create_controller()
	await _frames(2)
	controller.request_pause()
	await _frames(2)
	_expect(not paused, "Pause requested from Main Menu does nothing")
	var stage: StageFixture = await _start(controller)
	stage.allow_pause = false
	stage.pause_requested.emit()
	await _frames(2)
	_expect(not paused and stage.unfinished_stroke, "Declined preparation leaves the session running")
	stage.allow_pause = true
	_push_drawing_input()
	_expect(stage.drawing_events == 1, "Gameplay receives drawing input before pause")

	stage.pause_requested.emit()
	stage.pause_requested.emit()
	await _frames(2)
	var menu: PauseMenuFixture = controller.get_node_or_null(^"PauseMenu") as PauseMenuFixture
	_expect(paused and menu != null and controller.get_child_count() == 2, "Duplicate pause requests create one menu")
	if menu == null:
		controller.queue_free()
		await _frames(2)
		return
	_expect(stage.pause_preparations == 2 and not stage.prepared_while_paused and not stage.unfinished_stroke,
		"Preparation cancels the gesture once before entering pause")
	var movement_before: int = stage.movement_steps
	var attacks_before: int = stage.enemy_attacks
	var deadlines_before: int = stage.gameplay_deadlines
	var menu_frames_before: int = menu.process_frames
	_push_drawing_input()
	_push_mouse_release()
	await _frames(25)
	_expect(stage.movement_steps == movement_before and stage.drawing_events == 1, "Pause freezes movement and drawing input")
	_expect(stage.enemy_attacks == attacks_before and stage.gameplay_deadlines == deadlines_before,
		"Pause freezes the attack Timer and gameplay SceneTreeTimer")
	_expect(menu.process_frames > menu_frames_before and root.gui_get_focus_owner() == menu.resume_button,
		"Pause menu processes and owns keyboard focus while paused")
	var activate: InputEventAction = InputEventAction.new()
	activate.action = &"ui_accept"
	activate.pressed = true
	root.push_input(activate)
	activate.pressed = false
	root.push_input(activate)
	await _frames(2)
	_expect(not paused and not is_instance_valid(menu), "Keyboard activates the real Resume button and closes the menu")

	_push_drawing_input()
	_push_mouse_release()
	await _frames(25)
	_expect(stage.movement_steps > movement_before and stage.drawing_events == 2,
		"Resume restores gameplay processing and input")
	_expect(stage.enemy_attacks > attacks_before and stage.gameplay_deadlines > deadlines_before,
		"Both timers resume")
	_expect(stage.spell_casts == 0, "Releasing across pause and resume does not cast the discarded gesture")
	controller.queue_free()
	await _frames(2)


func _test_paused_transitions() -> void:
	var controller: SessionController = _create_controller()
	await _frames(2)
	var stage: StageFixture = await _start(controller)
	var stage_id: int = stage.get_instance_id()
	var menu: PauseMenuFixture = await _pause_stage(controller, stage)
	menu.restart_requested.emit()
	menu.main_menu_requested.emit()
	menu.resume_requested.emit()
	_bus.game_over.emit()
	await _frames(2)
	stage = controller.get_node_or_null(^"Stage") as StageFixture
	_expect(not paused and stage != null and stage.get_instance_id() != stage_id and controller.get_child_count() == 1,
		"Paused restart accepts only the first request and starts a fresh unpaused stage")

	menu = await _pause_stage(controller, stage)
	menu.main_menu_requested.emit()
	menu.restart_requested.emit()
	await _frames(2)
	_expect(not paused and controller.has_node(^"MainMenu") and controller.get_child_count() == 1,
		"Paused return to Main Menu clears pause and rejects a duplicate transition")

	for victory: bool in [true, false]:
		if victory:
			stage = await _start(controller)
		menu = await _pause_stage(controller, stage)
		if victory:
			_bus.stage_cleared.emit()
			_bus.game_over.emit()
		else:
			# A stage can queue deletion before publishing its terminal event.
			stage.queue_free()
			_bus.game_over.emit()
			_bus.stage_cleared.emit()
		menu.resume_requested.emit()
		await _frames(2)
		var outcome: ScreenFixture = controller.get_node_or_null(^"OutcomeScreen") as ScreenFixture
		_expect(not paused and outcome != null and outcome.is_victory == victory and outcome.outcome_calls == 1
			and controller.get_child_count() == 1, "One outcome replaces a paused session")
		outcome.restart_requested.emit()
		await _frames(2)
		stage = controller.get_node_or_null(^"Stage") as StageFixture
		_expect(not paused and stage != null and stage.unfinished_stroke, "Outcome restart has fresh unpaused state")
	controller.queue_free()
	await _frames(2)


func _test_external_exit() -> void:
	var controller: SessionController = _create_controller()
	await _frames(2)
	var stage: StageFixture = await _start(controller)
	var menu: PauseMenuFixture = await _pause_stage(controller, stage)
	menu.queue_free()
	await _frames(2)
	_expect(not paused and is_instance_valid(stage), "Unexpected menu removal releases the session pause")
	menu = await _pause_stage(controller, stage)
	stage.queue_free()
	await _frames(2)
	_expect(not paused and not is_instance_valid(menu), "Stage exit frees the overlay and releases pause")
	controller.queue_free()

	controller = _create_controller()
	await _frames(2)
	stage = await _start(controller)
	await _pause_stage(controller, stage)
	controller.queue_free()
	await _frames(2)
	_expect(not paused, "Controller exit clears its pause")
	_expect(_bus.stage_cleared.get_connections().is_empty() and _bus.game_over.get_connections().is_empty(),
		"Controller exit removes both terminal signal connections")


func _create_controller() -> SessionController:
	var controller: SessionController = SessionController.new()
	controller.main_menu_scene = _pack(ScreenFixture.new(), &"MainMenu")
	controller.gameplay_scene = _pack(StageFixture.new(), &"Stage")
	controller.outcome_scene = _pack(ScreenFixture.new(), &"OutcomeScreen")
	controller.pause_menu_scene = _pack(PauseMenuFixture.new(), &"PauseMenu")
	root.add_child(controller)
	return controller


func _pack(scene: Node, scene_name: StringName) -> PackedScene:
	scene.name = scene_name
	var result: PackedScene = PackedScene.new()
	_expect(result.pack(scene) == OK, "Pack %s fixture" % scene_name)
	scene.free()
	return result


func _start(controller: SessionController) -> StageFixture:
	var menu: ScreenFixture = controller.get_node(^"MainMenu") as ScreenFixture
	menu.play_requested.emit()
	await _frames(2)
	return controller.get_node(^"Stage") as StageFixture


func _pause_stage(controller: SessionController, stage: StageFixture) -> PauseMenuFixture:
	stage.pause_requested.emit()
	await _frames(2)
	return controller.get_node(^"PauseMenu") as PauseMenuFixture


func _push_drawing_input() -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_F8
	event.pressed = true
	root.push_input(event)


func _push_mouse_release() -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(500.0, 350.0)
	root.push_input(event)


func _frames(count: int) -> void:
	for frame: int in range(count):
		await process_frame


func _expect(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("SYS-04 FAIL: " + description)
