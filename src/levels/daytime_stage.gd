class_name DaytimeStage
extends Node2D

signal pause_requested()
signal controls_guide_requested()

const PLAYER_SCENE: PackedScene = preload("res://src/entities/player/player.tscn")
const ENEMY_SCENE: PackedScene = preload("res://src/entities/enemies/enemy.tscn")
const ARENA: Rect2 = Rect2(34, 130, 1212, 488)
const ENEMY_LAYER: int = 2
const WALL_LAYER: int = 4
const MAX_NORMAL_ATTACKERS: int = 3
const ATTACK_INTERVAL_MULTIPLIER: float = 0.85
const PROJECTILE_SPEED_MULTIPLIER: float = 1.10
const STARTING_HEARTS: int = 5
const HOSTILE_HIT_HEARTS: int = 1
const CONTACT_PROTECTION_SECONDS: float = 1.0
const WAVE_INTERMISSION_SECONDS: float = 0.65
const BOSS_DEATH_DELAY_SECONDS: float = 1.0
const SCOUT_DISPLAY_HEIGHT: float = 116.0
const BOSS_DISPLAY_HEIGHT: float = 160.0
const SCOUT_COLLIDER_RADIUS: float = 23.0
const BOSS_COLLIDER_RADIUS: float = 40.0
const PLAYER_CONTACT_BUFFER: float = 16.0
const PROJECTILE_HURTBOX_RADIUS: float = 23.0
const PROJECTILE_HURTBOX_OFFSET: Vector2 = Vector2(0.0, -23.0)
const BOSS_STOP_DISTANCE: float = 100.0
const TRAINING_ENEMY_COUNT: int = 2
const TRAINING_ENEMY_HP: int = 60
const GUIDANCE_COMBAT_WAVES: int = 2
const SCOUT_SPAWNS: Array[Vector2] = [
	Vector2(870, 255), Vector2(1030, 485), Vector2(1110, 235), Vector2(805, 510),
	Vector2(1120, 370), Vector2(965, 350),
]

@export var waves: Array[DaytimeWave] = [
	DaytimeWave.new(3, 60), DaytimeWave.new(4, 75), DaytimeWave.new(5, 90), DaytimeWave.new(6, 90),
]
## COMBAT-POWER-01: the single balancing knob for POWER earned per successful basic hit.
@export_range(0, 100, 1) var basic_hit_charge: int = 15
@export_range(1, 1000, 1) var boss_hp: int = 450
@export_range(1, 100, 1) var boss_shot_damage: int = 22
@export_range(100.0, 700.0, 5.0) var boss_attack_range: float = 380.0

