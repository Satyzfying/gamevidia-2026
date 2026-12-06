extends SceneTree

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stage: Node2D = Node2D.new()
	root.add_child(stage)
	var player: Node = (load("res://src/entities/player/player.tscn") as PackedScene).instantiate()
	var enemy: Node2D = (load("res://src/entities/enemies/enemy.tscn") as PackedScene).instantiate() as Node2D
	var combat: Node = (load("res://src/components/spell_combat.gd") as GDScript).new()
	var selector: Node = player.get_node(^"TargetSelector")
	combat.set(&"player", player)
	combat.set(&"selector", selector)
	combat.set(&"enemy_roster", stage)
	stage.add_child(player)
	stage.add_child(enemy)
	enemy.position = Vector2(240, 0)
	stage.add_child(combat)
	selector.call(&"acquire_nearest")
	var hp_events: Array[Vector2i] = []
	enemy.connect(&"hp_changed", func(hp: int, hp_limit: int) -> void:
		hp_events.append(Vector2i(hp, hp_limit)))

	_expect(not bool(combat.call(&"resolve_spell", &"lightning")), "Lightning rejects insufficient charge")
	_expect(not bool(combat.call(&"resolve_spell", &"")), "Invalid spell has no effect")
	_expect(bool(combat.call(&"resolve_spell", &"horizontal"))
		and enemy.get(&"current_hp") == 76 and player.get(&"ultimate_points") == 15
		and bool(combat.call(&"is_basic_on_cooldown")),
		"A basic hit deals damage, earns on-hit charge once, and starts shared cooldown")
	_expect(not bool(combat.call(&"resolve_spell", &"vertical"))
		and not bool(combat.call(&"resolve_spell", &"horizontal"))
		and enemy.get(&"current_hp") == 76 and player.get(&"ultimate_points") == 15,
		"QA-17: Shared basic cooldown rejects both Vertical and Horizontal with no damage or POWER")
	for _tick: int in range(23):
		await physics_frame
	_expect(not bool(combat.call(&"is_basic_on_cooldown")), "QA-17: Shared basic cooldown expires after 0.35s")
	_expect(bool(combat.call(&"resolve_spell", &"vertical"))
		and enemy.get(&"current_hp") == 46 and player.get(&"ultimate_points") == 30,
		"Vertical deals damage and earns its on-hit charge after cooldown")
	_expect(hp_events == [Vector2i(76, 100), Vector2i(46, 100)],
		"Each applied basic hit publishes exactly one HP change")
	_expect(not bool(combat.call(&"resolve_spell", &"love")) and player.get(&"current_hp") == 100
		and player.get(&"ultimate_points") == 30, "Full HP keeps charge")
	player.call(&"take_damage", 80)
	_expect(bool(combat.call(&"is_basic_on_cooldown")) and bool(combat.call(&"resolve_spell", &"love"))
		and player.get(&"current_hp") == 55 and player.get(&"ultimate_points") == 5,
		"Love heals independently during active basic cooldown, spends charge, and earns no charge")
	player.call(&"add_ultimate", 100)
	_expect(bool(combat.call(&"is_basic_on_cooldown")) and bool(combat.call(&"resolve_spell", &"lightning"))
		and enemy.is_queued_for_deletion()
		and enemy.get(&"current_hp") == 0 and player.get(&"ultimate_points") == 0,
		"Lethal Lightning works independently during basic cooldown, spends full gauge, and awards no kill bonus")
	_expect(hp_events == [Vector2i(76, 100), Vector2i(46, 100), Vector2i(0, 100)],
		"A lethal spell publishes its final HP before death")
	player.call(&"add_ultimate", 100)
	_expect(not bool(combat.call(&"resolve_spell", &"lightning")) and player.get(&"ultimate_points") == 100,
		"Target loss never consumes the gauge")
	paused = true
	_expect(not bool(combat.call(&"resolve_spell", &"horizontal")), "Paused player cannot resolve actions")
	paused = false
	stage.queue_free()
	await process_frame
	if _failures == 0:
		print("CORE-03 PASS")
	quit(1 if _failures else 0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("CORE-03 FAIL: " + message)
