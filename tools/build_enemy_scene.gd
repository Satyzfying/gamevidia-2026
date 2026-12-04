extends SceneTree

## Generates src/entities/enemies/enemy.tscn — a placeholder mob entity.
##
##   godot --headless --script res://tools/build_enemy_scene.gd
##
## AGENTS.md forbids hand-editing .tscn, so the scene is engine-authored here.
## The scene is committed; rerun this after changing the entity's node layout or
## placeholder visuals.

const SCENE_PATH: String = "res://src/entities/enemies/enemy.tscn"
const SCRIPT_PATH: String = "res://src/entities/enemies/enemy.gd"

## Enemies sit on layer 2. They collide with layer 1 (walls and the player) so
## pursuit stops at geometry instead of passing through it, but not with each
## other, so a pack can overlap rather than jamming into a single-file queue.
const COLLISION_LAYER: int = 2
const COLLISION_MASK: int = 1

const RADIUS: float = 20.0
const BODY_COLOR: Color = Color(0.92, 0.36, 0.38, 1.0)
const CORE_COLOR: Color = Color(0.99, 0.72, 0.68, 1.0)

var _root_node: CharacterBody2D


func _initialize() -> void:
	var code: int = _build()
	if is_instance_valid(_root_node):
		_root_node.free()
	quit(code)


## Returns the process exit code. Kept separate from _initialize so the node
## tree can be freed before quitting — SceneTree scripts leak otherwise.
func _build() -> int:
	var script: Script = load(SCRIPT_PATH)
	if script == null:
		printerr("failed to load ", SCRIPT_PATH)
		return 1

	_root_node = CharacterBody2D.new()
	_root_node.name = "Enemy"
	_root_node.set_script(script)
	_root_node.collision_layer = COLLISION_LAYER
	_root_node.collision_mask = COLLISION_MASK

	_add_collision()
	_add_body_visual()

	var packed: PackedScene = PackedScene.new()
	var err: Error = packed.pack(_root_node)
	if err != OK:
		printerr("pack failed: ", error_string(err))
		return 1

	err = ResourceSaver.save(packed, SCENE_PATH)
	if err != OK:
		printerr("save failed: ", error_string(err))
		return 1

	print("wrote ", SCENE_PATH)
	return 0


func _add_collision() -> void:
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = RADIUS
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.name = "CollisionShape2D"
	shape.shape = circle
	_root_node.add_child(shape)
	shape.owner = _root_node


## Placeholder: a dark disc with a lighter core, so it reads differently from the
## player at a glance. Replace with a Sprite2D when real art exists.
func _add_body_visual() -> void:
	var body: Polygon2D = Polygon2D.new()
	body.name = "Body"
	body.polygon = _circle_points(RADIUS, 20)
	body.color = BODY_COLOR
	_root_node.add_child(body)
	body.owner = _root_node

	var core: Polygon2D = Polygon2D.new()
	core.name = "Core"
	core.polygon = _circle_points(RADIUS * 0.42, 16)
	core.color = CORE_COLOR
	_root_node.add_child(core)
	core.owner = _root_node


func _circle_points(radius: float, segments: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(segments):
		var angle: float = TAU * float(i) / float(segments)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points
