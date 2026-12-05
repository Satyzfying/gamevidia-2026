class_name EnemyVisual
extends Node2D

## Reusable enemy and boss visual presentation component (VIS-09).
##
## Ownership & boundaries:
##   - Pure visual presentation layer ready for both immediate stylized Godot-native
##     Mob/Boss silhouettes and instant drop-in replacement with artist-approved PNGs
##     (`idle_texture`, `telegraph_texture`, `attack_texture`) once supplied.
##   - Does NOT modify enemy HP, damage, attacks, targeting, collision shapes, or
##     parent lifecycle (never frees its parent), and never subscribes to EventBus.
##   - Preserves upright orientation (`keep_upright = true`) even under rotating parents.
##
## Public API:
##   - set_archetype(archetype: Archetype) -> void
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

enum VisualState {
	IDLE,
	TELEGRAPH,
	ATTACK,
	DEFEATED,
}

const DEFAULT_MOB_HEIGHT: float = 72.0
const DEFAULT_BOSS_HEIGHT: float = 128.0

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

@export_group("Optional Artist Textures (Drop-In Ready)")
@export var idle_texture: Texture2D = null:
	set(value):
		idle_texture = value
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
@export_range(0.1, 2.0, 0.05, "suffix:s") var default_telegraph_duration: float = 0.45
@export_range(0.08, 1.0, 0.02, "suffix:s") var default_attack_duration: float = 0.24
@export var idle_bob_enabled: bool = true:
	set(value):
		idle_bob_enabled = value
		if is_node_ready():
			_sync_process_state()
			if not idle_bob_enabled:
				_bob_offset_y = 0.0
				_apply_visual_transform()

var _custom_height_overridden: bool = false
var _visual_root: Node2D = null
var _sprite: Sprite2D = null
var _fallback_canvas: _FallbackSilhouette = null
var _target_ring: _TargetReticle = null

var _state: VisualState = VisualState.IDLE
var _targeted: bool = false
var _facing_left: bool = false
var _elapsed: float = 0.0
var _bob_offset_y: float = 0.0
var _state_tween: Tween = null


func _ready() -> void:
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(false)

	_ensure_children()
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

	if _target_ring != null and _targeted:
		_target_ring.pulse_phase = _elapsed
		_target_ring.queue_redraw()
	if _fallback_canvas != null and _fallback_canvas.visible and _state == VisualState.TELEGRAPH:
		_fallback_canvas.pulse_phase = _elapsed
		_fallback_canvas.queue_redraw()


func _exit_tree() -> void:
	_kill_state_tween()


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


## Highlights an enemy/boss attack wind-up clearly before returning cleanly to IDLE.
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


## Plays a brief attack pop/pose transition and returns cleanly to IDLE.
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
	_kill_state_tween()
	_state = VisualState.DEFEATED
	_targeted = false
	_refresh_visuals()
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


## Restores scale, modulate, facing-neutral state, and IDLE visual cleanly.
func reset_visual() -> void:
	_kill_state_tween()
	_state = VisualState.IDLE
	_bob_offset_y = 0.0
	if _visual_root != null:
		_visual_root.scale = Vector2.ONE
		_visual_root.modulate = Color.WHITE
	_refresh_visuals()
	_apply_visual_transform()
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


func _finish_timed_state() -> void:
	_state_tween = null
	if _state == VisualState.DEFEATED:
		return
	_state = VisualState.IDLE
	if _visual_root != null:
		_visual_root.scale = Vector2.ONE
	_refresh_visuals()
	_apply_visual_transform()
	_sync_process_state()


func _kill_state_tween() -> void:
	if _state_tween != null and _state_tween.is_valid():
		_state_tween.kill()
	_state_tween = null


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


func _refresh_visuals() -> void:
	if _visual_root == null:
		return

	var has_art: bool = uses_artist_textures()
	if _sprite != null:
		_sprite.visible = has_art
		if has_art:
			_sprite.texture = _resolve_state_texture()
			_sprite.flip_h = _facing_left
			var tex_height: float = maxf(_sprite.texture.get_size().y, 1.0)
			var uniform_scale: float = display_height / tex_height
			_sprite.scale = Vector2(uniform_scale, uniform_scale)
			if _state == VisualState.TELEGRAPH and telegraph_texture == null:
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
		_target_ring.radius = display_height * (0.52 if archetype == Archetype.BOSS else 0.56)
		_target_ring.is_boss = (archetype == Archetype.BOSS)
		_target_ring.visible = _targeted and _state != VisualState.DEFEATED
		_target_ring.position = visual_offset
		_target_ring.queue_redraw()

	_apply_visual_transform()


func _resolve_state_texture() -> Texture2D:
	match _state:
		VisualState.TELEGRAPH:
			return telegraph_texture if telegraph_texture != null else idle_texture
		VisualState.ATTACK:
			return attack_texture if attack_texture != null else idle_texture
		_:
			return idle_texture


func _apply_visual_transform() -> void:
	if _visual_root != null:
		_visual_root.position = visual_offset + Vector2(0.0, _bob_offset_y)
	if _target_ring != null:
		_target_ring.position = visual_offset


func _sync_process_state() -> void:
	if not is_node_ready():
		return
	var needs_tick: bool = (
		keep_upright
		or (idle_bob_enabled and _state != VisualState.DEFEATED)
		or (_targeted and _state != VisualState.DEFEATED)
		or _state == VisualState.TELEGRAPH
	)
	set_process(needs_tick)


class _TargetReticle extends Node2D:
	var radius: float = 40.0
	var is_boss: bool = false
	var pulse_phase: float = 0.0

	func _draw() -> void:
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

		# Four crisp lock-on corner chevrons around the enemy silhouette.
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

		# Ground shadow for crisp separation from Ivy's bright daytime hills and sky.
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
		# Corrupted Glitch-Frame diamond construct (crisp stylized placeholder until artist PNG).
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

		# Inner corrupted visor band + glowing eye diamond.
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

		# Floating magenta pixel-glitch wings on upper flanks.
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
		# Grand AI-Overlord crowned monolith silhouette (clearly reads as Boss vs Mob/Player).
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

		# Faceted glowing core prism.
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

		# Flanking floating glitch monolith shards.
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
