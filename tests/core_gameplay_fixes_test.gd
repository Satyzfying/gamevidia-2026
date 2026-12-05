extends SceneTree

const BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
var _failures: int = 0
var _casts: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bus: BUS_SCRIPT = root.get_node(^"EventBus") as BUS_SCRIPT
	bus.spell_casted.connect(_on_cast)
	var sandbox: Node = (load("res://src/debug/target_test.tscn") as PackedScene).instantiate()
	root.add_child(sandbox)
	await process_frame
	var player: CharacterBody2D = sandbox.get_node(^"Player") as CharacterBody2D
	var selector: Node = player.get_node(^"TargetSelector")
	var drawer: Node = player.get_node(^"SpellDrawer")
	var trail: Line2D = drawer.get_node(^"Trail") as Line2D
	var enemy: CharacterBody2D = sandbox.get_node(^"Enemies/Enemy1") as CharacterBody2D
	enemy.set(&"is_alive", false)
	_expect(not bool(selector.call(&"is_eligible", enemy)), "Targeting excludes dead enemies still in the group")
	enemy.set(&"is_alive", true)
	bus.phase_changed.emit(false)
	_expect(bool(player.get(&"input_enabled")) and bool(drawer.get(&"input_enabled"))
		and bool(selector.get(&"input_enabled")) and bool(enemy.get(&"is_active")),
		"Legacy phase publication never locks real-time actions")

	_mouse(true)
	_extend()
	_expect(trail.get_point_count() > 2, "Drawer accepts real viewport stroke")
	drawer.call(&"cancel_current_stroke")
	paused = true
	_mouse(false)
	await process_frame
	paused = false
	await process_frame
	_expect(_casts.is_empty() and trail.get_point_count() == 0, "Cancelled release never casts")
	_mouse(true)
	_extend()
	_mouse(false)
	_expect(_casts == [&"horizontal"], "A new stroke works after cancellation")

	root.remove_child(sandbox)
	selector.call(&"acquire_nearest")
	_expect((selector.call(&"get_candidates") as Array).is_empty(), "Detached selector has no targets")
	sandbox.free()
	_check_patterns()
	await _check_enemy_braking()
	if _failures == 0:
		print("CORE-01 PASS")
	quit(1 if _failures else 0)


func _check_enemy_braking() -> void:
	var enemy: CharacterBody2D = (load("res://src/entities/enemies/enemy.tscn") as PackedScene).instantiate() as CharacterBody2D
	var target: Node2D = Node2D.new()
	target.position = Vector2(50.0, 0.0)
	root.add_child(target)
	root.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.call(&"set_target", target)
	var step: float = 1.0 / Engine.physics_ticks_per_second
	await physics_frame
	enemy.velocity = Vector2(60.0, 0.0)
	enemy.call(&"_physics_process", step)
	_expect(is_equal_approx(enemy.position.x, enemy.velocity.x * step), "Enemy brakes with one slide per tick")
	enemy.queue_free()
	target.queue_free()


func _check_patterns() -> void:
	var recognizer: Resource = (load("res://src/components/pattern_recognizer.gd") as GDScript).new()
	var circle: PackedVector2Array = PackedVector2Array()
	var heart: PackedVector2Array = PackedVector2Array()
	for index: int in range(65):
		var angle: float = TAU * index / 64.0
		circle.append(Vector2.from_angle(angle) * 60.0)
		heart.append(Vector2(16.0 * pow(sin(angle), 3.0),
			-13.0 * cos(angle) + 5.0 * cos(2.0 * angle) + 2.0 * cos(3.0 * angle) + cos(4.0 * angle)) * 4.0)
	_expect(recognizer.call(&"recognize", circle) == &"", "Smooth circle does not consume a heal")
	_expect(recognizer.call(&"recognize", heart) == &"love", "Heart beginning at the notch still heals")
	heart.reverse()
	_expect(recognizer.call(&"recognize", heart) == &"love", "Heart works in both directions")


func _on_cast(spell: StringName) -> void:
	_casts.append(spell)


func _mouse(pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(360.0 if pressed else 520.0, 360.0)
	event.pressed = pressed
	root.push_input(event, true)


func _extend() -> void:
	for index: int in range(1, 16):
		var event: InputEventMouseMotion = InputEventMouseMotion.new()
		event.position = Vector2(360.0 + 10.0 * index, 360.0)
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(event, true)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("CORE-01 FAIL: " + message)
