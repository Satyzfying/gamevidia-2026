extends SceneTree

## Generates src/entities/player/player.tscn — the main character entity.
##
##   godot --headless --script res://tools/build_player_scene.gd
##
## AGENTS.md forbids hand-editing .tscn, so the scene is engine-authored here.
## The scene is committed; rerun this after changing the entity's node layout or
## placeholder visuals.

const SCENE_PATH: String = "res://src/entities/player/player.tscn"
const SCRIPT_PATH: String = "res://src/entities/player/player.gd"
const DRAWER_SCRIPT_PATH: String = "res://src/components/spell_drawer.gd"
const SELECTOR_SCRIPT_PATH: String = "res://src/components/target_selector.gd"

## Collision layer 1 = world/actors. Walls and the player share it so
## move_and_slide() resolves against arena geometry.
const COLLISION_LAYER: int = 1
const COLLISION_MASK: int = 1

const RADIUS: float = 16.0
const BODY_COLOR: Color = Color(0.25, 0.88, 0.62, 1.0)
const FACING_COLOR: Color = Color(0.95, 0.98, 1.0, 1.0)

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
	_root_node.name = "Player"
	_root_node.set_script(script)
	_root_node.collision_layer = COLLISION_LAYER
	_root_node.collision_mask = COLLISION_MASK

	_add_collision()
	_add_body_visual()
	_add_facing_mark()
	_add_spell_drawer()
	_add_target_selector()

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


## Placeholder body: a flat disc. Replace with a Sprite2D/AnimatedSprite2D once
## real art exists — the collision shape above is what movement actually uses.
func _add_body_visual() -> void:
	var body: Polygon2D = Polygon2D.new()
	body.name = "Body"
	body.polygon = _circle_points(RADIUS, 24)
	body.color = BODY_COLOR
	_root_node.add_child(body)
	body.owner = _root_node


## Points along +X so [member Player.face_velocity] rotates it toward travel.
func _add_facing_mark() -> void:
	var nose: Polygon2D = Polygon2D.new()
	nose.name = "FacingMark"
	nose.polygon = PackedVector2Array([
		Vector2(RADIUS * 0.55, 0.0),
		Vector2(RADIUS * 1.9, -RADIUS * 0.42),
		Vector2(RADIUS * 1.9, RADIUS * 0.42),
	])
	nose.color = FACING_COLOR
	_root_node.add_child(nose)
	nose.owner = _root_node


func _circle_points(radius: float, segments: int) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(segments):
		var angle: float = TAU * float(i) / float(segments)
		points.append(Vector2(cos(angle), sin(angle)) * radius)
	return points


## Freehand spell input. top_level keeps the stroke trail in world space and
## stops it from rotating with the player's face_velocity.
func _add_spell_drawer() -> void:
	var drawer: Node2D = Node2D.new()
	drawer.name = "SpellDrawer"
	drawer.set_script(load(DRAWER_SCRIPT_PATH))
	drawer.top_level = true
	_root_node.add_child(drawer)
	drawer.owner = _root_node

	var trail: Line2D = Line2D.new()
	trail.name = "Trail"
	trail.width = 4.0
	trail.default_color = Color(0.62, 0.92, 1.0, 0.9)
	trail.z_index = 10
	drawer.add_child(trail)
	trail.owner = _root_node


## Ace Combat style lock-on. Sits under the player so its parent transform is
## the origin for distance and facing tests.
func _add_target_selector() -> void:
	var selector: Node = Node.new()
	selector.name = "TargetSelector"
	selector.set_script(load(SELECTOR_SCRIPT_PATH))
	_root_node.add_child(selector)
	selector.owner = _root_node
