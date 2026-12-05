class_name Enemy
extends CharacterBody2D

## Enemy.gd — Dev 1 (Core Gameplay): minimal mob entity with simple tracking.
##
## Owns enemy health and direct-steering pursuit.
##
## Enemies register themselves in the `enemies` group, which is how
## [TargetSelector] discovers candidates. Keep that contract: anything the
## player should be able to lock onto must join the group while alive.
##
## Tracking is direct steering: the enemy walks straight at the player and
## stops at [member stop_distance]. It is deliberately NOT navigation — with no
## navmesh there is no path around a wall, so an enemy can be blocked by
## geometry. That is fine for an open arena; add a NavigationAgent2D when the
## levels grow obstacles worth routing around.

## Emitted just before the node is freed, for listeners that want to react
## while the node is still valid.
signal died(enemy: Enemy)

@export var max_hp: int = 100

@export_group("Tracking")
## Pursuit speed in pixels per second.
@export var move_speed: float = 90.0
## How close the enemy closes before stopping, in pixels. Keep this above the
## sum of the two collision radii or the bodies will shove each other.
@export var stop_distance: float = 70.0
## How fast the enemy sheds speed when it stops or loses its target, px/s².
@export var deceleration: float = 600.0
## Walk toward the player when true.
@export var tracking_enabled: bool = true
## Node to pursue. Defaults to the node in the `player` group when left empty.
@export var target_path: NodePath

## Remaining health. Mirrors [member max_hp] at spawn.
var current_hp: int = 0
## False once killed. The selector treats a dead enemy as an invalid target.
var is_alive: bool = true
## Whether this enemy can act.
var is_active: bool = true

var _target: Node2D


func _ready() -> void:
	current_hp = max_hp
	add_to_group(&"enemies")
	_target = _resolve_target()


func _physics_process(delta: float) -> void:
	if not is_alive:
		velocity = Vector2.ZERO
		return

	if not is_active or not tracking_enabled:
		_stop(delta)
		return

	if not is_instance_valid(_target):
		_target = _resolve_target()
	if not is_instance_valid(_target):
		_stop(delta)
		return

	var to_target: Vector2 = _target.global_position - global_position
	var distance: float = to_target.length()
	var remaining: float = distance - stop_distance
	if remaining <= 0.0 or distance < 0.001:
		_stop(delta)
		return

	# Brake on approach to the stop ring.
	var brake_speed: float = sqrt(2.0 * deceleration * remaining)
	velocity = to_target / distance * minf(move_speed, brake_speed)
	move_and_slide()


## Applies damage once and returns the actual HP lost, including overkill clamping.
func take_damage(amount: int) -> int:
	if not is_alive or amount <= 0:
		return 0
	var applied: int = mini(amount, current_hp)
	current_hp -= applied
	if current_hp == 0:
		die()
	return applied


## Kills the enemy immediately: leaves the group, announces it, then frees the
## node. Callers must not use the reference afterwards — use the signal.
func die() -> void:
	if not is_alive:
		return
	is_alive = false
	velocity = Vector2.ZERO
	remove_from_group(&"enemies")
	died.emit(self)
	EventBus.enemy_defeated.emit(self)
	queue_free()


## Sets the node to pursue, overriding group lookup. Pass null to fall back.
func set_target(target: Node2D) -> void:
	_target = target


func get_target() -> Node2D:
	return _target


## Decelerates to a stop while still calling move_and_slide, so a stationary
## enemy remains blocked by geometry instead of drifting into it.
func _stop(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, deceleration * delta)
	move_and_slide()


func _resolve_target() -> Node2D:
	if not target_path.is_empty():
		return get_node_or_null(target_path) as Node2D
	return get_tree().get_first_node_in_group(&"player") as Node2D
