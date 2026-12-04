class_name CombatFeedback
extends Node2D

## Lightweight, reusable combat feedback and game-juice component (VIS-04).
##
## Ownership & boundaries:
##   - Pure visual presentation component. Does NOT calculate or apply damage, healing,
##     ultimate consumption, phase changes, or victory/defeat conditions.
##   - Does NOT subscribe to EventBus (a spell cast does not imply a hit) and does NOT
##     modify Engine.time_scale, create global singletons, or take ownership of cameras.
##   - Designed for GL Compatibility and single-threaded Web exports (zero custom shaders,
##     zero external dependencies, zero AI-generated assets, zero physics/input blocking).
##
## Coordinate space:
##   - All `world_position: Vector2` parameters expect 2D world-space (`global_position`)
##     coordinates in the active gameplay stage's CanvasItem coordinate space.
##   - Spawned temporary visual nodes use `top_level = true` with `z_as_relative = false`
##     at `effects_z_index` so they render cleanly above gameplay entities, follow any
##     active stage Camera2D, and remain below CanvasLayer UI (GameplayHud is layer 10).
##
## Public API:
##   - play_hit(target: CanvasItem, flash_duration: float = default_hit_flash_duration) -> void
##   - show_damage(world_position: Vector2, amount: int) -> void
##   - show_heal(world_position: Vector2, amount: int) -> void
##   - play_impact(world_position: Vector2) -> void
##   - play_ultimate(world_position: Vector2) -> void
##   - shake_camera(camera: Camera2D, strength: float = default_shake_strength, duration: float = default_shake_duration) -> void
##   - clear_all_effects() -> void

const COLOR_HIT_FLASH_PEAK: Color = Color(2.4, 2.05, 1.95, 1.0)
const COLOR_HIT_FLASH_REBOUND: Color = Color(1.0, 0.56, 0.56, 1.0)

const COLOR_DAMAGE_TEXT: Color = Color(1.0, 0.32, 0.34, 1.0)
const COLOR_DAMAGE_OUTLINE: Color = Color(0.11, 0.14, 0.22, 0.96)
const COLOR_HEAL_TEXT: Color = Color(0.35, 0.90, 0.48, 1.0)
const COLOR_HEAL_OUTLINE: Color = Color(0.08, 0.20, 0.15, 0.96)

const COLOR_IMPACT_PRIMARY: Color = Color(0.95, 0.60, 0.35, 1.0)
const COLOR_IMPACT_ACCENT: Color = Color(1.0, 0.92, 0.72, 1.0)
const COLOR_IMPACT_ROSE: Color = Color(0.91, 0.39, 0.64, 1.0)

const COLOR_ULT_ROSE: Color = Color(0.91, 0.39, 0.64, 1.0)
const COLOR_ULT_GOLD: Color = Color(0.93, 0.67, 0.40, 1.0)
const COLOR_ULT_LIME: Color = Color(0.82, 0.93, 0.40, 1.0)
const COLOR_ULT_CORE: Color = Color(1.0, 0.97, 0.88, 1.0)

const FLOATING_JITTER_OFFSETS: Array[float] = [
	0.0, -14.0, 14.0, -8.0, 18.0, -18.0, 8.0,
]
const SHAKE_MIN_STEPS: int = 4
const SHAKE_MAX_STEPS: int = 12

## Rendering Z-index for local bursts and floating numbers (stays inside stage layer, below CanvasLayer HUD).
@export var effects_z_index: int = 40

@export_group("Effect Caps")
## Maximum concurrent floating damage/heal numbers before recycling the oldest entry.
@export_range(4, 64, 1) var max_active_floating_numbers: int = 24
## Maximum concurrent local impact/ultimate bursts before recycling the oldest entry.
@export_range(4, 64, 1) var max_active_bursts: int = 24

