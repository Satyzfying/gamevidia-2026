class_name HudBinding
extends Node
## Caches display values from EventBus for one stage. Treat the fields as read-only.
## Connect state_changed and read the fields once when the HUD view is ready.

signal state_changed()

enum Phase { UNKNOWN, PLAYER, ENEMY }

const EVENT_BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")

## A maximum of zero means that the meter is unavailable.
var current_hp: int = 0
var max_hp: int = 0
var current_ult_points: int = 0
var max_ult_points: int = 0
## Cached HP of the active target. Zero when no living Enemy is selected.
var target_current_hp: int = 0
var target_max_hp: int = 0
var phase: Phase = Phase.UNKNOWN
var target: Node2D:
	get:
		return _target

var _event_bus: EVENT_BUS_SCRIPT
var _target: Node2D
var _target_hp_callable: Callable = Callable()


func _enter_tree() -> void:
	_event_bus = get_node_or_null("/root/EventBus") as EVENT_BUS_SCRIPT
	if _event_bus == null:
		return
	# Subscribe on entry so a later sibling can publish during its own entry or ready.
	_event_bus.player_hp_changed.connect(_on_player_hp_changed)
	_event_bus.ult_bar_changed.connect(_on_ult_bar_changed)
	_event_bus.phase_changed.connect(_on_phase_changed)
	_event_bus.target_switched.connect(_set_target)
	_event_bus.enemy_defeated.connect(_on_enemy_defeated)


func _exit_tree() -> void:
	if is_instance_valid(_event_bus):
		_event_bus.player_hp_changed.disconnect(_on_player_hp_changed)
		_event_bus.ult_bar_changed.disconnect(_on_ult_bar_changed)
		_event_bus.phase_changed.disconnect(_on_phase_changed)
		_event_bus.target_switched.disconnect(_set_target)
		_event_bus.enemy_defeated.disconnect(_on_enemy_defeated)
	_event_bus = null
	_disconnect_target()
	current_hp = 0
	max_hp = 0
	current_ult_points = 0
	max_ult_points = 0
	target_current_hp = 0
	target_max_hp = 0
	phase = Phase.UNKNOWN


func _on_player_hp_changed(hp: int, hp_limit: int) -> void:
	var display_max: int = maxi(0, hp_limit)
	var display_hp: int = clampi(hp, 0, display_max)
	if current_hp == display_hp and max_hp == display_max:
		return
	current_hp = display_hp
	max_hp = display_max
	state_changed.emit()


func _on_ult_bar_changed(points: int, points_limit: int) -> void:
	var display_max: int = maxi(0, points_limit)
	var display_points: int = clampi(points, 0, display_max)
	if current_ult_points == display_points and max_ult_points == display_max:
		return
	current_ult_points = display_points
	max_ult_points = display_max
	state_changed.emit()


func _on_phase_changed(is_player_turn: bool) -> void:
	var next_phase: Phase = Phase.PLAYER if is_player_turn else Phase.ENEMY
	if phase == next_phase:
		return
	phase = next_phase
	state_changed.emit()


func _set_target(next_target: Node2D) -> void:
	if not is_instance_valid(next_target) or not next_target.is_inside_tree() or next_target.is_queued_for_deletion():
		next_target = null
	if next_target == _target:
		return
	_disconnect_target()
	_target = next_target
	if _target != null:
		_target.tree_exiting.connect(_on_target_exiting)
		_cache_target_hp()
		if _target.has_signal(&"hp_changed"):
			_target_hp_callable = _on_target_hp_changed.bind(_target)
			var hp_signal: Signal = Signal(_target, &"hp_changed")
			if not hp_signal.is_connected(_target_hp_callable):
				hp_signal.connect(_target_hp_callable)
	state_changed.emit()


## Copies a reactive target's current values so a view can read them immediately.
## Targets without the HP signal or fields (e.g. test doubles) cache 0 / 0.
func _cache_target_hp() -> void:
	if _target == null or not _target.has_signal(&"hp_changed"):
		target_current_hp = 0
		target_max_hp = 0
		return
	var max_value: Variant = _target.get(&"max_hp")
	var current_value: Variant = _target.get(&"current_hp")
	if max_value == null or current_value == null:
		target_current_hp = 0
		target_max_hp = 0
		return
	target_max_hp = maxi(0, int(max_value))
	target_current_hp = clampi(int(current_value), 0, target_max_hp)


func _on_target_hp_changed(hp: int, hp_limit: int, target: Node2D) -> void:
	# Ignore stale callbacks from a target that is no longer selected.
	if target != _target or not is_instance_valid(target):
		return
	var display_max: int = maxi(0, hp_limit)
	var display_hp: int = clampi(hp, 0, display_max)
	if target_current_hp == display_hp and target_max_hp == display_max:
		return
	target_current_hp = display_hp
	target_max_hp = display_max
	state_changed.emit()


func _on_enemy_defeated(enemy: Node2D) -> void:
	if enemy == _target:
		_set_target(null)


func _on_target_exiting() -> void:
	_set_target(null)


func _disconnect_target() -> void:
	if is_instance_valid(_target):
		if _target.tree_exiting.is_connected(_on_target_exiting):
			_target.tree_exiting.disconnect(_on_target_exiting)
		if _target_hp_callable.is_valid() and _target.has_signal(&"hp_changed"):
			var hp_signal: Signal = Signal(_target, &"hp_changed")
			if hp_signal.is_connected(_target_hp_callable):
				hp_signal.disconnect(_target_hp_callable)
	_target = null
	_target_hp_callable = Callable()
	target_current_hp = 0
	target_max_hp = 0
