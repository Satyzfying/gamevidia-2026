class_name Player
extends CharacterBody2D

## Player.gd - Dev 1 (Core Gameplay): WASD spacewave movement.
##
## Smooth 8-directional movement: velocity eases toward the input direction at
## [member acceleration] and eases back to rest at [member deceleration].
## Blocking geometry is handled by the arena's StaticBody2D walls via
## [method move_and_slide].

signal damaged(amount: int)
signal died()

const PROJECTILE_HURTBOX_LAYER: int = 8

@export_group("Combat")
@export_range(1, 1000, 1) var max_hp: int = 100
@export_range(1, 1000, 1) var max_ultimate: int = 100

var current_hp: int = 0
var ultimate_points: int = 0
var hostile_hit_damage: int = 0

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
	max_hp = maxi(1, max_hp)
	max_ultimate = maxi(1, max_ultimate)
	current_hp = max_hp
	ultimate_points = 0
	EventBus.player_hp_changed.emit(current_hp, max_hp)
	EventBus.ult_bar_changed.emit(ultimate_points, max_ultimate)


func is_alive() -> bool:
	return current_hp > 0


func take_hostile_hit(amount: int) -> int:
	return take_damage(hostile_hit_damage if amount > 0 and hostile_hit_damage > 0 else amount)


## Applies damage and returns the actual HP loss.
func take_damage(amount: int) -> int:
	if not is_alive() or amount <= 0:
		return 0
	var applied: int = mini(amount, current_hp)
	current_hp -= applied
	EventBus.player_hp_changed.emit(current_hp, max_hp)
	damaged.emit(applied)
	if current_hp == 0:
		input_enabled = false
		velocity = Vector2.ZERO
		died.emit()
	return applied


## Heals a living player and returns the actual HP restored.
func heal(amount: int) -> int:
	if not is_alive():
		return 0
	var applied: int = clampi(amount, 0, maxi(0, max_hp - current_hp))
	if applied > 0:
		current_hp += applied
		EventBus.player_hp_changed.emit(current_hp, max_hp)
	return applied


func add_ultimate(amount: int) -> void:
	var added: int = clampi(amount, 0, maxi(0, max_ultimate - ultimate_points))
	if is_alive() and added > 0:
		ultimate_points += added
		EventBus.ult_bar_changed.emit(ultimate_points, max_ultimate)


func spend_ultimate(amount: int) -> bool:
	if not is_alive() or amount <= 0 or amount > ultimate_points:
		return false
	ultimate_points -= amount
	EventBus.ult_bar_changed.emit(ultimate_points, max_ultimate)
	return true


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



## Eases [member rotation] toward the current velocity direction.
## Skipped while nearly stationary so the body keeps its last heading instead of
## snapping to an arbitrary angle as velocity approaches zero.
func _update_facing(delta: float) -> void:
	if not face_velocity or velocity.length_squared() < 64.0:
		return
	rotation = rotate_toward(rotation, velocity.angle(), turn_speed * delta)
