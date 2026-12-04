class_name Enemy
extends CharacterBody2D

## Enemy.gd — Dev 1 (Core Gameplay): minimal mob entity.
##
## Exists so targeting has something real to lock onto. Health and death are
## here; movement and attack patterns belong to the phase manager and will be
## added per enemy type.
##
## Enemies register themselves in the `enemies` group, which is how
## [TargetSelector] discovers candidates. Keep that contract: anything the
## player should be able to lock onto must join the group while alive.

## Emitted just before the node is freed, for listeners that want to react
## while the node is still valid.
signal died(enemy: Enemy)

@export var max_hp: int = 100

## Remaining health. Mirrors [member max_hp] at spawn.
var current_hp: int = 0
## False once killed. The selector treats a dead enemy as an invalid target.
var is_alive: bool = true


func _ready() -> void:
	current_hp = max_hp
	add_to_group(&"enemies")


## Applies damage and kills the enemy at zero health. Safe to call repeatedly.
func take_damage(amount: int) -> void:
	if not is_alive or amount <= 0:
		return
	current_hp = maxi(0, current_hp - amount)
	if current_hp == 0:
		die()


## Kills the enemy immediately: leaves the group, announces it, then frees the
## node. Callers must not use the reference afterwards — use the signal.
func die() -> void:
	if not is_alive:
		return
	is_alive = false
	remove_from_group(&"enemies")
	died.emit(self)
	EventBus.enemy_defeated.emit(self)
	queue_free()
