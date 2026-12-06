class_name EnemyVisual
extends Node2D

## Reusable enemy and boss visual presentation component (VIS-09 / ASSET-08 / ASSET-09).
##
## Ownership & boundaries:
##   - Pure visual presentation layer supporting Quinta's normalized 256x256 artist
##     sprites (confirmed roles: ROBOT = normal enemy, STRAWBERRY = normal enemy,
##     SUITED = final boss; each with normal pose_1/pose_2 and optional silhouette_1/2)
##     plus a stylized Godot-native fallback silhouette when no preset/texture is set.
##   - Does NOT invent silhouette gameplay semantics, does NOT modify enemy HP, damage,
##     attacks, targeting, or collision shapes, and never subscribes to EventBus.
##   - Preserves upright orientation (`keep_upright = true`) and stable centered
##     pivots across all pose and silhouette transitions.
##
## Public API:
##   - set_enemy_preset(preset: EnemyPreset) -> void
##   - get_enemy_preset() -> EnemyPreset
##   - set_pose_slot(slot: PoseSlot) -> void
##   - get_pose_slot() -> PoseSlot
##   - play_pose_2(duration: float = default_pose_2_duration) -> void
##   - set_silhouette_enabled(enabled: bool, alternate_frames: bool = false) -> void
##   - is_silhouette_enabled() -> bool
##   - play_silhouette_pulse(duration: float = 0.28, alternate_frames: bool = true) -> void
##   - set_archetype(archetype: Archetype, use_default_height: bool = true) -> void
##   - get_archetype() -> Archetype
##   - set_visual_state(state: VisualState) -> void
##   - get_visual_state() -> VisualState
##   - play_telegraph(duration: float = default_telegraph_duration) -> void
##   - play_attack_lunge(duration: float = default_attack_duration) -> void
##   - play_defeat_effect(duration: float = 0.24) -> void
##   - reset_visual() -> void
##   - set_targeted(targeted: bool) -> void
##   - is_targeted() -> bool
##   - set_facing_left(facing_left: bool) -> void
##   - is_facing_left() -> bool
##   - uses_artist_textures() -> bool
##   - get_visual_target() -> CanvasItem
##   - get_sprite() -> Sprite2D

enum Archetype {
	MOB,
	BOSS,
}

## Artist sprite presets imported from Figma Mobs Sprite (56:11).
## Confirmed roles (ASSET-09): ROBOT = normal enemy, STRAWBERRY = normal enemy, SUITED = final boss.
enum EnemyPreset {
	NONE,
	ROBOT,
	STRAWBERRY,
	SUITED,
}

enum PoseSlot {
	POSE_1,
	POSE_2,
}

enum VisualState {
	IDLE,
	TELEGRAPH,
	ATTACK,
	DEFEATED,
}

const DEFAULT_MOB_HEIGHT: float = 72.0
const DEFAULT_BOSS_HEIGHT: float = 128.0

const PRESET_BODY_HEIGHTS: Dictionary = {
	EnemyPreset.ROBOT: 240.5,
	EnemyPreset.STRAWBERRY: 230.4,
	EnemyPreset.SUITED: 224.2,
}

const PRESET_PATHS: Dictionary = {
	EnemyPreset.ROBOT: {
		&"pose_1": "res://assets/sprites/enemies/robot_pose_1.png",
		&"pose_2": "res://assets/sprites/enemies/robot_pose_2.png",
		&"sil_1": "res://assets/sprites/enemies/robot_silhouette_1.png",
		&"sil_2": "res://assets/sprites/enemies/robot_silhouette_2.png",
	},
	EnemyPreset.STRAWBERRY: {
		&"pose_1": "res://assets/sprites/enemies/strawberry_pose_1.png",
		&"pose_2": "res://assets/sprites/enemies/strawberry_pose_2.png",
		&"sil_1": "res://assets/sprites/enemies/strawberry_silhouette_1.png",
		&"sil_2": "res://assets/sprites/enemies/strawberry_silhouette_2.png",
	},
	EnemyPreset.SUITED: {
		&"pose_1": "res://assets/sprites/enemies/suited_pose_1.png",
		&"pose_2": "res://assets/sprites/enemies/suited_pose_2.png",
		&"sil_1": "res://assets/sprites/enemies/suited_silhouette_1.png",
		&"sil_2": "res://assets/sprites/enemies/suited_silhouette_2.png",
	},
}

@export_group("Artist Sprite Preset")
@export var enemy_preset: EnemyPreset = EnemyPreset.NONE:
	set(value):
		enemy_preset = value
		if enemy_preset == EnemyPreset.SUITED:
			archetype = Archetype.BOSS
		elif enemy_preset == EnemyPreset.ROBOT or enemy_preset == EnemyPreset.STRAWBERRY:
			archetype = Archetype.MOB
		_apply_preset_textures()
		_refresh_visuals()

