class_name SpellCombat
extends Node

## Resolves recognized strokes against the current stage's combat state.
signal action_resolved(spell: StringName)
signal action_rejected(message: String)

@export_range(1, 200, 1) var horizontal_damage: int = 24
@export_range(1, 200, 1) var vertical_damage: int = 30
@export_range(1, 400, 1) var lightning_damage: int = 180
@export_range(1, 100, 1) var heal_cost: int = 25
@export_range(1, 100, 1) var heal_amount: int = 35
## QA-17: Shared cooldown (seconds) applied after an accepted Horizontal or Vertical Basic Attack.
@export_range(0.0, 2.0, 0.01, "suffix:s") var basic_attack_cooldown: float = 0.35
## POWER granted exactly once per basic hit that deals positive damage to a
## living enemy. DaytimeStage assigns its single exported balance value here.
var basic_hit_charge: int = 15

var player: Player
var selector: TargetSelector
var feedback: CombatFeedback
var enemy_roster: Node2D
var lightning_enabled: bool = true

var _basic_cooldown_left: float = 0.0


func _physics_process(delta: float) -> void:
	if _basic_cooldown_left > 0.0:
		_basic_cooldown_left = maxf(0.0, _basic_cooldown_left - delta)
		if _basic_cooldown_left <= 0.0001:
			_basic_cooldown_left = 0.0


func get_basic_cooldown_remaining() -> float:
	return _basic_cooldown_left


func is_basic_on_cooldown() -> bool:
	return _basic_cooldown_left > 0.0


func reset_basic_cooldown() -> void:
	_basic_cooldown_left = 0.0


func resolve_spell(spell: StringName) -> bool:
	if not is_instance_valid(player) or not player.is_alive() or not player.can_process():
		return false
	match spell:
		EventBus.SPELL_HORIZONTAL:
			return _strike(spell, horizontal_damage)
		EventBus.SPELL_VERTICAL:
			return _strike(spell, vertical_damage)
		EventBus.SPELL_LIGHTNING:
			return _cast_lightning()
		EventBus.SPELL_LOVE:
			return _heal()
	return false


func _strike(spell: StringName, damage: int) -> bool:
	if _basic_cooldown_left > 0.0:
		return _reject("Basic attack cooling down.")
	var target: Node2D = selector.current_target
	if not is_instance_valid(target) or not selector.is_eligible(target):
		return _reject("No target in range.")

	var enemy: Enemy = target as Enemy
	if enemy == null or not _damage_enemy(enemy, spell, damage):
		return false
	if basic_attack_cooldown > 0.0:
		_basic_cooldown_left = basic_attack_cooldown
	if basic_hit_charge > 0:
		player.add_ultimate(basic_hit_charge)
	action_resolved.emit(spell)
	return true


func _cast_lightning() -> bool:
	var ultimate_cost: int = player.max_ultimate
	if player.ultimate_points < ultimate_cost:
		return _reject("Fill the gauge to cast Lightning.")
	var targets: Array[Enemy] = []
	if lightning_enabled and is_instance_valid(enemy_roster):
		for child: Node in enemy_roster.get_children():
			var enemy: Enemy = child as Enemy
			if enemy != null and enemy.is_alive and enemy.is_active and not enemy.is_queued_for_deletion():
				targets.append(enemy)
	if targets.is_empty():
		return _reject("No enemies to hit.")
	if not player.spend_ultimate(ultimate_cost):
		return false
	@warning_ignore("integer_division")
	var damage_per_enemy: int = lightning_damage / targets.size()
	var remainder: int = lightning_damage % targets.size()
	var hit_positions: Array[Vector2] = []
	for index: int in range(targets.size()):
		var enemy: Enemy = targets[index]
		if is_instance_valid(enemy):
			var enemy_pos: Vector2 = enemy.global_position
			if _damage_enemy(enemy, EventBus.SPELL_LIGHTNING, damage_per_enemy + int(index < remainder), false):
				hit_positions.append(enemy_pos)
	if is_instance_valid(feedback) and not hit_positions.is_empty():
		feedback.play_lightning_batch(hit_positions)
	action_resolved.emit(EventBus.SPELL_LIGHTNING)
	return true


func _damage_enemy(enemy: Enemy, spell: StringName, damage: int, spawn_spell_vfx: bool = true) -> bool:
	if damage <= 0 or enemy.current_hp <= 0:
		return false
	var hit_position: Vector2 = enemy.global_position
	var presentation: EnemyVisual = enemy.get_node_or_null(^"EnemyVisual") as EnemyVisual
	var damage_position: Vector2 = hit_position
	if presentation != null:
		# Resolve the label anchor before a lethal hit reparents the visual.
		damage_position = presentation.to_global(
			presentation.visual_offset + Vector2.UP * presentation.display_height * 0.4
		)
	var applied: int = enemy.take_damage(damage)
	if applied <= 0:
		return false
	if is_instance_valid(feedback):
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			if is_instance_valid(presentation):
				presentation.play_pose_2()
				feedback.play_hit(presentation.get_visual_target())
			else:
				feedback.play_hit(enemy)
		feedback.show_damage(damage_position, applied)
		if spawn_spell_vfx:
			feedback.play_spell_effect(spell, hit_position)
	return true


func _heal() -> bool:
	if player.current_hp >= player.max_hp:
		return _reject("Health is already full.")
	if not player.spend_ultimate(heal_cost):
		return _reject("Love needs %d charge." % heal_cost)
	var restored: int = player.heal(heal_amount)
	if is_instance_valid(feedback):
		feedback.show_heal(player.global_position, restored)
		feedback.play_heal_pulse(player.global_position)
	action_resolved.emit(EventBus.SPELL_LOVE)
	return true


func _reject(message: String) -> bool:
	action_rejected.emit(message)
	return false
