class_name SpellCombat
extends Node

## Resolves recognized strokes against the current stage's combat state.
signal action_resolved(spell: StringName)
signal action_rejected(message: String)

@export_range(1, 200, 1) var horizontal_damage: int = 24
@export_range(1, 200, 1) var vertical_damage: int = 30
@export_range(1, 200, 1) var lightning_damage: int = 90
@export_range(1, 100, 1) var heal_cost: int = 25
@export_range(1, 100, 1) var heal_amount: int = 35
## POWER granted exactly once per basic hit that deals positive damage to a
## living enemy. DaytimeStage assigns its single exported balance value here.
var basic_hit_charge: int = 15

var player: Player
var selector: TargetSelector
var feedback: CombatFeedback


func resolve_spell(spell: StringName) -> bool:
	if not is_instance_valid(player) or not player.is_alive() or not player.can_process():
		return false
	match spell:
		EventBus.SPELL_HORIZONTAL:
			return _strike(spell, horizontal_damage)
		EventBus.SPELL_VERTICAL:
			return _strike(spell, vertical_damage)
		EventBus.SPELL_LIGHTNING:
			return _strike(spell, lightning_damage)
		EventBus.SPELL_LOVE:
			return _heal()
	return false


func _strike(spell: StringName, damage: int) -> bool:
	var ultimate: bool = spell == EventBus.SPELL_LIGHTNING
	var ultimate_cost: int = player.max_ultimate
	if ultimate and player.ultimate_points < ultimate_cost:
		return _reject("Fill the gauge to cast Lightning.")
	var target: Node2D = selector.current_target
	if not is_instance_valid(target) or not selector.is_eligible(target):
		return _reject("No target in range.")

	var enemy: Enemy = target as Enemy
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
	# Spend before the hit so the hit itself can award its own POWER.
	if ultimate and not player.spend_ultimate(ultimate_cost):
		return false
	var applied: int = enemy.take_damage(damage) if is_instance_valid(enemy) else 0
	if applied <= 0:
		if ultimate:
			player.add_ultimate(ultimate_cost)
		return false
	# COMBAT-POWER-01: basics earn POWER per confirmed hit, including a lethal hit.
	# Lightning and every other spell earn nothing here, and kills have no bonus.
	if not ultimate and basic_hit_charge > 0:
		player.add_ultimate(basic_hit_charge)
	if is_instance_valid(feedback):
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			if is_instance_valid(presentation):
				presentation.play_pose_2()
				feedback.play_hit(presentation.get_visual_target())
			else:
				feedback.play_hit(enemy)
		feedback.show_damage(damage_position, applied)
		feedback.play_spell_effect(spell, hit_position)
	action_resolved.emit(spell)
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
