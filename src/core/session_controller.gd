class_name SessionController
extends Node

enum State { MAIN_MENU, PLAYING, VICTORY, GAME_OVER, OPENING }

signal state_changed(state: State)
signal menu_action_taken()

const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
const DAYTIME_SESSION_PATH: String = "res://src/levels/daytime_session.tscn"

@export var main_menu_scene: PackedScene
@export var gameplay_scene: PackedScene
@export var outcome_scene: PackedScene
## Optional overlay whose root emits resume_requested and main_menu_requested.
@export var pause_menu_scene: PackedScene

var _event_bus: EVENT_BUS_SCRIPT
var _state: State = State.MAIN_MENU
var _active_scene: Node
var _pause_menu: Node
var _guide_stage: Node
var _transition_pending: bool = false
var _has_started_gameplay: bool = false
var _opening_lines: Array[DialogueLine] = []
var _ending_lines: Array[DialogueLine] = []


func _enter_tree() -> void:
	if not is_node_ready() and scene_file_path == DAYTIME_SESSION_PATH:
		_opening_lines = DaytimeStory.opening_lines()
		_ending_lines = DaytimeStory.ending_lines()
	_event_bus = get_node("/root/EventBus") as EVENT_BUS_SCRIPT
	_event_bus.stage_cleared.connect(_on_stage_cleared)
	_event_bus.game_over.connect(_on_game_over)
	if not is_instance_valid(_active_scene):
		_request_transition(State.MAIN_MENU)


func _exit_tree() -> void:
	_close_controls_guide()
	_close_pause_menu()
	_event_bus.stage_cleared.disconnect(_on_stage_cleared)
	_event_bus.game_over.disconnect(_on_game_over)
	_event_bus = null


## The active gameplay wrapper must confirm it is safe to suspend.
func request_pause() -> void:
	var stage: Node = _get_active_gameplay()
	if stage != null:
		_open_pause_menu.call_deferred(stage.get_instance_id())


func _on_controls_guide_requested(stage: Node) -> void:
	if stage == _guide_stage:
		if not _transition_pending:
			_close_controls_guide()
		return
	if not _prepare_gameplay_pause(stage):
		return
	_guide_stage = stage
	get_tree().paused = true
	stage.call(&"set_controls_guide_open", true)


func _close_controls_guide() -> void:
	if not is_instance_valid(_guide_stage):
		return
	var stage: Node = _guide_stage
	_guide_stage = null
	stage.call(&"set_controls_guide_open", false)
	get_tree().paused = false


func _prepare_gameplay_pause(stage: Node) -> bool:
	if _transition_pending or not is_inside_tree() or is_queued_for_deletion() or get_tree().paused:
		return false
	if stage == null or stage != _get_active_gameplay() or not stage.has_method(&"prepare_for_pause"):
		return false
	# Preparing can synchronously report an outcome.
	var prepared: Variant = stage.call(&"prepare_for_pause")
	if not (prepared is bool and prepared) or _get_active_gameplay() != stage or _transition_pending:
		return false
	return is_inside_tree() and not is_queued_for_deletion() and not get_tree().paused


func _on_stage_pause_requested(stage: Node) -> void:
	if stage == _active_scene and not _transition_pending:
		menu_action_taken.emit()
		request_pause()


