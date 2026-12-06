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
## Emitted after positive applied damage updates HP, and before any lethal
## death callback, so listeners can cache the final value safely.
signal hp_changed(current_hp: int, max_hp: int)
signal attack_fired(projectile_count: int)
signal attack_telegraphed(duration: float)

enum AttackPhase { APPROACH, TELEGRAPH, RECOVERY }
const MAX_ACTIVE_SHOTS: int = 24

@export_group("Attack")
@export var attacks_enabled: bool = false
@export var attack_across_arena: bool = false
@export_range(40.0, 800.0, 1.0) var attack_range: float = 285.0
@export_range(0.1, 5.0, 0.05) var windup_seconds: float = 0.58
@export_range(0.1, 5.0, 0.05) var recovery_seconds: float = 1.1
@export_range(50.0, 600.0, 1.0) var projectile_speed: float = 240.0
@export_range(0.1, 8.0, 0.1) var projectile_lifetime: float = 3.0
@export_range(1, 100, 1) var projectile_damage: int = 16
@export_range(1, 9, 1) var fan_shots: int = 1
@export_range(0.0, 35.0, 1.0) var fan_spacing_degrees: float = 13.0
## If positive, alternate the fan with a radial volley of this size.
@export_range(0, 12, 1) var radial_shots: int = 0
## Distance from the body center to both the shot spawn and its warning line.
@export_range(0.0, 80.0, 1.0, "suffix:px") var projectile_muzzle_distance: float = 24.0
@export_range(8.0, 80.0, 1.0, "suffix:px") var telegraph_radius: float = 28.0

var _phase: AttackPhase = AttackPhase.APPROACH
var _phase_remaining: float = 0.0
var _aim: Vector2 = Vector2.RIGHT
var _telegraph_reach: float = 0.0
var _radial: bool = false
var _active_shots: int = 0
var projectile_parent: Node2D
var projectile_bounds: Rect2

@export var max_hp: int = 100

@export_group("Tracking")
## Pursuit speed in pixels per second.
@export var move_speed: float = 90.0
## How close the enemy closes before stopping, in pixels. Keep this above the
## sum of the two collision radii or the bodies will shove each other.
@export var stop_distance: float = 70.0
## Optional minimum clearance from the player during live combat, in pixels.
@export_range(0.0, 200.0, 1.0, "suffix:px") var contact_clearance: float = 0.0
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
	var player: Player = _target as Player
	if player != null and not player.is_alive():
		_stop(delta)
		return
	var holding_attack: bool = attacks_enabled and player != null and _advance_attack(delta, to_target, distance)
	if player != null and distance < contact_clearance:
		_recover_from_contact(to_target, distance, delta)
		return
	if holding_attack:
		_stop(delta)
		return

	var remaining: float = distance - stop_distance
	if remaining <= 0.0 or distance < 0.001:
		_stop(delta)
		return

	# Brake on approach to the stop ring.
	var brake_speed: float = sqrt(2.0 * deceleration * remaining)
	velocity = to_target / distance * minf(move_speed, brake_speed)
	move_and_slide()


func _recover_from_contact(to_target: Vector2, distance: float, delta: float) -> void:
	velocity = Vector2.ZERO
	var away: Vector2 = -to_target / distance if distance > 0.001 else Vector2.RIGHT
	var motion: Vector2 = away * minf(move_speed * delta, contact_clearance - distance)
	var collision: KinematicCollision2D = move_and_collide(motion)
	if collision == null:
		return
	# Follow the obstruction when a wall or peer blocks a direct retreat.
	var tangent: Vector2 = collision.get_normal().orthogonal()
	if tangent.dot(away) < 0.0:
		tangent = -tangent
	var sidestep: Vector2 = tangent * collision.get_remainder().length()
	if test_move(global_transform, sidestep):
		sidestep = -sidestep
	move_and_collide(sidestep)


