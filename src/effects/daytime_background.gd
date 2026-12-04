class_name DaytimeBackground
extends CanvasLayer

## Reusable decorative daytime background for the one-stage gameplay MVP.
## Composes Ivy's static daytime background Sprite2D, a Parallax2D moving cloud layer,
## and a lightweight native ColorRect sky fallback when textures are explicitly cleared.
## Independent of gameplay, combat, camera rig, and input/collision systems.

enum FitMode {
	NONE,
	FIT_WIDTH,
	COVER_VIEWPORT,
}

const TARGET_VIEWPORT_SIZE: Vector2 = Vector2(1280.0, 720.0)
const DEFAULT_PLACEHOLDER_SKY_COLOR: Color = Color(0.68, 0.87, 0.98, 1.0)
const DEFAULT_BACKGROUND_TEXTURE: Texture2D = preload("res://assets/sprites/backgrounds/daytime_bg.png")
const DEFAULT_CLOUD_TEXTURE: Texture2D = preload("res://assets/sprites/backgrounds/daytime_clouds.png")
const AXIS_EPSILON: float = 0.0001
const MIN_MOVING_REPEAT_TIMES: int = 2

## CanvasLayer rendering order. Negative value keeps background behind all gameplay nodes.
@export var background_layer: int = -100

## Logical reference viewport size used when fitting background and computing seamless cloud repeats.
@export var reference_viewport_size: Vector2 = TARGET_VIEWPORT_SIZE

@export_group("Assets (Ivy)")
## Automatically applies Ivy's approved daytime background and cloud PNGs on _ready() when unassigned.
@export var use_default_assets_when_unassigned: bool = true
## Optional convenience override for StaticBackground.texture (leave null to use default or Sprite2D assignment).
@export var background_texture: Texture2D = null
## Optional convenience override for CloudSprite.texture (leave null to use default or Sprite2D assignment).
@export var cloud_texture: Texture2D = null

@export_group("Static Background")
## How StaticBackground scales to cover the 1280x720 viewport.
@export var background_fit_mode: FitMode = FitMode.COVER_VIEWPORT
## Shows a flat native ColorRect daytime sky fallback when StaticBackground has no texture yet.
@export var use_placeholder_sky_when_missing: bool = true
## Fallback sky color rendered only when use_placeholder_sky_when_missing is true and no background texture is set.
@export var placeholder_sky_color: Color = DEFAULT_PLACEHOLDER_SKY_COLOR

@export_group("Moving Cloud Layer")
## Cloud drift speed in pixels per second. Set to 0.0 to pause cloud movement.
@export_range(0.0, 1000.0, 1.0, "suffix:px/s") var cloud_speed: float = 24.0
## Cloud drift direction vector (normalized automatically). Default moves right-to-left.
@export var cloud_direction: Vector2 = Vector2(-1.0, 0.0)
## How CloudSprite scales relative to the viewport before computing seamless Parallax2D repeat_size.
@export var cloud_fit_mode: FitMode = FitMode.FIT_WIDTH
## Vertical offset (pixels) for placing cloud strips inside the sky region.
@export var cloud_vertical_offset: float = 0.0
## Optional extra non-negative spacing between repeated cloud tiles if art is not edge-to-edge.
@export var cloud_repeat_padding: Vector2 = Vector2.ZERO
## Keeps clouds independent of gameplay Camera2D position or shake when true.
@export var ignore_camera_scroll: bool = true
## Scroll multiplier applied only when ignore_camera_scroll is false.
@export var cloud_scroll_scale: Vector2 = Vector2.ZERO

@export_group("Optional Node Overrides")
@export var placeholder_sky_rect: ColorRect = null
@export var static_background_sprite: Sprite2D = null
@export var cloud_parallax_layer: Parallax2D = null
@export var cloud_sprite: Sprite2D = null

var _placeholder_sky: ColorRect = null
var _static_sprite: Sprite2D = null
var _cloud_parallax: Parallax2D = null
var _cloud_sprite: Sprite2D = null
var _connected_viewport: Viewport = null


func _ready() -> void:
	layer = background_layer
	follow_viewport_enabled = false

	# Purely decorative: never consume input or run per-frame script/physics updates.
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process_unhandled_key_input(false)

	_resolve_or_create_nodes()
	_apply_default_assets_if_unassigned()
	_connect_viewport_resize()
	refresh_background()