var _player: Player
var _player_collider_radius: float = 0.0
var _contact_protection_left: float = 0.0
var _drawer: SpellDrawer
var _selector: TargetSelector
var _player_visual: PlayerVisual
var _mascot: MascotVisual
var _feedback: CombatFeedback
var _combat: SpellCombat
var _enemy_group: Node2D
var _projectiles: Node2D
var _boss: Enemy
var _boss_defeated: bool = false
var _scouts: Array[Enemy] = []
var _wave_index: int = -1
var _wave_timer: Timer
var _boss_death_timer: Timer
var _boss_death_visual: EnemyVisual
var _result_pending: bool = false
var _stage_ended: bool = false
var _target_visual: EnemyVisual
var _controls_guide: ControlsGuide
var _objective: Label
var _notice: Label
var _notice_timer: Timer
var _left_facing: bool = false
var _ultimate_ready: bool = false
var _intro_tutorial_enabled: bool = true
var _training_active: bool = false
var _tutorial: DaytimeTutorial
var _tutorial_hint: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_arena()

	_feedback = CombatFeedback.new()
	add_child(_feedback)
	_enemy_group = Node2D.new()
	_enemy_group.name = &"Opponents"
	add_child(_enemy_group)
	_projectiles = Node2D.new()
	_projectiles.name = &"Projectiles"
	add_child(_projectiles)

	EventBus.ult_bar_changed.connect(_on_ultimate_changed)
	_spawn_player()
	_combat = SpellCombat.new()
	_combat.player = _player
	_combat.selector = _selector
	_combat.feedback = _feedback
	_combat.enemy_roster = _enemy_group
	_combat.lightning_enabled = not _intro_tutorial_enabled
	_combat.basic_hit_charge = basic_hit_charge
	_combat.heal_amount = 1
	_combat.action_resolved.connect(_on_action_resolved)
	_combat.action_rejected.connect(_on_action_rejected)
	add_child(_combat)
	Localization.prepare_stage_text(basic_hit_charge, _player.max_ultimate, _combat.heal_cost)
	_build_interface()
	($GameplayHud as GameplayHud).hide_hp_meter()
	Localization.language_changed.connect(_on_stage_language_changed)
	EventBus.spell_casted.connect(_on_spell_casted)
	_wave_timer = Timer.new()
	_wave_timer.name = &"WaveIntermission"
	_wave_timer.one_shot = true
	_wave_timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	_wave_timer.timeout.connect(_advance_wave)
	add_child(_wave_timer)
	_boss_death_timer = Timer.new()
	_boss_death_timer.name = &"BossDeathPresentation"
	_boss_death_timer.one_shot = true
	_boss_death_timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	_boss_death_timer.timeout.connect(_finish_boss_death_presentation)
	add_child(_boss_death_timer)
	if waves.is_empty():
		waves = [DaytimeWave.new()]
	if _intro_tutorial_enabled:
		_tutorial = DaytimeTutorial.new()
		_tutorial.name = &"Tutorial"
		_tutorial.player = _player
		_tutorial.drawer = _drawer
		_tutorial.selector = _selector
		_tutorial.combat = _combat
		_tutorial.hint = _tutorial_hint
		_training_active = true
		_tutorial.safety_changed.connect(_on_tutorial_safety_changed)
		add_child(_tutorial)
		_spawn_scouts(TRAINING_ENEMY_COUNT, TRAINING_ENEMY_HP)
	else:
		_advance_wave()


func _exit_tree() -> void:
	if is_instance_valid(_boss_death_timer):
		_boss_death_timer.stop()
	_boss_death_visual = null
	EventBus.spell_casted.disconnect(_on_spell_casted)
	EventBus.ult_bar_changed.disconnect(_on_ultimate_changed)
	Localization.language_changed.disconnect(_on_stage_language_changed)


func prepare_for_pause() -> bool:
	if _stage_ended or _result_pending or not is_instance_valid(_drawer):
		return false
	if _tutorial != null and _tutorial.blocks_spell_input():
		return false
	_drawer.cancel_current_stroke()
	return true


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (
		event.keycode == KEY_H or event.physical_keycode == KEY_H
	):
		get_viewport().set_input_as_handled()
		controls_guide_requested.emit()


func set_controls_guide_open(open: bool) -> void:
	_controls_guide.set_modal_open(open)
	if _tutorial != null:
		_tutorial.set_guide_open(open)


## SessionController sets this before adding a fresh stage to the tree.
func set_intro_tutorial_enabled(enabled: bool) -> void:
	_intro_tutorial_enabled = enabled


func _process(_delta: float) -> void:
	if absf(_player.velocity.x) > 6.0 and (_player.velocity.x < 0.0) != _left_facing:
		_left_facing = _player.velocity.x < 0.0
		_player_visual.set_facing_left(_left_facing)
		_mascot.set_facing_left(_left_facing)


func _physics_process(delta: float) -> void:
	if _training_active or _wave_index < 0 or _stage_ended or _result_pending or not _player.is_alive():
		return
	_contact_protection_left = maxf(0.0, _contact_protection_left - delta)
	if _contact_protection_left > 0.0:
		return
	for scout: Enemy in _scouts:
		if _try_contact_damage(scout, SCOUT_COLLIDER_RADIUS):
			return
	_try_contact_damage(_boss, BOSS_COLLIDER_RADIUS)


