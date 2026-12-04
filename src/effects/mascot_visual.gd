class_name MascotVisual
extends Node2D

## Reusable artist-aligned Mascot visual presentation component (VIS-07).
##
## Ownership & boundaries:
##   - Pure visual presentation layer for Quinta's static Mascot poses
##     (Idle 82:41/82:248, Ultimate Ready 82:309) normalized onto identical
##     128x128 body-centered RGBA canvases so pose swaps never snap or shift.
##   - Optional lightweight Tween floating hover animation with clean teardown.
##   - Preserves upright orientation (`keep_upright = true`) and companion shoulder
##     offset even when parented under a rotating Player body.
##   - Does NOT own gameplay state or subscribe to EventBus.
##
## Public API:
##   - set_pose(pose: Pose) -> void
##   - set_ultimate_ready(ready: bool) -> void
##   - set_facing_left(facing_left: bool) -> void
##   - set_float_enabled(enabled: bool) -> void
##   - get_current_pose() -> Pose
##   - is_ultimate_ready() -> bool
##   - get_sprite() -> Sprite2D

enum Pose {
	IDLE,
	ULTIMATE_READY,
}

const DEFAULT_IDLE_TEXTURE: Texture2D = preload("res://assets/sprites/mascot/mascot_idle.png")
const DEFAULT_ULT_READY_TEXTURE: Texture2D = preload("res://assets/sprites/mascot/mascot_ult_ready.png")

## Vertical mascot body span inside the shared 128x128 aligned canvas.
const MASCOT_CANVAS_BODY_HEIGHT: float = 112.0

@export_group("Artist Assets (Quinta)")
@export var idle_texture: Texture2D = DEFAULT_IDLE_TEXTURE
@export var ultimate_ready_texture: Texture2D = DEFAULT_ULT_READY_TEXTURE

@export_group("Scale & Alignment")
## Desired visible mascot height in world pixels (ASSET-05 starting point; ~0.42x of Player).
@export_range(24.0, 180.0, 2.0, "suffix:px") var display_height: float = 46.0:
	set(value):
		display_height = maxf(value, 12.0)
		_apply_visual_transform()

## Companion offset applied inside the upright anchor (default matches Figma upper-right shoulder).
## Set to Vector2.ZERO when positioning MascotVisual directly at a world coordinate.
@export var companion_offset: Vector2 = Vector2(46.0, -40.0):
	set(value):
		companion_offset = value
		_apply_visual_transform()

## Keeps both the mascot and its companion offset upright (global_rotation == 0.0).
@export var keep_upright: bool = true:
	set(value):
		keep_upright = value
		if is_node_ready():
			set_process(keep_upright)
			if keep_upright:
				global_rotation = 0.0

@export_group("Floating Animation")
## Enables lightweight looping Tween bobbing on the mascot sprite.
@export var float_enabled: bool = true:
	set(value):
		float_enabled = value
		if is_node_ready():
			_refresh_float_tween()

## Vertical bobbing amplitude in pixels (+/-).
@export_range(0.0, 24.0, 0.5, "suffix:px") var float_amplitude: float = 5.5:
	set(value):
		float_amplitude = maxf(value, 0.0)
		if is_node_ready():
			_refresh_float_tween()

## Full up-and-down bobbing cycle duration in seconds.
@export_range(0.3, 4.0, 0.1, "suffix:s") var float_period: float = 1.6:
	set(value):
		float_period = maxf(value, 0.2)
		if is_node_ready():
			_refresh_float_tween()

@export_group("Optional Node Override")
@export var mascot_sprite: Sprite2D = null

var _anchor: Node2D = null
var _sprite: Sprite2D = null
var _current_pose: Pose = Pose.IDLE
var _facing_left: bool = false
var _float_tween: Tween = null


func _ready() -> void:
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(false)
	set_process(keep_upright)

	_resolve_or_create_nodes()
	_apply_visual_transform()
	_apply_pose_texture(_current_pose)
	if keep_upright:
		global_rotation = 0.0
	_refresh_float_tween()


func _process(_delta: float) -> void:
	if keep_upright and not is_zero_approx(global_rotation):
		global_rotation = 0.0


func _exit_tree() -> void:
	_kill_float_tween()


## Explicitly sets the displayed Mascot pose (IDLE or ULTIMATE_READY).
func set_pose(pose: Pose) -> void:
	_current_pose = pose
	_apply_pose_texture(_current_pose)


## Convenience setter synced by caller when ultimate readiness changes.
func set_ultimate_ready(ready: bool) -> void:
	set_pose(Pose.ULTIMATE_READY if ready else Pose.IDLE)


## Flips the mascot sprite horizontally while staying upright.
func set_facing_left(facing_left: bool) -> void:
	_facing_left = facing_left
	if _sprite != null:
		_sprite.flip_h = _facing_left


func is_facing_left() -> bool:
	return _facing_left


## Enables or disables the lightweight Tween floating animation cleanly.
func set_float_enabled(enabled: bool) -> void:
	float_enabled = enabled


func get_current_pose() -> Pose:
	return _current_pose


func is_ultimate_ready() -> bool:
	return _current_pose == Pose.ULTIMATE_READY


func get_sprite() -> Sprite2D:
	return _sprite


func _resolve_or_create_nodes() -> void:
	var existing_anchor: Node = find_child("MascotAnchor", false, false)
	if existing_anchor is Node2D:
		_anchor = existing_anchor as Node2D
	else:
		_anchor = Node2D.new()
		_anchor.name = "MascotAnchor"
		add_child(_anchor)

	if mascot_sprite != null:
		_sprite = mascot_sprite
	else:
		var found: Node = find_child("MascotSprite", true, false)
		if found is Sprite2D:
			_sprite = found as Sprite2D

	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "MascotSprite"
		_sprite.centered = true
		_anchor.add_child(_sprite)

	_sprite.centered = true
	_sprite.flip_h = _facing_left


func _apply_visual_transform() -> void:
	if _anchor != null:
		_anchor.position = companion_offset
	if _sprite != null:
		var uniform_scale: float = display_height / MASCOT_CANVAS_BODY_HEIGHT
		_sprite.scale = Vector2(uniform_scale, uniform_scale)


func _apply_pose_texture(pose: Pose) -> void:
	if _sprite == null:
		return
	match pose:
		Pose.ULTIMATE_READY:
			_sprite.texture = ultimate_ready_texture if ultimate_ready_texture != null else idle_texture
		_:
			_sprite.texture = idle_texture


func _refresh_float_tween() -> void:
	_kill_float_tween()
	if _sprite == null:
		return
	_sprite.position = Vector2.ZERO
	if not float_enabled or float_amplitude <= 0.01 or not is_inside_tree():
		return

	var half_period: float = float_period * 0.5
	_float_tween = create_tween()
	_float_tween.set_loops()
	_float_tween.tween_property(_sprite, "position:y", -float_amplitude, half_period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_float_tween.tween_property(_sprite, "position:y", float_amplitude, half_period).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _kill_float_tween() -> void:
	if _float_tween != null and _float_tween.is_valid():
		_float_tween.kill()
	_float_tween = null