@export_group("Timing & Motion")
## Total hit-flash duration in seconds on a supplied CanvasItem target.
@export_range(0.05, 0.6, 0.01, "suffix:s") var default_hit_flash_duration: float = 0.15
## Lifetime of floating damage numbers in seconds.
@export_range(0.2, 2.0, 0.05, "suffix:s") var damage_number_duration: float = 0.70
## Lifetime of floating healing numbers in seconds.
@export_range(0.2, 2.0, 0.05, "suffix:s") var heal_number_duration: float = 0.78
## Upward rise distance in pixels for floating numbers.
@export_range(16.0, 160.0, 2.0, "suffix:px") var floating_rise_distance: float = 58.0
## Lifetime of basic local impact bursts in seconds.
@export_range(0.1, 1.0, 0.02, "suffix:s") var impact_duration: float = 0.28
## Lifetime of local ultimate bursts in seconds.
@export_range(0.2, 1.2, 0.02, "suffix:s") var ultimate_duration: float = 0.56

@export_group("Optional Camera Shake")
## Default camera shake amplitude in pixels when shake_camera() is called with default strength.
@export_range(1.0, 32.0, 0.5, "suffix:px") var default_shake_strength: float = 7.0
## Default camera shake duration in seconds when shake_camera() is called with default duration.
@export_range(0.05, 0.6, 0.01, "suffix:s") var default_shake_duration: float = 0.18


class _HitFlashState extends RefCounted:
	var target_id: int = 0
	var target_ref: WeakRef = null
	var original_modulate: Color = Color.WHITE
	var tween: Tween = null
	var exit_callable: Callable = Callable()


class _CameraShakeState extends RefCounted:
	var camera_id: int = 0
	var camera_ref: WeakRef = null
	var applied_offset: Vector2 = Vector2.ZERO
	var tween: Tween = null
	var exit_callable: Callable = Callable()