func _open_pause_menu(stage_id: int) -> void:
	if _transition_pending or is_instance_valid(_pause_menu) or not is_inside_tree() or is_queued_for_deletion():
		return
	if get_tree().paused or pause_menu_scene == null or not pause_menu_scene.can_instantiate():
		return

	var stage: Node = _get_active_gameplay()
	if stage == null or stage.get_instance_id() != stage_id or not stage.has_method(&"prepare_for_pause"):
		return

	var menu: Node = pause_menu_scene.instantiate()
	if not menu.has_signal(&"resume_requested") or not menu.has_signal(&"main_menu_requested"):
		push_error("Pause menu root must expose resume_requested() and main_menu_requested().")
		menu.free()
		return

	if not _prepare_gameplay_pause(stage):
		menu.free()
		return

	stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	menu.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	Signal(menu, &"resume_requested").connect(_on_pause_resume_requested.bind(menu))
	Signal(menu, &"main_menu_requested").connect(_on_pause_transition_requested.bind(menu, State.MAIN_MENU))
	if menu.has_signal(&"restart_requested"):
		Signal(menu, &"restart_requested").connect(_on_pause_transition_requested.bind(menu, State.PLAYING))
	menu.tree_exiting.connect(_on_pause_menu_exiting.bind(menu), CONNECT_ONE_SHOT)
	_pause_menu = menu
	get_tree().paused = true
	if _pause_menu == menu:
		add_child(menu)


func _on_pause_resume_requested(menu: Node) -> void:
	if menu == _pause_menu and not _transition_pending:
		menu_action_taken.emit()
		_close_pause_menu()


func _on_pause_transition_requested(menu: Node, next_state: State) -> void:
	if menu == _pause_menu and not _transition_pending:
		menu_action_taken.emit()
		_request_transition(next_state)


func _on_pause_menu_exiting(menu: Node) -> void:
	if menu == _pause_menu:
		_pause_menu = null
		get_tree().paused = false


func _on_gameplay_exiting(stage: Node) -> void:
	if stage == _active_scene:
		_close_controls_guide()
		_close_pause_menu()


func _close_pause_menu() -> void:
	if not is_instance_valid(_pause_menu):
		return

	var menu: Node = _pause_menu
	_pause_menu = null
	menu.process_mode = Node.PROCESS_MODE_DISABLED
	menu.queue_free()
	get_tree().paused = false


func _get_active_gameplay() -> Node:
	if _state == State.PLAYING and is_instance_valid(_active_scene):
		if _active_scene.is_inside_tree() and not _active_scene.is_queued_for_deletion():
			return _active_scene
	return null


func _on_stage_cleared() -> void:
	_request_outcome(State.VICTORY)


func _on_game_over() -> void:
	_request_outcome(State.GAME_OVER)


func _request_outcome(outcome: State) -> void:
	if _state == State.PLAYING and is_instance_valid(_active_scene) and _active_scene.is_inside_tree():
		_request_transition(outcome)


func _on_screen_requested(screen: Node, next_state: State) -> void:
	if screen == _active_scene and not _transition_pending:
		menu_action_taken.emit()
		_request_transition(next_state)


func _on_quit_requested(screen: Node) -> void:
	if screen == _active_scene and is_inside_tree() and _state == State.MAIN_MENU and not _transition_pending:
		get_tree().quit()


func _on_opening_completed(_skipped: bool, opening: DialogueOverlay) -> void:
	if opening == _active_scene and _state == State.OPENING:
		_request_transition(State.PLAYING)


func _on_victory_intro_completed(outcome: OutcomeScreen) -> void:
	_show_ending.call_deferred(outcome)


func _show_ending(outcome: OutcomeScreen) -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(outcome):
		return
	if _state != State.VICTORY or outcome != _active_scene or not outcome.is_inside_tree():
		return
	var ending: DialogueOverlay = DialogueOverlay.new()
	ending.name = &"EndingDialogue"
	outcome.add_child(ending)
	ending.sequence.sequence_completed.connect(_on_ending_completed.bind(outcome, ending), CONNECT_ONE_SHOT)
	ending.start(_ending_lines)


func _on_ending_completed(_skipped: bool, outcome: OutcomeScreen, ending: DialogueOverlay) -> void:
	if is_instance_valid(outcome) and outcome == _active_scene and is_inside_tree() and not is_queued_for_deletion():
		ending.queue_free()
		outcome.set_navigation_blocked(false)


func _request_transition(next_state: State) -> void:
	if _transition_pending or not is_inside_tree() or is_queued_for_deletion():
		return
	# Latch before deferring so only the first request can replace this scene.
	_transition_pending = true
	_apply_transition.call_deferred(next_state)