func _exit_tree() -> void:
	if _connected_viewport != null and _connected_viewport.size_changed.is_connected(_on_viewport_size_changed):
		_connected_viewport.size_changed.disconnect(_on_viewport_size_changed)
	_connected_viewport = null


func set_cloud_motion(speed: float, direction: Vector2) -> void:
	cloud_speed = maxf(speed, 0.0)
	cloud_direction = direction
	if is_node_ready():
		_configure_cloud_layer(_get_effective_viewport_size())


func set_textures(new_background: Texture2D, new_clouds: Texture2D) -> void:
	background_texture = new_background
	cloud_texture = new_clouds
	if is_node_ready():
		if _static_sprite != null:
			_static_sprite.texture = new_background
		if _cloud_sprite != null:
			_cloud_sprite.texture = new_clouds
		refresh_background()


func refresh_background() -> void:
	if not is_node_ready():
		return

	layer = background_layer
	_apply_exported_textures()
	var viewport_size: Vector2 = _get_effective_viewport_size()
	_configure_placeholder_sky(viewport_size)
	_configure_static_background(viewport_size)
	_configure_cloud_layer(viewport_size)


func get_cloud_velocity() -> Vector2:
	var clamped_speed: float = maxf(cloud_speed, 0.0)
	if clamped_speed <= AXIS_EPSILON or cloud_direction.is_zero_approx():
		return Vector2.ZERO
	return cloud_direction.normalized() * clamped_speed


func has_background_asset() -> bool:
	return _static_sprite != null and _static_sprite.texture != null


func has_cloud_asset() -> bool:
	return _cloud_sprite != null and _cloud_sprite.texture != null


func has_required_assets() -> bool:
	return has_background_asset() and has_cloud_asset()


func _resolve_or_create_nodes() -> void:
	_placeholder_sky = _resolve_color_rect(placeholder_sky_rect, "PlaceholderSky")
	_static_sprite = _resolve_sprite(static_background_sprite, "StaticBackground")
	_cloud_parallax = _resolve_parallax(cloud_parallax_layer, "CloudParallax")
	_cloud_sprite = _resolve_sprite(cloud_sprite, "CloudSprite")

	if _placeholder_sky == null:
		_placeholder_sky = ColorRect.new()
		_placeholder_sky.name = "PlaceholderSky"
		_placeholder_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_placeholder_sky)
		move_child(_placeholder_sky, 0)

	if _static_sprite == null:
		_static_sprite = Sprite2D.new()
		_static_sprite.name = "StaticBackground"
		add_child(_static_sprite)

	if _cloud_parallax == null:
		_cloud_parallax = Parallax2D.new()
		_cloud_parallax.name = "CloudParallax"
		add_child(_cloud_parallax)

	if _cloud_sprite == null:
		_cloud_sprite = Sprite2D.new()
		_cloud_sprite.name = "CloudSprite"
		_cloud_sprite.centered = false
		_cloud_parallax.add_child(_cloud_sprite)


func _connect_viewport_resize() -> void:
	var viewport: Viewport = get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_on_viewport_size_changed):
		viewport.size_changed.connect(_on_viewport_size_changed)
		_connected_viewport = viewport


func _on_viewport_size_changed() -> void:
	refresh_background()


func _apply_default_assets_if_unassigned() -> void:
	if not use_default_assets_when_unassigned:
		return
	if _static_sprite != null and _static_sprite.texture == null and background_texture == null:
		_static_sprite.texture = DEFAULT_BACKGROUND_TEXTURE
	if _cloud_sprite != null and _cloud_sprite.texture == null and cloud_texture == null:
		_cloud_sprite.texture = DEFAULT_CLOUD_TEXTURE


func _apply_exported_textures() -> void:
	if _static_sprite != null and background_texture != null:
		_static_sprite.texture = background_texture
	if _cloud_sprite != null and cloud_texture != null:
		_cloud_sprite.texture = cloud_texture


func _get_effective_viewport_size() -> Vector2:
	var viewport: Viewport = get_viewport()
	if viewport != null:
		var visible_size: Vector2 = viewport.get_visible_rect().size
		if visible_size.x > 0.0 and visible_size.y > 0.0:
			return visible_size
	if reference_viewport_size.x > 0.0 and reference_viewport_size.y > 0.0:
		return reference_viewport_size
	return TARGET_VIEWPORT_SIZE


