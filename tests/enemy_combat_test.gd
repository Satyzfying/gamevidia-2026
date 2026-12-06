extends SceneTree

var _volleys: Array[int] = []
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage: Node2D = Node2D.new()
	root.add_child(stage)
	var player: CharacterBody2D = (load("res://src/entities/player/player.tscn") as PackedScene).instantiate() as CharacterBody2D
	player.position = Vector2(450, 300)
	stage.add_child(player)
	var enemy: CharacterBody2D = (load("res://src/entities/enemies/enemy.tscn") as PackedScene).instantiate() as CharacterBody2D
	enemy.position = Vector2(300, 300)
	enemy.set(&"attacks_enabled", true)
	enemy.set(&"windup_seconds", 0.2)
	enemy.set(&"recovery_seconds", 0.4)
	enemy.set(&"projectile_speed", 300.0)
	enemy.set(&"fan_shots", 3)
	enemy.set(&"radial_shots", 8)
	enemy.connect(&"attack_fired", _on_attack)
	stage.add_child(enemy)
	var hp_events: Array[Vector2i] = []
	enemy.connect(&"hp_changed", func(hp: int, hp_limit: int) -> void:
		hp_events.append(Vector2i(hp, hp_limit)))
	_expect(enemy.call(&"take_damage", 0) == 0 and hp_events.is_empty(),
		"Zero damage emits no HP change")
	_expect(enemy.call(&"take_damage", 10) == 10 and hp_events == [Vector2i(90, 100)],
		"Positive damage publishes the new HP once")
	await _frames(8)
	_expect(_volleys.is_empty(), "Enemy telegraphs before firing")
	await _frames(12)
	_expect(_volleys == [3], "First attack fires an aimed fan once")
	var shots: Array[Node2D] = _shots(enemy)
	if shots.is_empty():
		stage.queue_free()
		quit(1)
		return
	var first_shot: Node2D = shots[0]
	var frozen_position: Vector2 = first_shot.global_position
	paused = true
	await _frames(40)
	_expect(first_shot.global_position == frozen_position and player.get(&"current_hp") == 100 and _volleys == [3],
		"Pause freezes active projectiles, enemy recovery, and player damage")
	paused = false
	await _frames(50)
	_expect(player.get(&"current_hp") < 100, "Projectile inflicts actual damage on collision")
	_expect(_volleys.size() >= 2 and _volleys[1] == 8, "Second attack is a distinct radial volley")
	_expect(not is_instance_valid(first_shot) or first_shot.global_position.x > frozen_position.x, "Shots resume after pause")

	shots = _shots(enemy)
	_expect(not shots.is_empty(), "Enemy owns live shots before cleanup")
	enemy.call(&"die")
	await _frames(3)
	for shot: Node2D in shots:
		_expect(not is_instance_valid(shot), "Dying enemy cleans up owned shots")
	_expect(not is_instance_valid(enemy), "Defeated enemy cannot continue attacking")
	_expect(hp_events == [Vector2i(90, 100)], "Direct death does not fabricate an HP change")
	stage.queue_free()
	await _frames(3)
	await _test_production_hurtbox()
	if _failures == 0:
		print("CORE-04 CORE-05 PASS")
	quit(1 if _failures else 0)


func _test_production_hurtbox() -> void:
	var scene: PackedScene = load("res://src/levels/daytime_stage.tscn") as PackedScene
	var stage: Node = scene.instantiate()
	stage.call(&"set_intro_tutorial_enabled", false)
	root.add_child(stage)
	for enemy: Node in stage.get_node(^"Opponents").get_children():
		enemy.set_physics_process(false)
	var player: Node2D = stage.get_node(^"Player") as Node2D
	var shape: CircleShape2D = (player.get_node(^"CollisionShape2D") as CollisionShape2D).shape as CircleShape2D
	var full_hp: int = player.get(&"current_hp")
	_expect(shape.radius == 16.0, "Felice keeps the original movement collider")
	var shot_script: GDScript = load("res://src/components/enemy_shot.gd") as GDScript
	var miss: CharacterBody2D = shot_script.new() as CharacterBody2D
	miss.position = player.position + Vector2(-65, -58)
	miss.velocity = Vector2(300, 0)
	stage.add_child(miss)
	await _frames(28)
	_expect(is_instance_valid(miss) and player.get(&"current_hp") == full_hp, "A high near miss does not deal damage")
	var hit: CharacterBody2D = shot_script.new() as CharacterBody2D
	hit.position = player.position + Vector2(-65, -37)
	hit.velocity = Vector2(300, 0)
	stage.add_child(hit)
	await _frames(28)
	print("HEAD HIT: HP %d -> %d" % [full_hp, player.get(&"current_hp")])
	_expect(full_hp == 5 and not is_instance_valid(hit) and player.get(&"current_hp") == 4,
		"A projectile across Felice's head registers with no active contact protection")
	var losses: Array[bool] = []
	root.get_node(^"EventBus").game_over.connect(func() -> void: losses.append(true), CONNECT_ONE_SHOT)
	for expected_hp: int in range(3, -1, -1):
		var projectile: CharacterBody2D = shot_script.new() as CharacterBody2D
		projectile.position = player.position + Vector2(-65, 0)
		projectile.velocity = Vector2(300, 0)
		projectile.set(&"damage", 22 if expected_hp % 2 == 0 else 16)
		stage.add_child(projectile)
		await _frames(16)
		_expect(player.get(&"current_hp") == expected_hp and losses.size() == int(expected_hp == 0),
			"Scout and boss projectile damage each cost one heart, with Defeat only on the fifth hit")
	stage.queue_free()
	await _frames(3)


func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame


func _on_attack(count: int) -> void:
	_volleys.append(count)


func _shots(enemy: Node) -> Array[Node2D]:
	var result: Array[Node2D] = []
	for child: Node in enemy.get_children():
		if child is CharacterBody2D:
			result.append(child as Node2D)
	return result


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("Enemy combat FAIL: " + message)
