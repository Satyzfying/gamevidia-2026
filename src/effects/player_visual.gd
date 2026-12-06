class_name PlayerVisual
extends Node2D

## Reusable artist-aligned Player visual presentation component (VIS-07).
##
## Ownership & boundaries:
##   - Pure visual presentation layer for Quinta's three static Player poses
##     (Idle 82:222, Attack 82:263, Ultimate Ready 82:307) normalized onto identical
##     256x256 body-centered RGBA canvases so pose swaps never snap or drift.
##   - Renders Quinta's human-authored flying platform (`mascot_canvas_pad.png`,
##     Figma 96:2 / Tutorial 160:723) directly behind Felice's boots so it tracks
##     movement and stays upright without altering collision or movement mechanics.
##   - Does NOT modify player movement, collision shapes, targeting, HP/Ult state,
##     or subscribe to EventBus.spell_casted (a spell cast does not prove a hit).
##   - Preserves upright character orientation (`keep_upright = true`) even when
##     parented under a rotating CharacterBody2D (e.g., Izzat's Player with face_velocity).
##
## Public API:
##   - set_pose(pose: Pose) -> void
##   - set_ultimate_ready(ready: bool) -> void
##   - play_attack_pose(duration: float = default_attack_pose_duration) -> void
##   - play_spell_pose(pattern: StringName, duration: float = default_attack_pose_duration) -> void
##   - cancel_attack_pose() -> void
##   - set_facing_left(facing_left: bool) -> void
##   - set_platform_visible(visible_flag: bool) -> void
##   - get_current_pose() -> Pose
##   - is_ultimate_ready() -> bool
##   - get_sprite() -> Sprite2D
##   - get_platform_sprite() -> Sprite2D

enum Pose {
	IDLE,
	ATTACK,
	ULTIMATE_READY,
	ATTACK_HORIZONTAL,
	ATTACK_LIGHTNING,
	HEAL_JOY,
}

const DEFAULT_IDLE_TEXTURE: Texture2D = preload("res://assets/sprites/player/player_idle.png")
const DEFAULT_ATTACK_TEXTURE: Texture2D = preload("res://assets/sprites/player/player_attack.png")
const DEFAULT_ULT_READY_TEXTURE: Texture2D = preload("res://assets/sprites/player/player_ult_ready.png")
const DEFAULT_ATTACK_HORIZONTAL_TEXTURE: Texture2D = preload("res://assets/sprites/player/player_attack_horizontal.png")
const DEFAULT_ATTACK_LIGHTNING_TEXTURE: Texture2D = preload("res://assets/sprites/player/player_attack_lightning.png")
## QA-22: Quinta's original Felice surrounded by the large colorful heart, used exclusively during Healing.
const DEFAULT_HEAL_JOY_TEXTURE: Texture2D = preload("res://assets/sprites/player/player_ult_ready.png")
const DEFAULT_PLATFORM_TEXTURE: Texture2D = preload("res://assets/sprites/mascot/mascot_canvas_pad.png")

## Vertical character body span inside the shared aligned canvas (hair top to boot soles).
const CHARACTER_CANVAS_BODY_HEIGHT: float = 228.0
## Distance from the 256x256 aligned canvas center to Felice's boot soles (identical across all 6 poses).
const PLAYER_BOOT_SOLES_FROM_CENTER_PX: float = 104.0
## Opaque horizontal span inside mascot_canvas_pad.png (256x86 RGBA, used_rect width = 244 px).
const PLATFORM_OPAQUE_WIDTH_PX: float = 244.0
## Vertical overlap ratio matching Figma Tutorial - 4 (160:723): boots rest on the center star.
const PLATFORM_FOOT_OVERLAP_RATIO: float = 0.06

@export_group("Artist Assets (Quinta)")
@export var idle_texture: Texture2D = DEFAULT_IDLE_TEXTURE
@export var attack_texture: Texture2D = DEFAULT_ATTACK_TEXTURE
@export var ultimate_ready_texture: Texture2D = DEFAULT_ULT_READY_TEXTURE
@export var horizontal_attack_texture: Texture2D = DEFAULT_ATTACK_HORIZONTAL_TEXTURE
@export var lightning_attack_texture: Texture2D = DEFAULT_ATTACK_LIGHTNING_TEXTURE
@export var heal_joy_texture: Texture2D = DEFAULT_HEAL_JOY_TEXTURE
@export var platform_texture: Texture2D = DEFAULT_PLATFORM_TEXTURE:
	set(value):
		platform_texture = value
		_apply_platform_state()

@export_group("Scale & Alignment")
## Desired visible character height in world pixels (ASSET-05 starting point; fully tunable).
@export_range(48.0, 320.0, 2.0, "suffix:px") var display_height: float = 108.0:
	set(value):
		display_height = maxf(value, 16.0)
		_apply_visual_transform()

## Local visual offset relative to parent origin (Vector2.ZERO centers torso on collider center).
@export var visual_offset: Vector2 = Vector2.ZERO:
	set(value):
		visual_offset = value
		_apply_visual_transform()