func _try_contact_damage(enemy: Enemy, radius: float) -> bool:
	if not is_instance_valid(enemy) or not enemy.is_alive or not enemy.is_active or enemy.is_queued_for_deletion():
		return false
	var contact_distance: float = _player_collider_radius + radius
	if _player.global_position.distance_squared_to(enemy.global_position) >= contact_distance * contact_distance:
		return false
	# One grace period covers the entire roster. Projectiles still use their usual damage path.
	_contact_protection_left = CONTACT_PROTECTION_SECONDS
	_player.take_damage(HOSTILE_HIT_HEARTS)
	return true


func _on_stage_language_changed(_language: StringName) -> void:
	_refresh_encounter_notice()


func _on_boss_hp_changed(_hp: int, _maximum: int) -> void:
	_refresh_encounter_notice()


func _refresh_encounter_notice() -> void:
	var message: String
	if is_instance_valid(_boss):
		message = tr("Final Boss   %d / %d") % [_boss.current_hp, _boss.max_hp]
	elif _training_active:
		message = tr("Training   •   %d left") % _scouts.size()
	elif _wave_index < 0:
		message = tr("Tutorial Complete   •   Wave 1 incoming")
	elif not _scouts.is_empty():
		message = tr("Wave %d / %d") % [_wave_index + 1, waves.size()]
	elif _wave_index + 1 == waves.size():
		message = tr("Wave %d / %d cleared   •   Final Boss incoming") % [_wave_index + 1, waves.size()]
	else:
		message = tr("Wave %d / %d cleared   •   Wave %d incoming") % [_wave_index + 1, waves.size(), _wave_index + 2]
	if _objective.text != message:
		_objective.text = message


func _spawn_player() -> void:
	_player = PLAYER_SCENE.instantiate() as Player
	_player.name = &"Player"
	_player.position = Vector2(305, 370)
	_player.max_hp = STARTING_HEARTS
	_player.hostile_hit_damage = HOSTILE_HIT_HEARTS
	_player.collision_mask = WALL_LAYER
	var player_shape: CircleShape2D = (_player.get_node(^"CollisionShape2D") as CollisionShape2D).shape as CircleShape2D
	_player_collider_radius = player_shape.radius
	var hurtbox: StaticBody2D = StaticBody2D.new()
	hurtbox.name = &"ProjectileHurtbox"
	hurtbox.collision_layer = Player.PROJECTILE_HURTBOX_LAYER
	hurtbox.collision_mask = 0
	hurtbox.position = PROJECTILE_HURTBOX_OFFSET
	var hurtbox_shape: CircleShape2D = CircleShape2D.new()
	hurtbox_shape.radius = PROJECTILE_HURTBOX_RADIUS
	var hurtbox_collider: CollisionShape2D = CollisionShape2D.new()
	hurtbox_collider.shape = hurtbox_shape
	hurtbox.add_child(hurtbox_collider)
	_player.add_child(hurtbox)
	_player.face_velocity = false
	(_player.get_node(^"Body") as CanvasItem).hide()
	(_player.get_node(^"FacingMark") as CanvasItem).hide()
	_player_visual = PlayerVisual.new()
	_player_visual.name = &"PlayerVisual"
	_player_visual.display_height = 94.0
	_player_visual.visual_offset = Vector2(0, -15)
	_player.add_child(_player_visual)
	_mascot = MascotVisual.new()
	_mascot.name = &"MascotVisual"
	_mascot.display_height = 39.0
	_player.add_child(_mascot)
	_drawer = _player.get_node(^"SpellDrawer") as SpellDrawer
	_drawer.trail_color = Color(0.4588, 0.1490, 0.3608, 0.85)
	_drawer.trail_width = 5.0
	_drawer.stroke_resolved.connect(_on_stroke_resolved)
	_selector = _player.get_node(^"TargetSelector") as TargetSelector
	_selector.target_changed.connect(_on_target_changed)
	_player.damaged.connect(_on_player_damaged)
	_player.died.connect(_queue_result)
	add_child(_player)


