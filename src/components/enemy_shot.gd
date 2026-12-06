class_name EnemyShot
extends CharacterBody2D

@export_range(1, 100, 1) var damage: int = 16
@export_range(0.1, 8.0, 0.1) var lifetime: float = 3.0
@export_range(2.0, 20.0, 1.0) var radius: float = 7.0

var arena_bounds: Rect2
var _spent: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 | 4 | Player.PROJECTILE_HURTBOX_LAYER
	z_index = 5
	var collider: CollisionShape2D = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = radius
	collider.shape = circle
	add_child(collider)


func _physics_process(delta: float) -> void:
	if _spent or is_queued_for_deletion() or get_parent().is_queued_for_deletion():
		return
	lifetime -= delta
	var bounds: Rect2 = arena_bounds if arena_bounds.has_area() else get_viewport_rect().grow(48.0)
	if lifetime <= 0.0 or not bounds.has_point(global_position):
		queue_free()
		return
	var contact: KinematicCollision2D = move_and_collide(velocity * delta)
	if contact != null:
		_spent = true
		var body: Node = contact.get_collider() as Node
		var player: Player = body as Player
		if player == null and body is StaticBody2D and body.collision_layer == Player.PROJECTILE_HURTBOX_LAYER:
			player = body.get_parent() as Player
		if player != null:
			player.take_hostile_hit(damage)
		queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius + 2.0, Color("#3b204b"), true, -1.0, true)
	draw_circle(Vector2.ZERO, radius, Color("#f96879"), true, -1.0, true)
	draw_circle(Vector2(-1.5, -1.5), radius * 0.43, Color("#ffe9bc"), true, -1.0, true)