## Keeps the character upright (global_rotation == 0.0) even under a rotating parent body.
@export var keep_upright: bool = true:
	set(value):
		keep_upright = value
		if is_node_ready():
			set_process(keep_upright)
			if keep_upright:
				global_rotation = 0.0

## Default display duration for temporary basic attack poses triggered via play_attack_pose().
@export_range(0.08, 1.5, 0.02, "suffix:s") var default_attack_pose_duration: float = 0.20
## Display duration for Healing and Lightning priority poses (QA-17).
@export_range(0.12, 1.5, 0.02, "suffix:s") var priority_spell_pose_duration: float = 0.34
## QA-03: Keeps Felice in normal idle at full POWER (matching Akbar Stage UI 82:224) instead of Heart aura.
@export var use_legacy_heart_ult_ready_pose: bool = false

@export_group("Platform Presentation")
## Displays Quinta's flying platform directly beneath Felice's boots during gameplay.
@export var show_platform: bool = true:
	set(value):
		show_platform = value
		_apply_platform_state()

## Opaque platform width relative to display_height (derived from Figma Tutorial - 4, 160:723).
@export_range(0.5, 2.5, 0.02) var platform_width_ratio: float = 1.26:
	set(value):
		platform_width_ratio = maxf(value, 0.2)
		_apply_visual_transform()

## Optional fine offset for the platform sprite in PlayerVisual local coordinates.
@export var platform_offset: Vector2 = Vector2.ZERO:
	set(value):
		platform_offset = value
		_apply_visual_transform()

@export_group("Optional Node Override")
@export var player_sprite: Sprite2D = null
@export var platform_sprite: Sprite2D = null

var _sprite: Sprite2D = null
var _platform_sprite: Sprite2D = null
var _current_pose: Pose = Pose.IDLE
var _ultimate_ready: bool = false
var _facing_left: bool = false
var _attack_tween: Tween = null
var _kick_tween: Tween = null
var _active_pose_is_priority: bool = false


func _ready() -> void:
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(false)
	set_process(keep_upright)

	_resolve_or_create_sprite()
	_apply_platform_state()
	_apply_visual_transform()
	_apply_pose_texture(_current_pose)
	if keep_upright:
		global_rotation = 0.0


func _process(_delta: float) -> void:
	if keep_upright and not is_zero_approx(global_rotation):
		global_rotation = 0.0


func _exit_tree() -> void:
	_kill_attack_tween()


## Explicitly sets the displayed static pose (IDLE, ATTACK, or ULTIMATE_READY).
## Cancels any pending timed return from play_attack_pose().
func set_pose(pose: Pose) -> void:
	_kill_attack_tween()
	_current_pose = pose
	if pose == Pose.ULTIMATE_READY:
		_ultimate_ready = true
	elif pose == Pose.IDLE:
		_ultimate_ready = false
	_apply_pose_texture(_current_pose)


## Updates the persistent ultimate-ready visual state without duplicating gameplay logic.
## If an attack pose is currently active, it will return to the updated base state when done.
func set_ultimate_ready(ready: bool) -> void:
	_ultimate_ready = ready
	if _attack_tween != null and _attack_tween.is_valid():
		return
	_current_pose = Pose.ULTIMATE_READY if _ultimate_ready else Pose.IDLE
	_apply_pose_texture(_current_pose)


## Briefly switches to the Attack pose for `duration` seconds, then returns cleanly
## to ULTIMATE_READY (if active) or IDLE. Overlapping calls reset the return timer.
func play_attack_pose(duration: float = default_attack_pose_duration) -> void:
	_play_temporary_pose(Pose.ATTACK, duration)


## Briefly displays the artist pose matching a confirmed SpellDrawer pattern
## (&"horizontal", &"vertical", &"lightning", &"love"), returning cleanly to resting pose.
func play_spell_pose(pattern: StringName, duration: float = -1.0) -> void:
	var target_pose: Pose = Pose.ATTACK
	var is_priority: bool = false
	match pattern:
		&"horizontal":
			target_pose = Pose.ATTACK_HORIZONTAL
		&"vertical":
			target_pose = Pose.ATTACK
		&"lightning":
			target_pose = Pose.ATTACK_LIGHTNING
			is_priority = true
		&"love":
			target_pose = Pose.HEAL_JOY
			is_priority = true
		_:
			target_pose = Pose.ATTACK
	if not is_priority and _active_pose_is_priority and _attack_tween != null and _attack_tween.is_valid():
		return
	var resolved_duration: float = duration if duration > 0.0 else (
		priority_spell_pose_duration if is_priority else default_attack_pose_duration
	)
	_play_temporary_pose(target_pose, resolved_duration, is_priority)


func _play_temporary_pose(pose: Pose, duration: float, is_priority: bool = false) -> void:
	_kill_attack_tween()
	_active_pose_is_priority = is_priority
	_current_pose = pose
	_apply_pose_texture(pose)
	_play_retrigger_kick()

	var safe_duration: float = maxf(duration, 0.04)
	if is_inside_tree():
		_attack_tween = create_tween()
		_attack_tween.tween_interval(safe_duration)
		_attack_tween.tween_callback(_finish_attack_pose)