@export_group("Archetype & Scale")
@export var archetype: Archetype = Archetype.MOB:
	set(value):
		archetype = value
		if not _custom_height_overridden:
			display_height = DEFAULT_BOSS_HEIGHT if archetype == Archetype.BOSS else DEFAULT_MOB_HEIGHT
		_refresh_visuals()

@export_range(36.0, 260.0, 2.0, "suffix:px") var display_height: float = DEFAULT_MOB_HEIGHT:
	set(value):
		display_height = maxf(value, 24.0)
		_custom_height_overridden = true
		_refresh_visuals()

@export var visual_offset: Vector2 = Vector2.ZERO:
	set(value):
		visual_offset = value
		_apply_visual_transform()

@export var keep_upright: bool = true:
	set(value):
		keep_upright = value
		if is_node_ready():
			_sync_process_state()
			if keep_upright:
				global_rotation = 0.0

@export_group("Optional Artist Textures (Manual Override)")
@export var idle_texture: Texture2D = null:
	set(value):
		idle_texture = value
		_refresh_visuals()

@export var pose_2_texture: Texture2D = null:
	set(value):
		pose_2_texture = value
		_refresh_visuals()

@export var silhouette_1_texture: Texture2D = null:
	set(value):
		silhouette_1_texture = value
		_refresh_visuals()

@export var silhouette_2_texture: Texture2D = null:
	set(value):
		silhouette_2_texture = value
		_refresh_visuals()

@export var telegraph_texture: Texture2D = null:
	set(value):
		telegraph_texture = value
		_refresh_visuals()

@export var attack_texture: Texture2D = null:
	set(value):
		attack_texture = value
		_refresh_visuals()

@export_group("Motion & Feedback Timing")
@export_range(0.08, 1.5, 0.02, "suffix:s") var default_pose_2_duration: float = 0.28
@export_range(0.1, 2.0, 0.05, "suffix:s") var default_telegraph_duration: float = 0.45
@export_range(0.08, 1.0, 0.02, "suffix:s") var default_attack_duration: float = 0.24
@export_range(0.04, 0.3, 0.01, "suffix:s") var silhouette_frame_interval: float = 0.07
@export var idle_bob_enabled: bool = true:
	set(value):
		idle_bob_enabled = value
		if is_node_ready():
			_sync_process_state()
			if not idle_bob_enabled:
				_bob_offset_y = 0.0
				_apply_visual_transform()

## UI-CLEANUP-01: Replaces the AI-designed pulsing 4-corner chevron target reticle with a
## bare, static functional circle outline until a human-authored target marker is supplied.
@export var use_minimal_target_marker: bool = true:
	set(value):
		use_minimal_target_marker = value
		_refresh_visuals()
		_sync_process_state()

var _custom_height_overridden: bool = false
var _visual_root: Node2D = null
var _sprite: Sprite2D = null
var _fallback_canvas: _FallbackSilhouette = null
var _target_ring: _TargetReticle = null
var _hp_bar: _OverheadHpBar = null
var _hp_current: int = 0
var _hp_max: int = 0

var _state: VisualState = VisualState.IDLE
var _pose_slot: PoseSlot = PoseSlot.POSE_1
var _silhouette_enabled: bool = false
var _silhouette_alternate: bool = false
var _silhouette_frame_index: int = 0
var _silhouette_accum: float = 0.0
var _targeted: bool = false
var _facing_left: bool = false
var _elapsed: float = 0.0
var _bob_offset_y: float = 0.0
var _state_tween: Tween = null
var _pose_tween: Tween = null
var _silhouette_tween: Tween = null


func _ready() -> void:
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(false)

	_ensure_children()
	if enemy_preset != EnemyPreset.NONE and idle_texture == null:
		_apply_preset_textures()
	_refresh_visuals()
	_sync_process_state()
	if keep_upright:
		global_rotation = 0.0


func _process(delta: float) -> void:
	if keep_upright and not is_zero_approx(global_rotation):
		global_rotation = 0.0

	_elapsed += delta
	if idle_bob_enabled and _state != VisualState.DEFEATED:
		var amp: float = 4.5 if archetype == Archetype.BOSS else 3.0
		var speed: float = 2.6 if archetype == Archetype.BOSS else 3.4
		_bob_offset_y = sin(_elapsed * speed) * amp
		_apply_visual_transform()

	if _silhouette_enabled and _silhouette_alternate and _state != VisualState.DEFEATED:
		_silhouette_accum += delta
		var interval: float = maxf(silhouette_frame_interval, 0.03)
		if _silhouette_accum >= interval:
			_silhouette_accum = fmod(_silhouette_accum, interval)
			_silhouette_frame_index = 1 - _silhouette_frame_index
			_refresh_visuals()

	if _target_ring != null and _targeted and not use_minimal_target_marker:
		_target_ring.pulse_phase = _elapsed
		_target_ring.queue_redraw()
	if _fallback_canvas != null and _fallback_canvas.visible and _state == VisualState.TELEGRAPH:
		_fallback_canvas.pulse_phase = _elapsed
		_fallback_canvas.queue_redraw()


