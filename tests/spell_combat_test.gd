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
	stage.add_child(player)
	stage.add_child(enemy)
	enemy.position = Vector2(240, 0)
	stage.add_child(combat)
	selector.call(&"acquire_nearest")

	_expect(not bool(combat.call(&"resolve_spell", &"lightning")), "Lightning rejects insufficient charge")
	_expect(not bool(combat.call(&"resolve_spell", &"")), "Invalid spell has no effect")
	_expect(bool(combat.call(&"resolve_spell", &"horizontal"))
		and enemy.get(&"current_hp") == 76 and player.get(&"ultimate_points") == 0, "Horizontal deals damage without charge")
	_expect(bool(combat.call(&"resolve_spell", &"vertical"))
		and enemy.get(&"current_hp") == 46 and player.get(&"ultimate_points") == 0, "Vertical deals damage without charge")
	player.call(&"take_damage", 20)
	_expect(not bool(combat.call(&"resolve_spell", &"love")) and player.get(&"current_hp") == 80
		and player.get(&"ultimate_points") == 0, "Healing needs charge")
	player.call(&"add_ultimate", 50)
	_expect(bool(combat.call(&"resolve_spell", &"love")) and player.get(&"current_hp") == 100
		and player.get(&"ultimate_points") == 25, "Love clamps healing and spends charge")
	_expect(not bool(combat.call(&"resolve_spell", &"love")) and player.get(&"ultimate_points") == 25, "Full HP keeps charge")
	player.call(&"add_ultimate", 100)
	_expect(bool(combat.call(&"resolve_spell", &"lightning")) and enemy.is_queued_for_deletion()
		and enemy.get(&"current_hp") == 0 and player.get(&"ultimate_points") == 0, "Lightning consumes a full gauge on a valid target")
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
