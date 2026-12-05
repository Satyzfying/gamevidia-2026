class_name TargetSelector
extends Node

## TargetSelector.gd — Dev 1 (Core Gameplay): Ace Combat style lock-on.
##
## Locks onto the nearest live enemy within range and holds that lock until it
## is lost. Pressing [member toggle_action] cycles to the next nearest target.
##
## The behaviour that makes it feel like Ace Combat rather than "nearest enemy
## every frame":
##   - Acquisition is nearest-first.
##   - The lock is sticky. A target that becomes marginally closer does not
##     steal the lock; only an explicit cycle, death, or leaving range changes
##     it. Without this the reticle flickers between equidistant enemies.
##   - Losing the lock auto-acquires the next nearest, so the player is rarely
##     left with no target mid-fight.
##   - Cycling wraps around the candidate list rather than stopping at the end.
##
## Candidates are any node in the `enemies` group with a live Enemy script. The
## selector is a child of the player and measures distance from its parent.

## Emitted when the locked target changes. [param target] is null when the lock
## is released.
signal target_changed(target: Node2D)
## Emitted when the player's cycle action changes an existing lock.
signal target_cycled()

@export_group("Lock")
## Furthest distance an enemy can be locked at, in pixels.
@export var max_lock_range: float = 1200.0
## Width of the forward arc a target must be inside, in degrees. 360 disables
## the arc and lets the player lock in any direction. Lower values are closer
## to Ace Combat, but the player's facing follows movement, so a narrow arc
## makes the lock flicker while strafing.
@export_range(0.0, 360.0, 1.0) var facing_cone_degrees: float = 360.0
## Re-acquire automatically when the current target is lost.
@export var auto_acquire: bool = true
## Input action that cycles the lock.
@export var toggle_action: StringName = &"toggle_target"

## Currently locked enemy, or null.
var current_target: Node2D
## When false, the toggle action is ignored.
var input_enabled: bool = true

var _last_emitted_id: int = -1


func _enter_tree() -> void:
	EventBus.enemy_defeated.connect(_on_enemy_defeated)


func _exit_tree() -> void:
	EventBus.enemy_defeated.disconnect(_on_enemy_defeated)
	current_target = null
	_last_emitted_id = -1


func _process(_delta: float) -> void:
	# Validation is cheap (a handful of enemies) and keeps the lock honest when
	# an enemy is freed by something other than die(), e.g. scene reload.
	_validate()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event.is_action_pressed(toggle_action):
		var previous_target: Node2D = current_target
		cycle_target()
		if is_instance_valid(previous_target) and is_instance_valid(current_target) and current_target != previous_target:
			target_cycled.emit()
		get_viewport().set_input_as_handled()


## Locks the nearest eligible enemy, or clears the lock if there is none.
func acquire_nearest() -> void:
	if is_inside_tree() and not is_queued_for_deletion():
		_set_target(_nearest(_candidates()))


## Moves the lock to the next candidate in nearest-first order, wrapping around.
## Acquires the nearest target when nothing is locked.
func cycle_target() -> void:
	var candidates: Array[Node2D] = _candidates()
	if candidates.is_empty():
		_set_target(null)
		return

	var index: int = candidates.find(current_target) if is_instance_valid(current_target) else -1
	_set_target(candidates[(index + 1) % candidates.size()])


## Releases the lock without acquiring a replacement.
func clear_target() -> void:
	_set_target(null)


## Live, in-range enemies sorted nearest-first. Exposed for debug views.
func get_candidates() -> Array[Node2D]:
	return _candidates()


## True when [param target] is alive, in range, and inside the facing arc.
func is_eligible(target: Node2D) -> bool:
	if not is_instance_valid(target) or not target is Enemy:
		return false
	if not target.is_inside_tree() or target.is_queued_for_deletion() or not target.is_in_group(&"enemies"):
		return false
	if not (target as Enemy).is_alive:
		return false
	if origin().distance_to(target.global_position) > max_lock_range:
		return false
	return _inside_arc(target)


## Origin used for distance and arc tests. The selector rides on the player.
func origin() -> Vector2:
	var owner_node: Node2D = get_parent() as Node2D
	return owner_node.global_position if owner_node != null else Vector2.ZERO


## Direction the player is facing, used for [member facing_cone_degrees].
func facing() -> Vector2:
	var owner_node: Node2D = get_parent() as Node2D
	return Vector2.RIGHT.rotated(owner_node.global_rotation) if owner_node != null else Vector2.RIGHT


func _candidates() -> Array[Node2D]:
	var found: Array[Node2D] = []
	if not is_inside_tree():
		return found
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy: Node2D = node as Node2D
		if enemy != null and is_eligible(enemy):
			found.append(enemy)
	found.sort_custom(_closer_than)
	return found


## Sort predicate: nearest first. Stable for equal distances by instance id, so
## cycling order does not jitter between frames.
func _closer_than(a: Node2D, b: Node2D) -> bool:
	var origin_point: Vector2 = origin()
	var da: float = origin_point.distance_squared_to(a.global_position)
	var db: float = origin_point.distance_squared_to(b.global_position)
	if is_equal_approx(da, db):
		return a.get_instance_id() < b.get_instance_id()
	return da < db


func _nearest(candidates: Array[Node2D]) -> Node2D:
	return candidates[0] if not candidates.is_empty() else null


func _inside_arc(target: Node2D) -> bool:
	if facing_cone_degrees >= 360.0:
		return true
	var to_target: Vector2 = target.global_position - origin()
	if to_target.length_squared() < 0.0001:
		return true
	var half_arc: float = deg_to_rad(facing_cone_degrees) * 0.5
	return absf(facing().angle_to(to_target)) <= half_arc


## Drops a lock whose target died, left range, or was freed.
func _validate() -> void:
	if is_instance_valid(current_target) and is_eligible(current_target):
		return
	if auto_acquire:
		acquire_nearest()
	else:
		_set_target(null)


func _set_target(target: Node2D) -> void:
	current_target = target
	var target_id: int = target.get_instance_id() if target != null else 0
	if target_id == _last_emitted_id:
		return
	_last_emitted_id = target_id
	target_changed.emit(target)
	EventBus.target_switched.emit(target)


func _on_enemy_defeated(enemy_node: Node2D) -> void:
	if enemy_node != current_target:
		return
	_set_target(null)
	if auto_acquire:
		# Deferred so the dying node finishes queue_free before re-scanning.
		acquire_nearest.call_deferred()
