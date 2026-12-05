class_name SpellDrawer
extends Node2D

## SpellDrawer.gd — captures a freehand mouse stroke, classifies it with
## [PatternRecognizer], and broadcasts the result on EventBus.spell_casted.
##
## Draws the stroke as a [Line2D] trail. Points are kept in world space and the
## node is top_level, so the trail stays where it was drawn even though this
## node rides along with the player entity.

## Emitted locally for visual feedback. Cross-system consumers listen to
## EventBus.spell_casted instead.
signal stroke_resolved(spell_type: StringName)
## Emitted with the raw stroke the moment the mouse is released, before
## classification. Debug views use it to explain a decision; gameplay should
## use [signal stroke_resolved] or EventBus instead.
signal stroke_drawn(points: PackedVector2Array)

@export_group("Trail")
## Stroke thickness in pixels.
@export var trail_width: float = 4.0
## Colour of an accepted stroke.
@export var trail_color: Color = Color(0.62, 0.92, 1.0, 0.9)
## Colour of a stroke that matched no pattern.
@export var rejected_color: Color = Color(1.0, 0.42, 0.42, 0.9)
## How long the trail lingers before fading out, in seconds.
@export var fade_seconds: float = 0.30

@export_group("Input")
## Minimum distance between captured points, in pixels. Filters mouse jitter.
@export var min_point_spacing: float = 3.0
## Classifier used to turn a stroke into a spell. Leave null to use the
## built-in defaults; assign one to tune thresholds per scene.
@export var recognizer: PatternRecognizer

## Disabling input also discards an unfinished stroke.
var input_enabled: bool = true:
	set(enabled):
		input_enabled = enabled
		if not enabled:
			cancel_current_stroke()

var _drawing: bool = false
var _points: PackedVector2Array = PackedVector2Array()
var _trail: Line2D
var _fade_tween: Tween


func _ready() -> void:
	if recognizer == null:
		recognizer = PatternRecognizer.new()
	_trail = _resolve_trail()
	_trail.width = trail_width
	_trail.default_color = trail_color
	_trail.z_index = 10


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		cancel_current_stroke()


func _exit_tree() -> void:
	cancel_current_stroke()


## Discards the unfinished stroke without classifying it or emitting a signal.
func cancel_current_stroke() -> void:
	if not _drawing:
		return
	_drawing = false
	_points.clear()
	if is_instance_valid(_trail):
		_trail.clear_points()


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_begin_stroke(_viewport_to_world(event.position))
		else:
			_finish_stroke()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _drawing:
		_extend_stroke(_viewport_to_world(event.position))
		get_viewport().set_input_as_handled()


## Safety net for a swallowed release. A Control sitting over the canvas (a HUD
## panel, a dialog) consumes the mouse button events it covers, so the release
## that ends a stroke may never reach [method _unhandled_input] and the stroke
## would hang unresolved. Polling the button state closes the stroke regardless
## of who consumed the event.
func _process(_delta: float) -> void:
	if _drawing and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_finish_stroke()


## Converts a viewport-space event position into world space.
func _viewport_to_world(viewport_point: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * viewport_point


## Returns the child Trail node, creating one if the scene did not provide it.
func _resolve_trail() -> Line2D:
	var existing: Line2D = get_node_or_null("Trail") as Line2D
	if existing != null:
		return existing
	var created: Line2D = Line2D.new()
	created.name = "Trail"
	add_child(created)
	return created


func _begin_stroke(world_point: Vector2) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_trail.modulate.a = 1.0
	_trail.default_color = trail_color
	_trail.clear_points()
	_points.clear()
	_drawing = true
	_extend_stroke(world_point)


func _extend_stroke(world_point: Vector2) -> void:
	if not _points.is_empty():
		var last: Vector2 = _points[_points.size() - 1]
		if last.distance_to(world_point) < min_point_spacing:
			return
	_points.append(world_point)
	_trail.add_point(world_point)


func _finish_stroke() -> void:
	if not _drawing:
		return
	_drawing = false

	stroke_drawn.emit(_points)
	var spell_type: StringName = recognizer.recognize(_points)
	_trail.default_color = trail_color if spell_type != &"" else rejected_color
	if spell_type != &"":
		EventBus.spell_casted.emit(spell_type)
	stroke_resolved.emit(spell_type)

	_points.clear()
	_fade_tween = create_tween()
	_fade_tween.tween_interval(0.12)
	_fade_tween.tween_property(_trail, "modulate:a", 0.0, fade_seconds)
	_fade_tween.tween_callback(_trail.clear_points)



## The classifier in use. Exposed so debug views can show the exact features and
## thresholds that produced a decision.
func get_recognizer() -> PatternRecognizer:
	return recognizer