func _play_retrigger_kick() -> void:
	if _sprite == null or not is_inside_tree():
		return
	if _kick_tween != null and _kick_tween.is_valid():
		_kick_tween.kill()
	var base_scale: float = display_height / CHARACTER_CANVAS_BODY_HEIGHT
	_sprite.scale = Vector2(base_scale * 1.07, base_scale * 0.95)
	_kick_tween = create_tween()
	_kick_tween.tween_property(_sprite, "scale", Vector2(base_scale, base_scale), 0.07) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Cancels an active timed attack pose immediately and returns to the resting pose.
func cancel_attack_pose() -> void:
	_kill_attack_tween()
	_current_pose = Pose.ULTIMATE_READY if _ultimate_ready else Pose.IDLE
	_apply_pose_texture(_current_pose)


## Flips the sprite horizontally while keeping the character upright.
func set_facing_left(facing_left: bool) -> void:
	_facing_left = facing_left
	if _sprite != null:
		_sprite.flip_h = _facing_left


func is_facing_left() -> bool:
	return _facing_left


func get_current_pose() -> Pose:
	return _current_pose


func is_ultimate_ready() -> bool:
	return _ultimate_ready


## Returns the underlying Sprite2D (useful for passing to CombatFeedback.play_hit()).
func get_sprite() -> Sprite2D:
	return _sprite


## Returns the platform Sprite2D rendered beneath Felice's boots.
func get_platform_sprite() -> Sprite2D:
	return _platform_sprite


## Toggles visibility of the artist flying platform beneath Felice.
func set_platform_visible(visible_flag: bool) -> void:
	show_platform = visible_flag


func _finish_attack_pose() -> void:
	_attack_tween = null
	_active_pose_is_priority = false
	_current_pose = Pose.ULTIMATE_READY if _ultimate_ready else Pose.IDLE
	_apply_pose_texture(_current_pose)


func _kill_attack_tween() -> void:
	if _attack_tween != null and _attack_tween.is_valid():
		_attack_tween.kill()
	_attack_tween = null
	_active_pose_is_priority = false
	if _kick_tween != null and _kick_tween.is_valid():
		_kick_tween.kill()
	_kick_tween = null
	_apply_visual_transform()


func _resolve_or_create_sprite() -> void:
	if platform_sprite != null:
		_platform_sprite = platform_sprite
	else:
		var found_platform: Node = find_child("PlatformSprite", true, false)
		if found_platform is Sprite2D:
			_platform_sprite = found_platform as Sprite2D

	if _platform_sprite == null:
		_platform_sprite = Sprite2D.new()
		_platform_sprite.name = &"PlatformSprite"
		_platform_sprite.centered = true
		add_child(_platform_sprite)

	_platform_sprite.centered = true

	if player_sprite != null:
		_sprite = player_sprite
	else:
		var found: Node = find_child("PlayerSprite", true, false)
		if found is Sprite2D:
			_sprite = found as Sprite2D

	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = &"PlayerSprite"
		_sprite.centered = true
		add_child(_sprite)

	if _platform_sprite.get_parent() == self:
		move_child(_platform_sprite, 0)

	_sprite.centered = true
	_sprite.flip_h = _facing_left


func _apply_platform_state() -> void:
	if _platform_sprite == null:
		return
	_platform_sprite.texture = platform_texture
	_platform_sprite.visible = show_platform and platform_texture != null


func _apply_visual_transform() -> void:
	var uniform_scale: float = display_height / CHARACTER_CANVAS_BODY_HEIGHT
	if _sprite != null:
		_sprite.position = visual_offset
		_sprite.scale = Vector2(uniform_scale, uniform_scale)
	if _platform_sprite != null:
		var boot_soles_y: float = visual_offset.y + PLAYER_BOOT_SOLES_FROM_CENTER_PX * uniform_scale
		var platform_scale: float = (display_height * platform_width_ratio) / PLATFORM_OPAQUE_WIDTH_PX
		_platform_sprite.scale = Vector2(platform_scale, platform_scale)
		_platform_sprite.position = Vector2(
			visual_offset.x + platform_offset.x,
			boot_soles_y - display_height * PLATFORM_FOOT_OVERLAP_RATIO + platform_offset.y
		)


func _apply_pose_texture(pose: Pose) -> void:
	if _sprite == null:
		return
	match pose:
		Pose.ATTACK:
			_sprite.texture = attack_texture if attack_texture != null else idle_texture
		Pose.ATTACK_HORIZONTAL:
			_sprite.texture = horizontal_attack_texture if horizontal_attack_texture != null else attack_texture
		Pose.ATTACK_LIGHTNING:
			_sprite.texture = lightning_attack_texture if lightning_attack_texture != null else attack_texture
		Pose.HEAL_JOY:
			_sprite.texture = heal_joy_texture if heal_joy_texture != null else ultimate_ready_texture
		Pose.ULTIMATE_READY:
			_sprite.texture = (ultimate_ready_texture if ultimate_ready_texture != null else idle_texture) if use_legacy_heart_ult_ready_pose else idle_texture
		_:
			_sprite.texture = idle_texture