func _exit_tree() -> void:
	_kill_all_tweens()


## Applies one of Quinta's imported artist presets (ROBOT/STRAWBERRY normal enemy, SUITED final boss, or NONE).
## Automatically selects BOSS archetype & DEFAULT_BOSS_HEIGHT for SUITED unless display_height was explicitly overridden.
func set_enemy_preset(preset: EnemyPreset) -> void:
	enemy_preset = preset


func get_enemy_preset() -> EnemyPreset:
	return enemy_preset


## Explicitly switches between normal Pose 1 and Pose 2 without assuming gameplay semantics.
func set_pose_slot(slot: PoseSlot) -> void:
	_kill_pose_tween()
	_pose_slot = slot
	_refresh_visuals()


func get_pose_slot() -> PoseSlot:
	return _pose_slot


## Temporarily switches to Pose 2 for `duration` seconds, then returns cleanly to Pose 1.
func play_pose_2(duration: float = default_pose_2_duration) -> void:
	_kill_pose_tween()
	_pose_slot = PoseSlot.POSE_2
	_refresh_visuals()

	var safe_duration: float = maxf(duration, 0.04)
	if is_inside_tree():
		_pose_tween = create_tween()
		_pose_tween.tween_interval(safe_duration)
		_pose_tween.tween_callback(_finish_pose_2)


## Explicitly enables or disables the optional silhouette presentation state.
## Set `alternate_frames = true` to toggle between silhouette_1 and silhouette_2.
func set_silhouette_enabled(enabled: bool, alternate_frames: bool = false) -> void:
	_kill_silhouette_tween()
	_silhouette_enabled = enabled
	_silhouette_alternate = enabled and alternate_frames
	_silhouette_frame_index = 0
	_silhouette_accum = 0.0
	_refresh_visuals()
	_sync_process_state()


func is_silhouette_enabled() -> bool:
	return _silhouette_enabled


## Briefly displays the silhouette presentation state for `duration` seconds, then restores normal art.
func play_silhouette_pulse(duration: float = 0.28, alternate_frames: bool = true) -> void:
	_kill_silhouette_tween()
	_silhouette_enabled = true
	_silhouette_alternate = alternate_frames
	_silhouette_frame_index = 0
	_silhouette_accum = 0.0
	_refresh_visuals()
	_sync_process_state()

	var safe_duration: float = maxf(duration, 0.05)
	if is_inside_tree():
		_silhouette_tween = create_tween()
		_silhouette_tween.tween_interval(safe_duration)
		_silhouette_tween.tween_callback(_finish_silhouette_pulse)


func set_archetype(next_archetype: Archetype, use_default_height: bool = true) -> void:
	if use_default_height:
		_custom_height_overridden = false
	archetype = next_archetype


func get_archetype() -> Archetype:
	return archetype


func set_visual_state(state: VisualState) -> void:
	_kill_state_tween()
	_state = state
	if _visual_root != null:
		_visual_root.scale = Vector2.ONE
		_visual_root.modulate = Color.WHITE
	_refresh_visuals()
	_sync_process_state()


func get_visual_state() -> VisualState:
	return _state