class _PainterlyBurst extends Node2D:
	var progress: float = 0.0:
		set(value):
			progress = clampf(value, 0.0, 1.0)
			queue_redraw()
	var is_ultimate: bool = false
	var phase_angle: float = 0.0

	func _draw() -> void:
		if is_ultimate:
			_draw_ultimate_burst()
		else:
			_draw_basic_impact()

	func _draw_basic_impact() -> void:
		var t: float = progress
		var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
		var alpha: float = clampf(1.0 - pow(t, 1.6), 0.0, 1.0)
		if alpha <= 0.005:
			return

		# Brief bright center spark
		if t < 0.45:
			var core_t: float = 1.0 - (t / 0.45)
			var core_radius: float = lerpf(6.0, 18.0, core_t)
			var core_col: Color = Color(COLOR_IMPACT_ACCENT.r, COLOR_IMPACT_ACCENT.g, COLOR_IMPACT_ACCENT.b, core_t * 0.90)
			draw_circle(Vector2.ZERO, core_radius, core_col)

		# Expanding painterly outer ring
		var ring_radius: float = lerpf(10.0, 46.0, ease_out)
		var ring_width: float = lerpf(5.5, 1.2, t)
		var ring_col: Color = Color(COLOR_IMPACT_PRIMARY.r, COLOR_IMPACT_PRIMARY.g, COLOR_IMPACT_PRIMARY.b, alpha * 0.92)
		draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 28, ring_col, ring_width, true)

		# 7 radial paint-flick strokes and droplets
		var ray_count: int = 7
		for idx: int in range(ray_count):
			var angle: float = phase_angle + (TAU * float(idx) / float(ray_count))
			var dir: Vector2 = Vector2(cos(angle), sin(angle))
			var alt: float = 1.0 if (idx % 2 == 0) else 0.78
			var start_dist: float = lerpf(6.0, 34.0 * alt, ease_out)
			var end_dist: float = lerpf(18.0 * alt, 56.0 * alt, ease_out)
			var stroke_col: Color = COLOR_IMPACT_ROSE if (idx % 3 == 0) else COLOR_IMPACT_PRIMARY
			stroke_col.a = alpha
			draw_line(dir * start_dist, dir * end_dist, stroke_col, lerpf(4.2, 1.0, t), true)

			var drop_dist: float = lerpf(14.0, 62.0 * alt, ease_out)
			var drop_radius: float = lerpf(3.6, 0.8, t)
			var drop_col: Color = COLOR_IMPACT_ACCENT
			drop_col.a = alpha * 0.95
			draw_circle(dir * drop_dist, drop_radius, drop_col)

	func _draw_ultimate_burst() -> void:
		var t: float = progress
		var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
		var outer_alpha: float = clampf(1.0 - pow(t, 1.45), 0.0, 1.0)
		if outer_alpha <= 0.005:
			return

		# Local soft luminous golden-pink bloom (localized; never obscures full screen)
		if t < 0.72:
			var bloom_t: float = 1.0 - (t / 0.72)
			var halo_radius: float = lerpf(28.0, 78.0, ease_out)
			var halo_col: Color = Color(COLOR_ULT_GOLD.r, COLOR_ULT_GOLD.g, COLOR_ULT_GOLD.b, bloom_t * 0.28)
			draw_circle(Vector2.ZERO, halo_radius, halo_col)

		if t < 0.42:
			var core_t: float = 1.0 - (t / 0.42)
			var core_col: Color = Color(COLOR_ULT_CORE.r, COLOR_ULT_CORE.g, COLOR_ULT_CORE.b, core_t * 0.92)
			draw_circle(Vector2.ZERO, lerpf(12.0, 34.0, core_t), core_col)

		# Primary rose-pink shockwave ring
		var ring1_radius: float = lerpf(18.0, 108.0, ease_out)
		var ring1_width: float = lerpf(9.0, 1.6, t)
		var ring1_col: Color = Color(COLOR_ULT_ROSE.r, COLOR_ULT_ROSE.g, COLOR_ULT_ROSE.b, outer_alpha * 0.94)
		draw_arc(Vector2.ZERO, ring1_radius, 0.0, TAU, 40, ring1_col, ring1_width, true)

		# Secondary slightly staggered gold-lime inner ring
		if t > 0.08:
			var t2: float = clampf((t - 0.08) / 0.92, 0.0, 1.0)
			var ease2: float = 1.0 - pow(1.0 - t2, 2.5)
			var alpha2: float = clampf(1.0 - pow(t2, 1.5), 0.0, 1.0)
			var ring2_radius: float = lerpf(10.0, 82.0, ease2)
			var ring2_col: Color = Color(COLOR_ULT_LIME.r, COLOR_ULT_LIME.g, COLOR_ULT_LIME.b, alpha2 * 0.90)
			draw_arc(Vector2.ZERO, ring2_radius, 0.0, TAU, 36, ring2_col, lerpf(6.0, 1.2, t2), true)

		# 12 tri-color brushstroke rays + paint petals
		var ray_count: int = 12
		for idx: int in range(ray_count):
			var angle: float = phase_angle + (TAU * float(idx) / float(ray_count))
			var dir: Vector2 = Vector2(cos(angle), sin(angle))
			var perp: Vector2 = Vector2(-dir.y, dir.x)
			var reach: float = 1.0 if (idx % 2 == 0) else 0.76
			var inner_d: float = lerpf(14.0, 62.0 * reach, ease_out)
			var outer_d: float = lerpf(32.0 * reach, 118.0 * reach, ease_out)
			var base_col: Color = COLOR_ULT_ROSE
			if idx % 3 == 1:
				base_col = COLOR_ULT_GOLD
			elif idx % 3 == 2:
				base_col = COLOR_ULT_LIME
			base_col.a = outer_alpha

			var tip: Vector2 = dir * outer_d
			var tail: Vector2 = dir * inner_d
			var half_w: float = lerpf(5.0, 1.1, t)
			var quad: PackedVector2Array = PackedVector2Array([
				tail + perp * half_w,
				tip,
				tail - perp * half_w,
			])
			draw_colored_polygon(quad, base_col)

			# Floating paint droplet ahead of each main ray
			if idx % 2 == 0:
				var orb_dist: float = lerpf(24.0, 128.0, ease_out)
				var orb_col: Color = COLOR_ULT_CORE if (idx % 4 == 0) else COLOR_ULT_LIME
				orb_col.a = outer_alpha * 0.95
				draw_circle(dir * orb_dist, lerpf(5.2, 1.2, t), orb_col)