func _apply_transition(next_state: State) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		_transition_pending = false
		return

	var next_scene: Node = _instantiate_scene(next_state)
	if next_scene == null:
		_transition_pending = false
		return

	_close_controls_guide()
	_close_pause_menu()
	if is_instance_valid(_active_scene) and _active_scene.get_parent() == self:
		remove_child(_active_scene)
		_active_scene.queue_free()

	_active_scene = next_scene
	_state = next_state
	# The incoming stage can report an outcome as soon as it enters the tree.
	_transition_pending = false
	add_child(next_scene)
	if next_state == State.OPENING:
		(next_scene as DialogueOverlay).start(_opening_lines)
	elif (next_state == State.VICTORY or next_state == State.GAME_OVER) and not next_scene is OutcomeScreen:
		next_scene.call(&"set_outcome", next_state == State.VICTORY)
	state_changed.emit(_state)


func _instantiate_scene(next_state: State) -> Node:
	if next_state == State.OPENING:
		var opening: DialogueOverlay = DialogueOverlay.new()
		opening.name = &"OpeningDialogue"
		opening.reveal_backdrop = DaytimeStory.PAINTED_WORLD
		opening.reveal_line_index = DaytimeStory.FIRST_PAINTED_LINE
		opening.sequence.sequence_completed.connect(_on_opening_completed.bind(opening), CONNECT_ONE_SHOT)
		return opening

	var packed_scene: PackedScene
	match next_state:
		State.MAIN_MENU:
			packed_scene = main_menu_scene
		State.PLAYING:
			packed_scene = gameplay_scene
		State.VICTORY, State.GAME_OVER:
			packed_scene = outcome_scene

	if packed_scene == null or not packed_scene.can_instantiate():
		push_error("SessionController needs a PackedScene for %s." % State.keys()[next_state])
		return null

	var scene: Node = packed_scene.instantiate()
	match next_state:
		State.MAIN_MENU:
			if not scene.has_signal(&"play_requested"):
				push_error("Main menu root must expose play_requested().")
				scene.free()
				return null
			var start_state: State = State.PLAYING if _opening_lines.is_empty() else State.OPENING
			Signal(scene, &"play_requested").connect(_on_screen_requested.bind(scene, start_state))
			if scene.has_signal(&"quit_requested"):
				Signal(scene, &"quit_requested").connect(_on_quit_requested.bind(scene))
		State.PLAYING:
			if scene.has_method(&"set_intro_tutorial_enabled"):
				scene.call(&"set_intro_tutorial_enabled", not _has_started_gameplay)
			_has_started_gameplay = true
			if scene.has_signal(&"pause_requested"):
				Signal(scene, &"pause_requested").connect(_on_stage_pause_requested.bind(scene))
			if scene.has_signal(&"controls_guide_requested") and scene.has_method(&"set_controls_guide_open"):
				Signal(scene, &"controls_guide_requested").connect(_on_controls_guide_requested.bind(scene))
			scene.tree_exiting.connect(_on_gameplay_exiting.bind(scene))
		State.VICTORY, State.GAME_OVER:
			if not (scene.has_signal(&"restart_requested") and scene.has_signal(&"main_menu_requested")
					and scene.has_method(&"set_outcome")):
				push_error("Outcome root must expose restart_requested(), main_menu_requested(), and set_outcome().")
				scene.free()
				return null
			Signal(scene, &"restart_requested").connect(_on_screen_requested.bind(scene, State.PLAYING))
			Signal(scene, &"main_menu_requested").connect(_on_screen_requested.bind(scene, State.MAIN_MENU))
			var outcome: OutcomeScreen = scene as OutcomeScreen
			if outcome != null:
				var victory: bool = next_state == State.VICTORY
				outcome.set_outcome(victory)
				if victory and not _ending_lines.is_empty():
					outcome.set_navigation_blocked(true)
					outcome.intro_completed.connect(_on_victory_intro_completed.bind(outcome), CONNECT_ONE_SHOT)

	return scene