func _spawn_enemy(
	enemy_name: StringName,
	spawn: Vector2,
	hp: int,
	boss: bool,
	preset: EnemyVisual.EnemyPreset,
) -> Enemy:
	var enemy: Enemy = ENEMY_SCENE.instantiate() as Enemy
	enemy.name = enemy_name
	enemy.position = spawn
	enemy.max_hp = hp
	# The player can pass through enemies. Enemies still collide with walls and peers.
	enemy.collision_mask = WALL_LAYER | ENEMY_LAYER
	var body_shape: CircleShape2D = CircleShape2D.new()
	body_shape.radius = BOSS_COLLIDER_RADIUS if boss else SCOUT_COLLIDER_RADIUS
	(enemy.get_node(^"CollisionShape2D") as CollisionShape2D).shape = body_shape
	enemy.contact_clearance = body_shape.radius + _player_collider_radius + PLAYER_CONTACT_BUFFER
	# Clear the body by the projectile radius (7 px) plus 2 px.
	enemy.projectile_muzzle_distance = body_shape.radius + 9.0
	enemy.telegraph_radius = body_shape.radius + 8.0
	if boss:
		enemy.move_speed = 100.0
		enemy.stop_distance = BOSS_STOP_DISTANCE
		enemy.attack_range = boss_attack_range
		enemy.windup_seconds = 0.8
		enemy.recovery_seconds = 1.25
		enemy.projectile_damage = boss_shot_damage
		enemy.projectile_speed = 270.0
		enemy.fan_shots = 5
		enemy.radial_shots = 10
	enemy.attack_across_arena = true
	enemy.projectile_parent = _projectiles
	enemy.projectile_bounds = ARENA
	# Shorten the volley interval while keeping the full warning time for dodging.
	enemy.recovery_seconds = (enemy.windup_seconds + enemy.recovery_seconds) * ATTACK_INTERVAL_MULTIPLIER - enemy.windup_seconds
	enemy.projectile_speed *= PROJECTILE_SPEED_MULTIPLIER
	enemy.projectile_lifetime = maxf(enemy.projectile_lifetime, ARENA.size.length() / enemy.projectile_speed)
	(enemy.get_node(^"Body") as CanvasItem).hide()
	(enemy.get_node(^"Core") as CanvasItem).hide()
	var visual: EnemyVisual = EnemyVisual.new()
	visual.name = &"EnemyVisual"
	visual.set_enemy_preset(preset)
	visual.display_height = BOSS_DISPLAY_HEIGHT if boss else SCOUT_DISPLAY_HEIGHT
	visual.set_hp_display(hp, hp)
	enemy.add_child(visual)
	enemy.hp_changed.connect(visual.set_hp_display)
	enemy.attack_telegraphed.connect(visual.play_telegraph)
	enemy.attack_fired.connect(_on_enemy_fired.bind(visual))
	enemy.died.connect(_on_enemy_died)
	_enemy_group.add_child(enemy)
	return enemy


func _on_enemy_fired(_count: int, visual: EnemyVisual) -> void:
	visual.play_attack_lunge()


func _on_target_changed(target: Node2D) -> void:
	var had_target: bool = is_instance_valid(_target_visual)
	if had_target:
		_target_visual.set_targeted(false)
	_target_visual = null
	if target != null:
		_target_visual = target.get_node_or_null(^"EnemyVisual") as EnemyVisual
		if _target_visual != null:
			_target_visual.set_targeted(true)
			if had_target:
				EventBus.play_sfx.emit(&"target_switch")
	if _tutorial != null:
		_tutorial.refresh_targets()


func _on_enemy_died(enemy: Enemy) -> void:
	if _stage_ended or not is_instance_valid(enemy) or enemy.is_alive:
		return
	if enemy == _boss:
		if _boss_defeated or _result_pending or not _player.is_alive():
			return
		_boss_defeated = true
		_begin_boss_death_presentation(enemy)
		return
	else:
		if not _scouts.has(enemy):
			return
		_scouts.erase(enemy)
		_update_wave()
	EventBus.play_sfx.emit(&"enemy_defeat")
	var visual: EnemyVisual = enemy.get_node(^"EnemyVisual") as EnemyVisual
	visual.reparent(self)
	visual.play_defeat_effect()
	get_tree().create_timer(0.24, false).timeout.connect(visual.queue_free)