## Applies damage once and returns the actual HP lost, including overkill clamping.
func take_damage(amount: int) -> int:
	if not is_alive or amount <= 0:
		return 0
	var applied: int = mini(amount, current_hp)
	current_hp -= applied
	hp_changed.emit(current_hp, max_hp)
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


func _advance_attack(delta: float, to_target: Vector2, distance: float) -> bool:
	match _phase:
		AttackPhase.APPROACH:
			if not attack_across_arena and distance > attack_range:
				return false
			if distance > 0.001:
				_aim = to_target / distance
			_telegraph_reach = maxf(attack_range, distance) if attack_across_arena else attack_range
			_phase = AttackPhase.TELEGRAPH
			_phase_remaining = windup_seconds
			attack_telegraphed.emit(windup_seconds)
			queue_redraw()
		AttackPhase.TELEGRAPH:
			_phase_remaining -= delta
			if _phase_remaining <= 0.0:
				_fire()
				_phase = AttackPhase.RECOVERY
				_phase_remaining = recovery_seconds
				queue_redraw()
		AttackPhase.RECOVERY:
			_phase_remaining -= delta
			if _phase_remaining <= 0.0:
				_phase = AttackPhase.APPROACH
			# Arena-wide attackers close the gap between volleys. The windup still locks their aim.
			return not attack_across_arena
	return true


func _fire() -> void:
	var parent: Node2D = projectile_parent if is_instance_valid(projectile_parent) else self
	var count: int = radial_shots if _radial else fan_shots
	var sent: int = mini(count, MAX_ACTIVE_SHOTS - _active_shots)
	for index: int in range(sent):
		var direction: Vector2 = _shot_direction(index, count)
		var shot: EnemyShot = EnemyShot.new()
		shot.top_level = true
		shot.position = global_position + direction * projectile_muzzle_distance
		shot.velocity = direction * projectile_speed
		shot.lifetime = projectile_lifetime
		shot.damage = projectile_damage
		shot.arena_bounds = projectile_bounds
		_active_shots += 1
		shot.tree_exiting.connect(_on_shot_exit)
		parent.add_child(shot)
	if sent > 0:
		attack_fired.emit(sent)
	_radial = radial_shots > 0 and not _radial


func _shot_direction(index: int, count: int) -> Vector2:
	if _radial:
		return _aim.rotated(TAU * float(index) / float(count))
	return _aim.rotated(deg_to_rad(fan_spacing_degrees) * (float(index) - float(count - 1) / 2.0))


func _on_shot_exit() -> void:
	_active_shots -= 1


func _draw() -> void:
	if _phase != AttackPhase.TELEGRAPH:
		return
	var warning: Color = Color("#fb6bb2") if _radial else Color("#ffe293")
	var backing: Color = Color(0.16, 0.11, 0.24, 0.78)
	var count: int = radial_shots if _radial else fan_shots
	# QA-13: Keep directional pre-attack warning concise instead of spanning full-arena tracking lines.
	var reach: float = projectile_muzzle_distance + 48.0 if _radial else minf(_telegraph_reach, projectile_muzzle_distance + 64.0)
	# Draw minimal dark contrast backing first so telegraphs stay readable over bright clouds.
	draw_arc(Vector2.ZERO, telegraph_radius, 0.0, TAU, 30, backing, 5.5, true)
	for index: int in range(count):
		var direction: Vector2 = _shot_direction(index, count)
		draw_line(direction * projectile_muzzle_distance, direction * reach, backing, 4.5, true)
	draw_arc(Vector2.ZERO, telegraph_radius, 0.0, TAU, 30, warning, 3.0, true)
	for index: int in range(count):
		var direction: Vector2 = _shot_direction(index, count)
		draw_line(direction * projectile_muzzle_distance, direction * reach, warning, 2.2, true)


func _resolve_target() -> Node2D:
	if not target_path.is_empty():
		return get_node_or_null(target_path) as Node2D
	return get_tree().get_first_node_in_group(&"player") as Node2D
