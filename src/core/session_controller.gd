class_name SessionController
extends Node

enum State { MAIN_MENU, PLAYING, VICTORY, GAME_OVER }

const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")

@export var main_menu_scene: PackedScene
@export var gameplay_scene: PackedScene
@export var outcome_scene: PackedScene

var _event_bus: EVENT_BUS_SCRIPT
var _state: State = State.MAIN_MENU
var _active_scene: Node
var _transition_pending: bool = false


func _enter_tree() -> void:
	_event_bus = get_node("/root/EventBus") as EVENT_BUS_SCRIPT
	_event_bus.stage_cleared.connect(_on_stage_cleared)
	_event_bus.game_over.connect(_on_game_over)
	if not is_instance_valid(_active_scene):
		_request_transition(State.MAIN_MENU)


func _exit_tree() -> void:
	_event_bus.stage_cleared.disconnect(_on_stage_cleared)
	_event_bus.game_over.disconnect(_on_game_over)
	_event_bus = null


func _on_stage_cleared() -> void:
	_request_outcome(State.VICTORY)


func _on_game_over() -> void:
	_request_outcome(State.GAME_OVER)


func _request_outcome(outcome: State) -> void:
	if _state == State.PLAYING and is_instance_valid(_active_scene) and _active_scene.is_inside_tree():
		_request_transition(outcome)


func _on_screen_requested(screen: Node, next_state: State) -> void:
	if screen == _active_scene:
		_request_transition(next_state)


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

	if is_instance_valid(_active_scene):
		remove_child(_active_scene)
		_active_scene.queue_free()

	_active_scene = next_scene
	_state = next_state
	# The incoming stage can report an outcome as soon as it enters the tree.
	_transition_pending = false
	add_child(next_scene)
	if next_state == State.VICTORY or next_state == State.GAME_OVER:
		next_scene.call(&"set_outcome", next_state == State.VICTORY)


func _instantiate_scene(next_state: State) -> Node:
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
			Signal(scene, &"play_requested").connect(_on_screen_requested.bind(scene, State.PLAYING))
		State.VICTORY, State.GAME_OVER:
			if not (scene.has_signal(&"restart_requested") and scene.has_signal(&"main_menu_requested")
					and scene.has_method(&"set_outcome")):
				push_error("Outcome root must expose restart_requested(), main_menu_requested(), and set_outcome().")
				scene.free()
				return null
			Signal(scene, &"restart_requested").connect(_on_screen_requested.bind(scene, State.PLAYING))
			Signal(scene, &"main_menu_requested").connect(_on_screen_requested.bind(scene, State.MAIN_MENU))

	return scene