func _begin_boss_death_presentation(boss: Enemy) -> void:
	# QA-09: Lock terminal victory state immediately at 0.00s; delay Victory transition by 1.00s.
	_result_pending = true
	_wave_timer.stop()
	_enemy_group.process_mode = Node.PROCESS_MODE_DISABLED
	_projectiles.process_mode = Node.PROCESS_MODE_DISABLED
	_clear_projectiles()
	_disable_combat_input()
	EventBus.play_sfx.emit(&"enemy_defeat")
	var visual: EnemyVisual = boss.get_node_or_null(^"EnemyVisual") as EnemyVisual
	if visual != null:
		visual.reparent(self)
		_boss_death_visual = visual
		visual.play_boss_defeat_effect(BOSS_DEATH_DELAY_SECONDS)
	_boss_death_timer.start(BOSS_DEATH_DELAY_SECONDS)


func _finish_boss_death_presentation() -> void:
	if is_instance_valid(_boss_death_visual):
		_boss_death_visual.queue_free()
	_boss_death_visual = null
	if not is_inside_tree() or is_queued_for_deletion() or _stage_ended:
		return
	_stage_ended = true
	if _tutorial != null:
		_tutorial.dismiss()
	_wave_timer.stop()
	_disable_combat_input()
	_enemy_group.process_mode = Node.PROCESS_MODE_DISABLED
	EventBus.stage_cleared.emit()


func _on_scout_exiting(scout: Enemy) -> void:
	# An actor removed without dying must not stall the wave or grant POWER.
	if _scouts.has(scout):
		_scouts.erase(scout)
		_update_wave.call_deferred()


func _can_advance_wave() -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and not _stage_ended \
		and not _result_pending and _player.is_alive() and _wave_index < waves.size()


func _update_wave() -> void:
	if not _can_advance_wave():
		return
	if _scouts.is_empty():
		if _training_active:
			_tutorial.finish_training_practice()
			return
		if _wave_timer.is_stopped():
			_refresh_encounter_notice()
			_wave_timer.start(WAVE_INTERMISSION_SECONDS)
		if _tutorial != null:
			_tutorial.refresh_targets()
		return

	_refresh_encounter_notice()
	_apply_enemy_permissions()
	if _tutorial != null:
		_tutorial.refresh_targets()


func _on_tutorial_safety_changed() -> void:
	if not _training_active or not _can_advance_wave() or _tutorial.blocks_aggression():
		return
	_training_active = false
	_combat.lightning_enabled = true
	_clear_projectiles()
	_drawer.cancel_current_stroke()
	for scout: Enemy in _scouts:
		scout.queue_free()
	_scouts.clear()
	_selector.acquire_nearest()
	_update_wave()


func _apply_enemy_permissions() -> void:
	var allow_hostile_actions: bool = not _stage_ended and not _training_active
	# Disabling tracking alone still runs collision recovery through move_and_slide().
	for index: int in range(_scouts.size()):
		_scouts[index].set_physics_process(allow_hostile_actions)
		_scouts[index].attacks_enabled = allow_hostile_actions and index < MAX_NORMAL_ATTACKERS
	if is_instance_valid(_boss):
		_boss.set_physics_process(allow_hostile_actions)
		_boss.attacks_enabled = allow_hostile_actions


func _advance_wave() -> void:
	if not _can_advance_wave() or not _scouts.is_empty():
		return
	_wave_index += 1
	if _tutorial != null and (_wave_index >= GUIDANCE_COMBAT_WAVES or _wave_index == waves.size()):
		_tutorial.retire_guidance()
	if _wave_index == waves.size():
		_spawn_boss()
		return

	var wave: DaytimeWave = waves[_wave_index]
	if wave == null:
		wave = DaytimeWave.new()
	_spawn_scouts(clampi(wave.enemy_count, 1, SCOUT_SPAWNS.size()), clampi(wave.enemy_hp, 1, 300))
	if _wave_index == 0 and _tutorial != null:
		_tutorial.begin_combat_guidance()


