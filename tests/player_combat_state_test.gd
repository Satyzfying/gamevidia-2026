extends SceneTree

const BUS_SCRIPT: GDScript = preload("res://src/core/event_bus.gd")
var _hp: Array[Vector2i] = []
var _ultimate: Array[Vector2i] = []
var _deaths: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var bus: BUS_SCRIPT = root.get_node(^"EventBus") as BUS_SCRIPT
	bus.player_hp_changed.connect(_record_hp)
	bus.ult_bar_changed.connect(_record_ultimate)
	var scene: PackedScene = load("res://src/entities/player/player.tscn") as PackedScene
	var player: Node = scene.instantiate()
	player.set(&"max_hp", 80)
	player.set(&"max_ultimate", 60)
	player.connect(&"died", _record_death)
	root.add_child(player)
	_expect(_hp == [Vector2i(80, 80)] and _ultimate == [Vector2i(0, 60)], "Spawn publishes configured maxima and fresh values")
	_expect(player.call(&"take_damage", 32) == 32 and _hp.back() == Vector2i(48, 80), "Damage changes HP")
	_expect(player.call(&"heal", 50) == 32 and _hp.back() == Vector2i(80, 80), "Healing clamps at maximum")
	_expect(player.call(&"take_damage", -1) == 0 and player.call(&"heal", 0) == 0, "Invalid amounts have no effect")
	player.call(&"add_ultimate", 75)
	_expect(_ultimate.back() == Vector2i(60, 60), "Ultimate gain clamps at maximum")
	_expect(not bool(player.call(&"spend_ultimate", 61)), "Insufficient points reject")
	_expect(bool(player.call(&"spend_ultimate", 15)) and _ultimate.back() == Vector2i(45, 60), "Spend publishes the new resource")
	_expect(player.call(&"take_damage", 10000) == 80 and _hp.back() == Vector2i(0, 80), "Lethal damage clamps HP")
	_expect(player.call(&"take_damage", 10) == 0 and player.call(&"heal", 100) == 0 and _deaths == 1,
		"Death is one-shot and disables damage/healing")
	player.free()
	var fresh: Node = scene.instantiate()
	root.add_child(fresh)
	_expect(_hp.back() == Vector2i(100, 100) and _ultimate.back() == Vector2i(0, 100), "Fresh instance resets state")
	fresh.free()
	if _failures == 0:
		print("CORE-02 PASS")
	quit(1 if _failures else 0)


func _record_hp(current: int, maximum: int) -> void:
	_hp.append(Vector2i(current, maximum))


func _record_ultimate(current: int, maximum: int) -> void:
	_ultimate.append(Vector2i(current, maximum))


func _record_death() -> void:
	_deaths += 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("CORE-02 FAIL: " + message)