## Highlights an enemy attack wind-up clearly before returning cleanly to IDLE.
func play_telegraph(duration: float = default_telegraph_duration) -> void:
	_kill_state_tween()
	_state = VisualState.TELEGRAPH
	_refresh_visuals()
	_sync_process_state()

	var safe_duration: float = maxf(duration, 0.08)
	if is_inside_tree() and _visual_root != null:
		_visual_root.scale = Vector2.ONE
		_state_tween = create_tween()
		_state_tween.tween_property(
			_visual_root,
			"scale",
			Vector2(1.12, 0.90),
			safe_duration * 0.55
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_state_tween.tween_property(
			_visual_root,
			"scale",
			Vector2(0.96, 1.08),
			safe_duration * 0.45
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_state_tween.tween_callback(_finish_timed_state)


## Plays a brief attack pop/lunge transition and returns cleanly to IDLE.
func play_attack_lunge(duration: float = default_attack_duration) -> void:
	_kill_state_tween()
	_state = VisualState.ATTACK
	_refresh_visuals()
	_sync_process_state()

	var safe_duration: float = maxf(duration, 0.06)
	if is_inside_tree() and _visual_root != null:
		var lunge_x: float = -12.0 if _facing_left else 12.0
		_visual_root.scale = Vector2(1.14, 0.92)
		_visual_root.position = visual_offset + Vector2(lunge_x, _bob_offset_y)
		_state_tween = create_tween()
		_state_tween.set_parallel(true)
		_state_tween.tween_property(
			_visual_root,
			"scale",
			Vector2.ONE,
			safe_duration
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_state_tween.tween_property(
			_visual_root,
			"position",
			visual_offset + Vector2(0.0, _bob_offset_y),
			safe_duration
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_state_tween.chain().tween_callback(_finish_timed_state)


## Pure visual shrink-and-fade presentation for defeat. Never frees the parent gameplay node.
func play_defeat_effect(duration: float = 0.24) -> void:
	_kill_all_tweens()
	_state = VisualState.DEFEATED
	_targeted = false
	_silhouette_enabled = false
	_silhouette_alternate = false
	_refresh_visuals()
	_refresh_hp_bar()
	_sync_process_state()

	var safe_duration: float = maxf(duration, 0.05)
	if is_inside_tree() and _visual_root != null:
		_state_tween = create_tween()
		_state_tween.set_parallel(true)
		_state_tween.tween_property(
			_visual_root,
			"scale",
			Vector2(0.25, 0.25),
			safe_duration
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_state_tween.tween_property(
			_visual_root,
			"modulate",
			Color(1.0, 1.0, 1.0, 0.0),
			safe_duration
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## QA-09: Readable 1.00s Boss defeat presentation (0.00-0.60s gentle opacity pulse,
## 0.60-1.00s smooth fade-out) using existing boss sprite. Never frees parent gameplay node.
func play_boss_defeat_effect(duration: float = 1.0) -> void:
	_kill_all_tweens()
	_state = VisualState.DEFEATED
	_targeted = false
	_silhouette_enabled = false
	_silhouette_alternate = false
	_refresh_visuals()
	_refresh_hp_bar()
	_sync_process_state()

	var safe_duration: float = maxf(duration, 0.2)
	if is_inside_tree() and _visual_root != null:
		_visual_root.modulate = Color.WHITE
		var pulse_step: float = safe_duration * 0.10
		var fade_duration: float = safe_duration * 0.40
		_state_tween = create_tween()
		# 0.00s - 0.60s: Gentle non-strobing opacity flicker
		_state_tween.tween_property(_visual_root, "modulate:a", 0.52, pulse_step).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_state_tween.tween_property(_visual_root, "modulate:a", 0.94, pulse_step).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_state_tween.tween_property(_visual_root, "modulate:a", 0.48, pulse_step).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_state_tween.tween_property(_visual_root, "modulate:a", 0.88, pulse_step).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_state_tween.tween_property(_visual_root, "modulate:a", 0.44, pulse_step).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_state_tween.tween_property(_visual_root, "modulate:a", 0.82, pulse_step).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		# 0.60s - 1.00s: Smooth fade-out with gentle settle
		_state_tween.tween_property(_visual_root, "modulate:a", 0.0, fade_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_state_tween.parallel().tween_property(_visual_root, "scale", Vector2(0.92, 0.92), fade_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Restores scale, modulate, normal Pose 1, non-silhouette state, and IDLE visual cleanly.
func reset_visual() -> void:
	_kill_all_tweens()
	_state = VisualState.IDLE
	_pose_slot = PoseSlot.POSE_1
	_silhouette_enabled = false
	_silhouette_alternate = false
	_silhouette_frame_index = 0
	_silhouette_accum = 0.0
	_bob_offset_y = 0.0
	if _visual_root != null:
		_visual_root.scale = Vector2.ONE
		_visual_root.modulate = Color.WHITE
	_refresh_visuals()
	_apply_visual_transform()
	_refresh_hp_bar()
	_sync_process_state()


func set_targeted(targeted: bool) -> void:
	_targeted = targeted
	if _target_ring != null:
		_target_ring.visible = _targeted and _state != VisualState.DEFEATED
		_target_ring.queue_redraw()
	_sync_process_state()


func is_targeted() -> bool:
	return _targeted


func set_facing_left(facing_left: bool) -> void:
	_facing_left = facing_left
	if _sprite != null:
		_sprite.flip_h = _facing_left
	if _fallback_canvas != null:
		_fallback_canvas.scale.x = -1.0 if _facing_left else 1.0


func is_facing_left() -> bool:
	return _facing_left


func uses_artist_textures() -> bool:
	return idle_texture != null


## Returns the unified visual CanvasItem suitable for CombatFeedback.play_hit().
func get_visual_target() -> CanvasItem:
	return _visual_root


func get_sprite() -> Sprite2D:
	return _sprite


func _apply_preset_textures() -> void:
	if enemy_preset == EnemyPreset.NONE:
		idle_texture = null
		pose_2_texture = null
		silhouette_1_texture = null
		silhouette_2_texture = null
		return
	if not PRESET_PATHS.has(enemy_preset):
		return
	var entry: Dictionary = PRESET_PATHS[enemy_preset] as Dictionary
	idle_texture = ResourceLoader.load(str(entry[&"pose_1"])) as Texture2D
	pose_2_texture = ResourceLoader.load(str(entry[&"pose_2"])) as Texture2D
	silhouette_1_texture = ResourceLoader.load(str(entry[&"sil_1"])) as Texture2D
	silhouette_2_texture = ResourceLoader.load(str(entry[&"sil_2"])) as Texture2D


func _finish_timed_state() -> void:
	_state_tween = null
	if _state == VisualState.DEFEATED:
		return
	_state = VisualState.IDLE
	if _visual_root != null:
		_visual_root.scale = Vector2.ONE
	_refresh_visuals()
	_apply_visual_transform()
	_refresh_hp_bar()
	_sync_process_state()


func _finish_pose_2() -> void:
	_pose_tween = null
	if _state == VisualState.DEFEATED:
		return
	_pose_slot = PoseSlot.POSE_1
	_refresh_visuals()


func _finish_silhouette_pulse() -> void:
	_silhouette_tween = null
	_silhouette_enabled = false
	_silhouette_alternate = false
	_silhouette_frame_index = 0
	_silhouette_accum = 0.0
	_refresh_visuals()
	_sync_process_state()


func _kill_state_tween() -> void:
	if _state_tween != null and _state_tween.is_valid():
		_state_tween.kill()
	_state_tween = null


func _kill_pose_tween() -> void:
	if _pose_tween != null and _pose_tween.is_valid():
		_pose_tween.kill()
	_pose_tween = null


func _kill_silhouette_tween() -> void:
	if _silhouette_tween != null and _silhouette_tween.is_valid():
		_silhouette_tween.kill()
	_silhouette_tween = null


func _kill_all_tweens() -> void:
	_kill_state_tween()
	_kill_pose_tween()
	_kill_silhouette_tween()


func _ensure_children() -> void:
	if _target_ring == null:
		_target_ring = _TargetReticle.new()
		_target_ring.name = "TargetReticle"
		_target_ring.z_index = -1
		add_child(_target_ring)

	if _visual_root == null:
		_visual_root = Node2D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)

	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "EnemySprite"
		_sprite.centered = true
		_visual_root.add_child(_sprite)

	if _fallback_canvas == null:
		_fallback_canvas = _FallbackSilhouette.new()
		_fallback_canvas.name = "FallbackSilhouette"
		_visual_root.add_child(_fallback_canvas)

	if _hp_bar == null:
		_hp_bar = _OverheadHpBar.new()
		_hp_bar.name = "OverheadHpBar"
		_hp_bar.z_index = 4
		_hp_bar.visible = false
		add_child(_hp_bar)


func _refresh_visuals() -> void:
	if _visual_root == null:
		return

	var has_art: bool = uses_artist_textures()
	if _sprite != null:
		_sprite.visible = has_art
		if has_art:
			_sprite.texture = _resolve_active_texture()
			_sprite.flip_h = _facing_left
			var ref_height: float = _resolve_reference_body_height(_sprite.texture)
			var uniform_scale: float = display_height / ref_height
			_sprite.scale = Vector2(uniform_scale, uniform_scale)
			if _state == VisualState.TELEGRAPH and telegraph_texture == null and not _silhouette_enabled:
				_sprite.self_modulate = Color(1.0, 0.72, 0.56, 1.0)
			else:
				_sprite.self_modulate = Color.WHITE

	if _fallback_canvas != null:
		_fallback_canvas.visible = not has_art
		_fallback_canvas.is_boss = (archetype == Archetype.BOSS)
		_fallback_canvas.body_height = display_height
		_fallback_canvas.visual_state = _state
		_fallback_canvas.scale.x = -1.0 if _facing_left else 1.0
		_fallback_canvas.queue_redraw()

	if _target_ring != null:
		_target_ring.radius = display_height * (0.52 if archetype == Archetype.BOSS else 0.54)
		_target_ring.is_boss = (archetype == Archetype.BOSS)
		_target_ring.minimal_mode = use_minimal_target_marker
		_target_ring.visible = _targeted and _state != VisualState.DEFEATED
		_target_ring.position = visual_offset
		_target_ring.queue_redraw()

	_apply_visual_transform()


func _resolve_reference_body_height(tex: Texture2D) -> float:
	if enemy_preset != EnemyPreset.NONE and PRESET_BODY_HEIGHTS.has(enemy_preset):
		return float(PRESET_BODY_HEIGHTS[enemy_preset])
	if tex != null:
		return maxf(tex.get_size().y, 1.0)
	return 256.0


func _resolve_active_texture() -> Texture2D:
	if _silhouette_enabled:
		if _silhouette_frame_index == 1 and silhouette_2_texture != null:
			return silhouette_2_texture
		if silhouette_1_texture != null:
			return silhouette_1_texture
		if silhouette_2_texture != null:
			return silhouette_2_texture

	if _state == VisualState.TELEGRAPH and telegraph_texture != null:
		return telegraph_texture
	if _state == VisualState.ATTACK and attack_texture != null:
		return attack_texture

	if _pose_slot == PoseSlot.POSE_2 and pose_2_texture != null:
		return pose_2_texture
	return idle_texture


## Updates the compact reactive overhead HP bar above this enemy (QA-12).
func set_hp_display(current_hp: int, max_hp: int) -> void:
	_hp_current = maxi(current_hp, 0)
	_hp_max = maxi(max_hp, 0)
	_refresh_hp_bar()


func get_hp_bar_node() -> Node2D:
	return _hp_bar


func _refresh_hp_bar() -> void:
	if _hp_bar == null:
		return
	var show_bar: bool = _hp_max > 0 and _hp_current > 0 and _state != VisualState.DEFEATED
	_hp_bar.visible = show_bar
	if show_bar:
		_hp_bar.ratio = clampf(float(_hp_current) / float(_hp_max), 0.0, 1.0)
		_hp_bar.bar_width = 88.0 if archetype == Archetype.BOSS else 54.0
		_hp_bar.bar_height = 9.0 if archetype == Archetype.BOSS else 7.0
		_hp_bar.position = visual_offset + Vector2(0.0, -display_height * 0.5 - 12.0)
		_hp_bar.queue_redraw()


func _apply_visual_transform() -> void:
	if _visual_root != null:
		_visual_root.position = visual_offset + Vector2(0.0, _bob_offset_y)
	if _target_ring != null:
		_target_ring.position = visual_offset
	_refresh_hp_bar()


func _sync_process_state() -> void:
	if not is_node_ready():
		return
	var needs_tick: bool = (
		keep_upright
		or (idle_bob_enabled and _state != VisualState.DEFEATED)
		or (_silhouette_enabled and _silhouette_alternate and _state != VisualState.DEFEATED)
		or (_targeted and not use_minimal_target_marker and _state != VisualState.DEFEATED)
		or _state == VisualState.TELEGRAPH
	)
	set_process(needs_tick)


class _TargetReticle extends Node2D:
	var radius: float = 40.0
	var is_boss: bool = false
	var minimal_mode: bool = true
	var pulse_phase: float = 0.0

	func _draw() -> void:
		if minimal_mode:
			# QA-13: Artist-aligned orange corner brackets (Akbar Tutorial 160:765 / 160:850) on active target only.
			var half_w: float = radius * (0.72 if is_boss else 0.66)
			var half_h: float = radius * (0.94 if is_boss else 0.90)
			var arm: float = 16.0 if is_boss else 12.0
			var stroke_col: Color = Color(0.9176, 0.5882, 0.1294, 0.96)
			var back_col: Color = Color(0.16, 0.10, 0.08, 0.72)
			var corners: Array[Vector2] = [
				Vector2(-half_w, -half_h),
				Vector2(half_w, -half_h),
				Vector2(-half_w, half_h),
				Vector2(half_w, half_h),
			]
			for corner: Vector2 in corners:
				var sx: float = -1.0 if corner.x > 0.0 else 1.0
				var sy: float = -1.0 if corner.y > 0.0 else 1.0
				var pts: PackedVector2Array = PackedVector2Array([
					corner + Vector2(sx * arm, 0.0),
					corner,
					corner + Vector2(0.0, sy * arm),
				])
				draw_polyline(pts, back_col, 5.4, true)
				draw_polyline(pts, stroke_col, 3.0, true)
			return

		var pulse: float = 1.0 + sin(pulse_phase * 6.0) * 0.07
		var rx: float = radius * pulse
		var ry: float = radius * 0.42 * pulse
		var y_center: float = radius * 0.68
		var ring_color: Color = Color(1.0, 0.84, 0.28, 0.92) if not is_boss else Color(1.0, 0.44, 0.34, 0.95)
		var outer_points: PackedVector2Array = PackedVector2Array()
		var segments: int = 32
		for idx: int in range(segments + 1):
			var angle: float = (float(idx) / float(segments)) * TAU
			outer_points.append(Vector2(cos(angle) * rx, y_center + sin(angle) * ry))
		draw_polyline(outer_points, Color(0.14, 0.07, 0.12, 0.72), 5.0, true)
		draw_polyline(outer_points, ring_color, 2.6, true)

		var c_dist: float = radius * 0.88 * pulse
		var c_len: float = 10.0 if not is_boss else 14.0
		var corners: Array[Vector2] = [
			Vector2(-c_dist, -c_dist * 0.82),
			Vector2(c_dist, -c_dist * 0.82),
			Vector2(-c_dist, c_dist * 0.72),
			Vector2(c_dist, c_dist * 0.72),
		]
		for corner: Vector2 in corners:
			var sx: float = -1.0 if corner.x > 0.0 else 1.0
			var sy: float = -1.0 if corner.y > 0.0 else 1.0
			draw_line(corner, corner + Vector2(sx * c_len, 0.0), ring_color, 2.8, true)
			draw_line(corner, corner + Vector2(0.0, sy * c_len), ring_color, 2.8, true)


class _FallbackSilhouette extends Node2D:
	var is_boss: bool = false
	var body_height: float = 72.0
	var visual_state: int = 0
	var pulse_phase: float = 0.0

	func _draw() -> void:
		var half_h: float = body_height * 0.5
		var half_w: float = half_h * (0.86 if is_boss else 0.78)
		var is_telegraph: bool = visual_state == EnemyVisual.VisualState.TELEGRAPH
		var is_attack: bool = visual_state == EnemyVisual.VisualState.ATTACK

		var shadow_pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(20):
			var a: float = (float(i) / 20.0) * TAU
			shadow_pts.append(Vector2(cos(a) * half_w * 0.85, half_h * 0.86 + sin(a) * half_h * 0.22))
		draw_colored_polygon(shadow_pts, Color(0.11, 0.14, 0.24, 0.28))

		var ink: Color = Color(0.14, 0.09, 0.22, 1.0)
		var body_fill: Color = Color(0.32, 0.21, 0.52, 1.0) if is_boss else Color(0.24, 0.28, 0.48, 1.0)
		var accent_fill: Color = Color(0.95, 0.29, 0.45, 1.0) if is_boss else Color(0.92, 0.40, 0.52, 1.0)
		var core_fill: Color = Color(1.0, 0.82, 0.36, 1.0) if is_boss else Color(0.46, 0.92, 0.96, 1.0)

		if is_telegraph:
			var flash: float = 0.5 + 0.5 * sin(pulse_phase * 22.0)
			body_fill = body_fill.lerp(Color(0.86, 0.22, 0.20, 1.0), 0.55 + flash * 0.35)
			accent_fill = Color(1.0, 0.84, 0.24, 1.0)
			core_fill = Color(1.0, 0.96, 0.72, 1.0)
		elif is_attack:
			body_fill = body_fill.lerp(Color(0.95, 0.34, 0.34, 1.0), 0.45)
			core_fill = Color(1.0, 0.95, 0.80, 1.0)

		if is_boss:
			_draw_boss(half_w, half_h, ink, body_fill, accent_fill, core_fill, is_telegraph)
		else:
			_draw_mob(half_w, half_h, ink, body_fill, accent_fill, core_fill, is_telegraph)

	func _draw_mob(
		hw: float,
		hh: float,
		ink: Color,
		body_fill: Color,
		accent_fill: Color,
		core_fill: Color,
		is_telegraph: bool
	) -> void:
		var outer: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, -hh * 0.86),
			Vector2(hw * 0.92, -hh * 0.12),
			Vector2(hw * 0.62, hh * 0.68),
			Vector2(0.0, hh * 0.82),
			Vector2(-hw * 0.62, hh * 0.68),
			Vector2(-hw * 0.92, -hh * 0.12),
		])
		draw_colored_polygon(outer, body_fill)
		var outline: PackedVector2Array = outer.duplicate()
		outline.append(outer[0])
		draw_polyline(outline, ink, 3.2, true)

		var visor: PackedVector2Array = PackedVector2Array([
			Vector2(-hw * 0.56, -hh * 0.14),
			Vector2(hw * 0.56, -hh * 0.14),
			Vector2(hw * 0.44, hh * 0.24),
			Vector2(-hw * 0.44, hh * 0.24),
		])
		draw_colored_polygon(visor, ink)
		var eye: PackedVector2Array = PackedVector2Array([
			Vector2(hw * 0.10, -hh * 0.08),
			Vector2(hw * 0.32, hh * 0.05),
			Vector2(hw * 0.10, hh * 0.18),
			Vector2(-hw * 0.12, hh * 0.05),
		])
		draw_colored_polygon(eye, core_fill)

		var wing_l: Rect2 = Rect2(-hw * 1.14, -hh * 0.52, hw * 0.32, hh * 0.36)
		var wing_r: Rect2 = Rect2(hw * 0.82, -hh * 0.52, hw * 0.32, hh * 0.36)
		draw_rect(wing_l, accent_fill, true)
		draw_rect(wing_l, ink, false, 2.2)
		draw_rect(wing_r, accent_fill, true)
		draw_rect(wing_r, ink, false, 2.2)

		if is_telegraph:
			draw_arc(Vector2.ZERO, hh * 0.96, 0.0, TAU, 28, Color(1.0, 0.42, 0.24, 0.85), 3.0, true)

	func _draw_boss(
		hw: float,
		hh: float,
		ink: Color,
		body_fill: Color,
		accent_fill: Color,
		core_fill: Color,
		is_telegraph: bool
	) -> void:
		draw_arc(Vector2(0.0, -hh * 0.06), hh * 0.84, 0.0, TAU, 36, Color(accent_fill.r, accent_fill.g, accent_fill.b, 0.42), 5.0, true)

		var crest: PackedVector2Array = PackedVector2Array([
			Vector2(-hw * 0.62, -hh * 0.54),
			Vector2(-hw * 0.36, -hh * 0.98),
			Vector2(-hw * 0.14, -hh * 0.66),
			Vector2(0.0, -hh * 1.08),
			Vector2(hw * 0.14, -hh * 0.66),
			Vector2(hw * 0.36, -hh * 0.98),
			Vector2(hw * 0.62, -hh * 0.54),
		])
		draw_colored_polygon(crest, accent_fill)
		var crest_outline: PackedVector2Array = crest.duplicate()
		crest_outline.append(crest[0])
		draw_polyline(crest_outline, ink, 3.4, true)

		var hull: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, -hh * 0.70),
			Vector2(hw * 0.94, -hh * 0.24),
			Vector2(hw * 0.78, hh * 0.56),
			Vector2(0.0, hh * 0.86),
			Vector2(-hw * 0.78, hh * 0.56),
			Vector2(-hw * 0.94, -hh * 0.24),
		])
		draw_colored_polygon(hull, body_fill)
		var hull_outline: PackedVector2Array = hull.duplicate()
		hull_outline.append(hull[0])
		draw_polyline(hull_outline, ink, 4.0, true)

		var core_outer: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, -hh * 0.38),
			Vector2(hw * 0.46, 0.0),
			Vector2(0.0, hh * 0.38),
			Vector2(-hw * 0.46, 0.0),
		])
		draw_colored_polygon(core_outer, ink)
		var core_inner: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, -hh * 0.26),
			Vector2(hw * 0.30, 0.0),
			Vector2(0.0, hh * 0.26),
			Vector2(-hw * 0.30, 0.0),
		])
		draw_colored_polygon(core_inner, core_fill)

		var shard_l: PackedVector2Array = PackedVector2Array([
			Vector2(-hw * 1.24, -hh * 0.12),
			Vector2(-hw * 1.00, -hh * 0.42),
			Vector2(-hw * 0.94, hh * 0.24),
		])
		var shard_r: PackedVector2Array = PackedVector2Array([
			Vector2(hw * 1.24, -hh * 0.12),
			Vector2(hw * 1.00, -hh * 0.42),
			Vector2(hw * 0.94, hh * 0.24),
		])
		draw_colored_polygon(shard_l, accent_fill)
		draw_colored_polygon(shard_r, accent_fill)

		if is_telegraph:
			draw_arc(Vector2.ZERO, hh * 1.02, 0.0, TAU, 36, Color(1.0, 0.36, 0.18, 0.90), 4.0, true)


class _OverheadHpBar extends Node2D:
	var ratio: float = 1.0
	var bar_width: float = 54.0
	var bar_height: float = 7.0

	func _draw() -> void:
		var half_w: float = bar_width * 0.5
		var half_h: float = bar_height * 0.5
		var outer_rect: Rect2 = Rect2(-half_w - 2.0, -half_h - 2.0, bar_width + 4.0, bar_height + 4.0)
		var border_rect: Rect2 = Rect2(-half_w - 1.0, -half_h - 1.0, bar_width + 2.0, bar_height + 2.0)
		var bg_rect: Rect2 = Rect2(-half_w, -half_h, bar_width, bar_height)
		draw_rect(outer_rect, Color(0.14, 0.08, 0.10, 0.85), true)
		draw_rect(border_rect, Color(0.99, 0.98, 0.96, 0.95), true)
		draw_rect(bg_rect, Color(0.24, 0.12, 0.14, 0.92), true)
		var fill_w: float = clampf(ratio, 0.0, 1.0) * bar_width
		if fill_w > 0.5:
			var fill_rect: Rect2 = Rect2(-half_w, -half_h, fill_w, bar_height)
			draw_rect(fill_rect, Color(0.90, 0.16, 0.16, 1.0), true)
