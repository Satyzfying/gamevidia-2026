class_name Player
extends CharacterBody2D

## Player.gd - Dev 1 (Core Gameplay): WASD spacewave movement.
##
## Smooth 8-directional movement: velocity eases toward the input direction at
## [member acceleration] and eases back to rest at [member deceleration].
## Blocking geometry is handled by the arena's StaticBody2D walls via
## [method move_and_slide].
##
## Movement is gated by the turn phase: [member input_enabled] is driven by
## EventBus.phase_changed, so the player only moves on their own turn.

@export_group("Movement")
## Top speed in pixels per second.
@export var max_speed: float = 320.0
## How fast velocity ramps up toward [member max_speed], in px/s².
@export var acceleration: float = 2400.0
## How fast velocity bleeds off when there is no input, in px/s².
@export var deceleration: float = 3200.0

@export_group("Facing")
## Rotate the body toward its velocity. Purely cosmetic; disable if art faces up.
@export var face_velocity: bool = true
## Turn rate toward the movement direction, in radians per second.
@export var turn_speed: float = 16.0

## When false, input is ignored and the player coasts to a stop.
var input_enabled: bool = true


func _ready() -> void:
	# Enemies pursue whatever is in this group; see Enemy._resolve_target().
	add_to_group(&"player")
	EventBus.phase_changed.connect(_on_phase_changed)


func _physics_process(delta: float) -> void:
	var target_velocity: Vector2 = Vector2.ZERO
	if input_enabled:
		target_velocity = read_input_direction() * max_speed

	var rate: float = acceleration if target_velocity != Vector2.ZERO else deceleration
	velocity = velocity.move_toward(target_velocity, rate * delta)
	move_and_slide()
	_update_facing(delta)


## Current 8-directional input as a unit-length vector.
## [method Input.get_vector] already normalizes diagonals, so holding W+D does
## not exceed [member max_speed].
func read_input_direction() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")


func _on_phase_changed(is_player_turn: bool) -> void:
	input_enabled = is_player_turn


## Eases [member rotation] toward the current velocity direction.
## Skipped while nearly stationary so the body keeps its last heading instead of
## snapping to an arbitrary angle as velocity approaches zero.
func _update_facing(delta: float) -> void:
	if not face_velocity or velocity.length_squared() < 64.0:
		return
	rotation = rotate_toward(rotation, velocity.angle(), turn_speed * delta)