func _configure_placeholder_sky(viewport_size: Vector2) -> void:
	if _placeholder_sky == null:
		return

	_placeholder_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placeholder_sky.color = placeholder_sky_color
	_placeholder_sky.position = Vector2.ZERO
	_placeholder_sky.size = viewport_size
	_placeholder_sky.visible = use_placeholder_sky_when_missing and not has_background_asset()


func _configure_static_background(viewport_size: Vector2) -> void:
	if _static_sprite == null:
		return

	var tex: Texture2D = _static_sprite.texture
	if tex == null:
		return

	var tex_size: Vector2 = tex.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return

	if background_fit_mode == FitMode.NONE:
		return

	var scale_factor: float = _compute_uniform_scale(tex_size, viewport_size, background_fit_mode)
	_static_sprite.centered = true
	_static_sprite.position = viewport_size * 0.5
	_static_sprite.scale = Vector2(scale_factor, scale_factor)


func _configure_cloud_layer(viewport_size: Vector2) -> void:
	if _cloud_parallax == null:
		return

	var velocity: Vector2 = get_cloud_velocity()
	_cloud_parallax.ignore_camera_scroll = ignore_camera_scroll
	_cloud_parallax.scroll_scale = Vector2.ZERO if ignore_camera_scroll else cloud_scroll_scale
	_cloud_parallax.autoscroll = velocity

	if _cloud_sprite == null or _cloud_sprite.texture == null:
		_cloud_parallax.repeat_size = Vector2.ZERO
		_cloud_parallax.repeat_times = 1
		return

	var tex_size: Vector2 = _cloud_sprite.texture.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		_cloud_parallax.repeat_size = Vector2.ZERO
		_cloud_parallax.repeat_times = 1
		return

	_cloud_sprite.centered = false
	_cloud_sprite.position = Vector2(0.0, cloud_vertical_offset)

	if cloud_fit_mode != FitMode.NONE:
		var scale_factor: float = _compute_uniform_scale(tex_size, viewport_size, cloud_fit_mode)
		_cloud_sprite.scale = Vector2(scale_factor, scale_factor)

	var sprite_scale: Vector2 = _cloud_sprite.scale.abs()
	var tile_size: Vector2 = Vector2(
		maxf(tex_size.x * sprite_scale.x, 1.0),
		maxf(tex_size.y * sprite_scale.y, 1.0)
	)
	var safe_padding: Vector2 = Vector2(
		maxf(cloud_repeat_padding.x, 0.0),
		maxf(cloud_repeat_padding.y, 0.0)
	)

	var repeat_size: Vector2 = Vector2.ZERO
	var needed_repeats: int = 1

	# Compute tiling along active direction axes even when speed is paused (0.0)
	# so pausing/resuming cloud drift never pops repeated tiles out of view.
	if absf(cloud_direction.x) > AXIS_EPSILON:
		repeat_size.x = tile_size.x + safe_padding.x
		var repeats_x: int = int(ceil(viewport_size.x / repeat_size.x)) + 1
		needed_repeats = maxi(needed_repeats, maxi(MIN_MOVING_REPEAT_TIMES, repeats_x))

	if absf(cloud_direction.y) > AXIS_EPSILON:
		repeat_size.y = tile_size.y + safe_padding.y
		var repeats_y: int = int(ceil(viewport_size.y / repeat_size.y)) + 1
		needed_repeats = maxi(needed_repeats, maxi(MIN_MOVING_REPEAT_TIMES, repeats_y))

	_cloud_parallax.repeat_size = repeat_size
	_cloud_parallax.repeat_times = needed_repeats


func _compute_uniform_scale(tex_size: Vector2, viewport_size: Vector2, mode: FitMode) -> float:
	match mode:
		FitMode.FIT_WIDTH:
			return viewport_size.x / tex_size.x
		FitMode.COVER_VIEWPORT:
			return maxf(viewport_size.x / tex_size.x, viewport_size.y / tex_size.y)
		_:
			return 1.0


func _resolve_color_rect(explicit_node: ColorRect, node_name: String) -> ColorRect:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is ColorRect:
		return found as ColorRect
	return null


func _resolve_sprite(explicit_node: Sprite2D, node_name: String) -> Sprite2D:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is Sprite2D:
		return found as Sprite2D
	return null


func _resolve_parallax(explicit_node: Parallax2D, node_name: String) -> Parallax2D:
	if explicit_node != null:
		return explicit_node
	var found: Node = find_child(node_name, true, false)
	if found is Parallax2D:
		return found as Parallax2D
	return null