func _spawn_scouts(count: int, hp: int) -> void:
	for index: int in range(count):
		var spawn: Vector2 = SCOUT_SPAWNS[index]
		if _player.position.x >= ARENA.get_center().x:
			spawn.x = 2.0 * ARENA.get_center().x - spawn.x
		var preset: EnemyVisual.EnemyPreset = EnemyVisual.EnemyPreset.ROBOT if index % 2 == 0 \
			else EnemyVisual.EnemyPreset.STRAWBERRY
		var scout: Enemy = _spawn_enemy(StringName("Scout %d" % (index + 1)), spawn, hp, false, preset)
		_scouts.append(scout)
		scout.tree_exiting.connect(_on_scout_exiting.bind(scout), CONNECT_ONE_SHOT)
	_update_wave()
	_selector.acquire_nearest()


func _spawn_boss() -> void:
	var spawn: Vector2 = Vector2(1020, 365) if _player.position.x < 640.0 else Vector2(260, 365)
	_boss = _spawn_enemy(&"Boss", spawn, boss_hp, true, EnemyVisual.EnemyPreset.SUITED)
	_boss.hp_changed.connect(_on_boss_hp_changed)
	_apply_enemy_permissions()
	_selector.acquire_nearest()
	_refresh_encounter_notice()


func _queue_result() -> void:
	if not _stage_ended and not _result_pending:
		_result_pending = true
		_projectiles.process_mode = Node.PROCESS_MODE_DISABLED
		_clear_projectiles()
		_disable_combat_input()
		_finish_stage.call_deferred()


func _clear_projectiles() -> void:
	for shot: Node in _projectiles.get_children():
		shot.queue_free()


func _finish_stage() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or _stage_ended:
		return
	_stage_ended = true
	if _tutorial != null:
		_tutorial.dismiss()
	_wave_timer.stop()
	_disable_combat_input()
	_enemy_group.process_mode = Node.PROCESS_MODE_DISABLED
	# A lethal player hit takes precedence if it lands in the same frame.
	if not _player.is_alive():
		EventBus.game_over.emit()
	elif _boss_defeated:
		EventBus.stage_cleared.emit()


func _disable_combat_input() -> void:
	_drawer.input_enabled = false
	_drawer.cancel_current_stroke()
	_player.input_enabled = false
	_selector.input_enabled = false


func _on_spell_casted(spell: StringName) -> void:
	if not _stage_ended and not _result_pending and (_tutorial == null or not _tutorial.blocks_spell_input()):
		_combat.resolve_spell(spell)


func _on_stroke_resolved(spell: StringName) -> void:
	if spell.is_empty():
		_on_action_rejected("Gesture not recognized.")


func _on_action_rejected(message: String) -> void:
	_show_notice(message)
	EventBus.play_sfx.emit(&"invalid_gesture")


func _on_action_resolved(spell: StringName) -> void:
	if _tutorial != null:
		_tutorial.observe_action(spell)
	_notice.hide()
	_controls_guide.highlight_pattern(spell)
	_player_visual.play_spell_pose(spell)
	if spell == EventBus.SPELL_LOVE:
		EventBus.play_sfx.emit(&"heal")
		return
	if spell == EventBus.SPELL_LIGHTNING:
		EventBus.play_sfx.emit(&"ultimate_attack")
	else:
		var cast_cue: StringName = &"spell_cast" if spell == EventBus.SPELL_HORIZONTAL else &"attack_impact"
		EventBus.play_sfx.emit(cast_cue)
		EventBus.play_sfx.emit(&"enemy_hit")


func _on_ultimate_changed(points: int, maximum: int) -> void:
	var ready: bool = maximum > 0 and points >= maximum
	_player_visual.set_ultimate_ready(ready)
	_mascot.set_ultimate_ready(ready)
	if ready and not _ultimate_ready:
		EventBus.play_sfx.emit(&"ult_ready")
	_ultimate_ready = ready
	if _tutorial != null:
		_tutorial.refresh_power()


func _on_player_damaged(amount: int) -> void:
	if _stage_ended or _result_pending:
		return
	EventBus.play_sfx.emit(&"player_hit")
	_feedback.play_hit(_player_visual.get_sprite())
	_feedback.show_damage(_player.global_position + Vector2(0, -38), amount)
	_feedback.play_impact(_player.global_position)
	if _tutorial != null and not _stage_ended and not _result_pending:
		_tutorial.observe_damage(amount)