var _active_hit_flashes: Dictionary = {}
var _active_camera_shakes: Dictionary = {}
var _active_floating_numbers: Array[Node2D] = []
var _active_bursts: Array[Node2D] = []
var _floating_spawn_counter: int = 0
var _burst_spawn_counter: int = 0


func _ready() -> void:
	# Purely event-driven via explicit calls and short-lived Tweens: zero idle per-frame overhead.
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(false)


func _exit_tree() -> void:
	clear_all_effects()


## Triggers a brief visual hit flash on any supplied CanvasItem (Node2D, Sprite2D, CharacterBody2D, Control).
## Preserves and restores the target's exact original modulate across overlapping rapid hits and
## cleans up immediately without errors if the target is freed mid-flash.
func play_hit(target: CanvasItem, flash_duration: float = default_hit_flash_duration) -> void:
	if (
		not is_inside_tree()
		or target == null
		or not is_instance_valid(target)
		or target.is_queued_for_deletion()
		or not target.is_inside_tree()
	):
		return

	var target_id: int = target.get_instance_id()
	var state: _HitFlashState = _active_hit_flashes.get(target_id, null) as _HitFlashState
	if state == null:
		state = _HitFlashState.new()
		state.target_id = target_id
		state.target_ref = weakref(target)
		state.original_modulate = target.modulate
		state.exit_callable = _on_hit_target_exiting.bind(target_id)
		if not target.tree_exiting.is_connected(state.exit_callable):
			target.tree_exiting.connect(state.exit_callable, CONNECT_ONE_SHOT)
		_active_hit_flashes[target_id] = state
	else:
		if state.tween != null and state.tween.is_valid():
			state.tween.kill()
		state.tween = null

	var duration: float = maxf(flash_duration, 0.04)
	var orig: Color = state.original_modulate
	var peak: Color = Color(COLOR_HIT_FLASH_PEAK.r, COLOR_HIT_FLASH_PEAK.g, COLOR_HIT_FLASH_PEAK.b, orig.a)
	var rebound: Color = Color(COLOR_HIT_FLASH_REBOUND.r, COLOR_HIT_FLASH_REBOUND.g, COLOR_HIT_FLASH_REBOUND.b, orig.a)

	target.modulate = peak
	var tween: Tween = create_tween()
	tween.bind_node(target)
	tween.tween_property(target, "modulate", rebound, duration * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(target, "modulate", orig, duration * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_finish_hit_flash.bind(target_id))
	state.tween = tween


## Spawns a floating damage number at the supplied 2D world position (`global_position`).
## Displays "-<amount>" (or "0" if amount == 0) in crimson-coral with a dark outline, rises and fades cleanly.
func show_damage(world_position: Vector2, amount: int) -> void:
	if not is_inside_tree():
		return
	var normalized: int = absi(amount)
	var label_text: String = "-%d" % normalized if normalized > 0 else "0"
	_spawn_floating_number(
		world_position,
		label_text,
		COLOR_DAMAGE_TEXT,
		COLOR_DAMAGE_OUTLINE,
		24,
		damage_number_duration,
		floating_rise_distance
	)


## Spawns a floating healing number at the supplied 2D world position (`global_position`).
## Displays "+<amount>" in sunlit emerald with a distinct gentle rise and fade.
func show_heal(world_position: Vector2, amount: int) -> void:
	if not is_inside_tree():
		return
	var normalized: int = absi(amount)
	var label_text: String = "+%d" % normalized
	_spawn_floating_number(
		world_position,
		label_text,
		COLOR_HEAL_TEXT,
		COLOR_HEAL_OUTLINE,
		24,
		heal_number_duration,
		floating_rise_distance * 1.12
	)


## Spawns a short-lived local painterly impact burst at the supplied 2D world position.
func play_impact(world_position: Vector2) -> void:
	if not is_inside_tree():
		return
	_spawn_burst(world_position, false, impact_duration)


## Spawns a distinct, stronger local Ultimate pulse/burst at the supplied 2D world position.
## Localized around the target/impact point without full-screen flashes or gameplay obstruction.
func play_ultimate(world_position: Vector2) -> void:
	if not is_inside_tree():
		return
	_spawn_burst(world_position, true, ultimate_duration)


## Optional helper: applies a short additive shake to a caller-supplied Camera2D while
## preserving its existing offset across overlapping shakes, camera removal, and scene exit.
func shake_camera(
	camera: Camera2D,
	strength: float = default_shake_strength,
	duration: float = default_shake_duration
) -> void:
	if (
		not is_inside_tree()
		or camera == null
		or not is_instance_valid(camera)
		or camera.is_queued_for_deletion()
		or not camera.is_inside_tree()
	):
		return

	var safe_strength: float = maxf(strength, 0.0)
	var safe_duration: float = maxf(duration, 0.04)
	if safe_strength <= 0.001:
		return

	var camera_id: int = camera.get_instance_id()
	var state: _CameraShakeState = _active_camera_shakes.get(camera_id, null) as _CameraShakeState
	if state == null:
		state = _CameraShakeState.new()
		state.camera_id = camera_id
		state.camera_ref = weakref(camera)
		state.applied_offset = Vector2.ZERO
		state.exit_callable = _on_shake_camera_exiting.bind(camera_id)
		if not camera.tree_exiting.is_connected(state.exit_callable):
			camera.tree_exiting.connect(state.exit_callable, CONNECT_ONE_SHOT)
		_active_camera_shakes[camera_id] = state
	else:
		if state.tween != null and state.tween.is_valid():
			state.tween.kill()
		state.tween = null
		camera.offset -= state.applied_offset
		state.applied_offset = Vector2.ZERO

	var steps: int = clampi(int(round(safe_duration / 0.03)), SHAKE_MIN_STEPS, SHAKE_MAX_STEPS)
	var step_duration: float = safe_duration / float(steps)
	var tween: Tween = create_tween()
	tween.bind_node(camera)

	for step_idx: int in range(steps):
		var decay: float = 1.0 - (float(step_idx) / float(steps))
		var angle: float = float(step_idx) * 2.3999632 + float(camera_id % 7) * 0.5
		var delta_offset: Vector2 = Vector2(cos(angle), sin(angle)) * (safe_strength * decay)
		tween.tween_callback(_apply_camera_shake_delta.bind(camera_id, delta_offset))
		tween.tween_interval(step_duration)

	tween.tween_callback(_finish_camera_shake.bind(camera_id))
	state.tween = tween


## Immediately restores all active hit-flash targets and shaken cameras, and frees all temporary effects.
func clear_all_effects() -> void:
	# Variant is required when iterating Dictionary.keys() in GDScript.
	var flash_ids: Array = _active_hit_flashes.keys()
	for raw_id: Variant in flash_ids:
		var target_id: int = raw_id as int
		_restore_and_remove_hit_flash(target_id, true)
	_active_hit_flashes.clear()

	var shake_ids: Array = _active_camera_shakes.keys()
	for raw_id: Variant in shake_ids:
		var camera_id: int = raw_id as int
		_restore_and_remove_camera_shake(camera_id, true)
	_active_camera_shakes.clear()

	var numbers_copy: Array[Node2D] = _active_floating_numbers.duplicate()
	_active_floating_numbers.clear()
	for node: Node2D in numbers_copy:
		if is_instance_valid(node):
			node.queue_free()

	var bursts_copy: Array[Node2D] = _active_bursts.duplicate()
	_active_bursts.clear()
	for node: Node2D in bursts_copy:
		if is_instance_valid(node):
			node.queue_free()


## Total number of currently live temporary effect nodes (floating numbers + bursts).
func get_active_effect_count() -> int:
	_prune_invalid_nodes(_active_floating_numbers)
	_prune_invalid_nodes(_active_bursts)
	return _active_floating_numbers.size() + _active_bursts.size()


## Number of targets currently undergoing an active hit flash.
func get_active_hit_flash_count() -> int:
	return _active_hit_flashes.size()


## Number of cameras currently undergoing an active additive camera shake.
func get_active_camera_shake_count() -> int:
	return _active_camera_shakes.size()


func _spawn_floating_number(
	world_position: Vector2,
	text_value: String,
	text_color: Color,
	outline_color: Color,
	font_size: int,
	duration: float,
	rise_distance: float
) -> void:
	_prune_invalid_nodes(_active_floating_numbers)
	var cap: int = maxi(max_active_floating_numbers, 1)
	while _active_floating_numbers.size() >= cap:
		var oldest: Node2D = _active_floating_numbers.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var holder: Node2D = Node2D.new()
	holder.name = "FloatingNumber_%d" % _floating_spawn_counter
	holder.top_level = true
	holder.z_as_relative = false
	holder.z_index = effects_z_index + 2

	var jitter_idx: int = _floating_spawn_counter % FLOATING_JITTER_OFFSETS.size()
	var horizontal_offset: float = FLOATING_JITTER_OFFSETS[jitter_idx]
	_floating_spawn_counter += 1

	var label: Label = Label.new()
	label.name = "NumberLabel"
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	label.position = Vector2(-72.0, -22.0)
	label.size = Vector2(144.0, 44.0)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", text_color)
	label.add_theme_color_override(&"font_outline_color", outline_color)
	label.add_theme_constant_override(&"outline_size", 5)
	holder.add_child(label)

	add_child(holder)
	var start_pos: Vector2 = world_position + Vector2(horizontal_offset, -12.0)
	holder.global_position = start_pos
	holder.scale = Vector2(0.62, 0.62)

	_active_floating_numbers.append(holder)
	holder.tree_exiting.connect(_on_floating_number_exiting.bind(holder), CONNECT_ONE_SHOT)

	var safe_duration: float = maxf(duration, 0.15)
	var end_pos: Vector2 = start_pos + Vector2(horizontal_offset * 0.25, -rise_distance)
	var tween: Tween = holder.create_tween()
	tween.set_parallel(true)
	tween.tween_property(holder, "global_position", end_pos, safe_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var pop_chain: Tween = holder.create_tween()
	pop_chain.tween_property(holder, "scale", Vector2(1.18, 1.18), safe_duration * 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop_chain.tween_property(holder, "scale", Vector2.ONE, safe_duration * 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pop_chain.tween_interval(safe_duration * 0.24)
	pop_chain.tween_property(holder, "modulate:a", 0.0, safe_duration * 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	pop_chain.tween_callback(holder.queue_free)


func _spawn_burst(world_position: Vector2, is_ultimate: bool, duration: float) -> void:
	_prune_invalid_nodes(_active_bursts)
	var cap: int = maxi(max_active_bursts, 1)
	while _active_bursts.size() >= cap:
		var oldest: Node2D = _active_bursts.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var burst: _PainterlyBurst = _PainterlyBurst.new()
	burst.name = ("UltimateBurst_%d" if is_ultimate else "ImpactBurst_%d") % _burst_spawn_counter
	burst.is_ultimate = is_ultimate
	burst.phase_angle = float(_burst_spawn_counter) * 0.73
	burst.top_level = true
	burst.z_as_relative = false
	burst.z_index = effects_z_index + (1 if is_ultimate else 0)
	_burst_spawn_counter += 1

	add_child(burst)
	burst.global_position = world_position
	_active_bursts.append(burst)
	burst.tree_exiting.connect(_on_burst_exiting.bind(burst), CONNECT_ONE_SHOT)

	var safe_duration: float = maxf(duration, 0.08)
	var tween: Tween = burst.create_tween()
	tween.tween_property(burst, "progress", 1.0, safe_duration).set_trans(Tween.TRANS_LINEAR)
	tween.tween_callback(burst.queue_free)


func _finish_hit_flash(target_id: int) -> void:
	_restore_and_remove_hit_flash(target_id, true)


func _on_hit_target_exiting(target_id: int) -> void:
	_restore_and_remove_hit_flash(target_id, false)


func _restore_and_remove_hit_flash(target_id: int, restore_modulate: bool) -> void:
	var state: _HitFlashState = _active_hit_flashes.get(target_id, null) as _HitFlashState
	if state == null:
		return
	_active_hit_flashes.erase(target_id)

	if state.tween != null and state.tween.is_valid():
		state.tween.kill()
	state.tween = null

	if state.target_ref != null:
		# WeakRef.get_ref() returns Variant by engine API design.
		var raw_target: Variant = state.target_ref.get_ref()
		if is_instance_valid(raw_target) and raw_target is CanvasItem:
			var canvas_target: CanvasItem = raw_target as CanvasItem
			if state.exit_callable.is_valid() and canvas_target.tree_exiting.is_connected(state.exit_callable):
				canvas_target.tree_exiting.disconnect(state.exit_callable)
			if restore_modulate:
				canvas_target.modulate = state.original_modulate


func _apply_camera_shake_delta(camera_id: int, new_delta: Vector2) -> void:
	var state: _CameraShakeState = _active_camera_shakes.get(camera_id, null) as _CameraShakeState
	if state == null or state.camera_ref == null:
		return
	# WeakRef.get_ref() returns Variant by engine API design.
	var raw_camera: Variant = state.camera_ref.get_ref()
	if not is_instance_valid(raw_camera) or not (raw_camera is Camera2D):
		_restore_and_remove_camera_shake(camera_id, false)
		return
	var cam: Camera2D = raw_camera as Camera2D
	cam.offset = (cam.offset - state.applied_offset) + new_delta
	state.applied_offset = new_delta


func _finish_camera_shake(camera_id: int) -> void:
	_restore_and_remove_camera_shake(camera_id, true)


func _on_shake_camera_exiting(camera_id: int) -> void:
	_restore_and_remove_camera_shake(camera_id, true)


func _restore_and_remove_camera_shake(camera_id: int, restore_offset: bool) -> void:
	var state: _CameraShakeState = _active_camera_shakes.get(camera_id, null) as _CameraShakeState
	if state == null:
		return
	_active_camera_shakes.erase(camera_id)

	if state.tween != null and state.tween.is_valid():
		state.tween.kill()
	state.tween = null

	if state.camera_ref != null:
		# WeakRef.get_ref() returns Variant by engine API design.
		var raw_camera: Variant = state.camera_ref.get_ref()
		if is_instance_valid(raw_camera) and raw_camera is Camera2D:
			var cam: Camera2D = raw_camera as Camera2D
			if state.exit_callable.is_valid() and cam.tree_exiting.is_connected(state.exit_callable):
				cam.tree_exiting.disconnect(state.exit_callable)
			if restore_offset and not state.applied_offset.is_zero_approx():
				cam.offset -= state.applied_offset
	state.applied_offset = Vector2.ZERO


func _on_floating_number_exiting(node: Node2D) -> void:
	_active_floating_numbers.erase(node)


func _on_burst_exiting(node: Node2D) -> void:
	_active_bursts.erase(node)


func _prune_invalid_nodes(list: Array[Node2D]) -> void:
	for idx: int in range(list.size() - 1, -1, -1):
		if not is_instance_valid(list[idx]):
			list.remove_at(idx)