func _build_arena() -> void:
	const THICKNESS: float = 24.0
	var center: Vector2 = ARENA.get_center()
	_add_wall(Vector2(ARENA.position.x - THICKNESS * 0.5, center.y), Vector2(THICKNESS, ARENA.size.y + THICKNESS * 2.0))
	_add_wall(Vector2(ARENA.end.x + THICKNESS * 0.5, center.y), Vector2(THICKNESS, ARENA.size.y + THICKNESS * 2.0))
	_add_wall(Vector2(center.x, ARENA.position.y - THICKNESS * 0.5), Vector2(ARENA.size.x, THICKNESS))
	_add_wall(Vector2(center.x, ARENA.end.y + THICKNESS * 0.5), Vector2(ARENA.size.x, THICKNESS))


func _add_wall(center: Vector2, dimensions: Vector2) -> void:
	var wall: StaticBody2D = StaticBody2D.new()
	wall.collision_layer = WALL_LAYER
	wall.collision_mask = 0
	wall.position = center
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = dimensions
	var collider: CollisionShape2D = CollisionShape2D.new()
	collider.shape = shape
	wall.add_child(collider)
	add_child(wall)


func _draw() -> void:
	draw_rect(ARENA, Color(0.18, 0.12, 0.29, 0.36), false, 2.0)


func _build_interface() -> void:
	var pause_view: PauseMenu = PauseMenu.new()
	pause_view.pause_requested.connect(_on_pause_requested)
	add_child(pause_view)
	pause_view.process_mode = Node.PROCESS_MODE_INHERIT

	var guide_layer: CanvasLayer = CanvasLayer.new()
	guide_layer.layer = 11
	add_child(guide_layer)
	_objective = _make_label(guide_layer, Vector2(410, 34), Vector2(460, 30), 24)
	_objective.name = &"EncounterNotice"
	_objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice = _make_label(guide_layer, Vector2(370, 75), Vector2(540, 28), 18)
	_notice.name = &"SpellNotice"
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.hide()
	if _intro_tutorial_enabled:
		_tutorial_hint = _make_label(guide_layer, Vector2(285, 104), Vector2(710, 24), 16)
		_tutorial_hint.name = &"TutorialHint"
		_tutorial_hint.anchor_left = 0.5
		_tutorial_hint.anchor_right = 0.5
		_tutorial_hint.anchor_top = 0.0
		_tutorial_hint.anchor_bottom = 0.0
		_tutorial_hint.offset_left = -355.0
		_tutorial_hint.offset_right = 355.0
		_tutorial_hint.offset_top = 104.0
		_tutorial_hint.offset_bottom = 128.0
		_tutorial_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_tutorial_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tutorial_hint.hide()
	_controls_guide = ControlsGuide.new()
	_controls_guide.name = &"ControlsGuide"
	_controls_guide.start_expanded = false
	_controls_guide.allow_keyboard_toggle = false
	_controls_guide.modal_pause = true
	_controls_guide.modal_close_requested.connect(controls_guide_requested.emit)
	_controls_guide.toggle_requested.connect(controls_guide_requested.emit)
	_controls_guide.basic_hit_charge = basic_hit_charge
	_controls_guide.heal_charge_cost = _combat.heal_cost
	add_child(_controls_guide)
	_notice_timer = Timer.new()
	_notice_timer.one_shot = true
	_notice_timer.timeout.connect(_notice.hide)
	add_child(_notice_timer)


func _make_label(layer: CanvasLayer, top_left: Vector2, dimensions: Vector2, font_size: int) -> Label:
	var label: Label = Label.new()
	label.position = top_left
	label.size = dimensions
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", Color("#fff7df"))
	label.add_theme_color_override(&"font_outline_color", Color("#28203a"))
	label.add_theme_constant_override(&"outline_size", 5)
	layer.add_child(label)
	return label


func _on_pause_requested() -> void:
	pause_requested.emit()


func _show_notice(message: String) -> void:
	_notice.text = message
	_notice.show()
	_notice_timer.start(1.9)
