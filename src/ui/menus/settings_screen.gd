class_name SettingsScreen
extends Control

## Artist-authored Settings screen (BATCH-SETTINGS-01).
##
## Figma: Game Design -> Settings page (29:10) -> Settings section 174:1759 / frame 174:1760
## (Akbar, READY_FOR_DEV 2026-12-06 17:53 WIB). Layout rects below are the exact 1920x1080 Figma
## coordinates, resolved through proportional anchors so the screen scales with canvas_items/keep.
##
## Ownership & boundaries:
##   - Opened as a modal child of MainMenu. It owns no scene transitions; `closed()` tells the menu to
##     remove it. It never touches BGM playback, gameplay state, or SessionController.
##   - Language: LanguagePreference (Localization autoload) already persists to user://language.cfg.
##   - Audio: AudioManager Music/SFX bus volumes, persisted via AudioManager.save_volume_preferences().
##   - Autoloads are reached through /root paths so scripts that load menus in `--script` test mode
##     keep compiling.

signal closed()

const FIGMA_WIDTH: float = 1920.0
const FIGMA_HEIGHT: float = 1080.0

const BACKGROUND_TEXTURE: Texture2D = preload("res://assets/sprites/ui/settings/settings_bg.png")
const BACK_TEXTURE: Texture2D = preload("res://assets/sprites/ui/settings/back_button.png")
const TRACK_TEXTURE: Texture2D = preload("res://assets/sprites/ui/settings/slider_track.png")
const FILL_TEXTURE: Texture2D = preload("res://assets/sprites/ui/settings/slider_fill.png")
const KNOB_TEXTURE: Texture2D = preload("res://assets/sprites/ui/settings/slider_knob.png")
const ARROW_TEXTURE: Texture2D = preload("res://assets/sprites/ui/settings/dropdown_arrow.png")
const TITLE_FONT: Font = preload("res://assets/fonts/PermanentMarker-Regular.ttf")
const LABEL_FONT: Font = preload("res://assets/fonts/Kavoon-Regular.ttf")

const COLOR_BROWN: Color = Color(0.5176, 0.2431, 0.0941, 1.0) # #843E18
const COLOR_TITLE: Color = Color(0.9098, 0.3451, 0.3451, 1.0) # #E85858
const COLOR_BACK_FOCUS: Color = Color(0.9176, 0.5882, 0.1294, 1.0) # #EA9621
const COLOR_POPUP_HOVER: Color = Color(1.0, 0.92, 0.82, 1.0)

const TITLE_FONT_SIZE: int = 64
const LABEL_FONT_SIZE: int = 27
const VOLUME_STEP: float = 0.05
const SFX_PREVIEW_ID: StringName = &"ui_click"
const MUSIC_BUS: StringName = &"Music"
const SFX_BUS: StringName = &"SFX"
const LANGUAGE_CODES: Array[StringName] = [&"en", &"id"]
const LANGUAGE_NAMES: Array[String] = ["English", "Bahasa Indonesia"]

# Exact Figma 1920x1080 rects.
const BACK_RECT: Rect2 = Rect2(68.0, 48.0, 118.0, 117.0)
const TITLE_RECT: Rect2 = Rect2(480.0, 74.0, 960.0, 140.0)
const MUSIC_LABEL_RECT: Rect2 = Rect2(263.0, 311.0, 620.0, 50.0)
const SFX_LABEL_RECT: Rect2 = Rect2(263.0, 409.0, 620.0, 50.0)
const LANGUAGE_LABEL_RECT: Rect2 = Rect2(263.0, 507.0, 620.0, 50.0)
const MUSIC_SLIDER_RECT: Rect2 = Rect2(896.0, 311.0, 771.0, 50.0)
const SFX_SLIDER_RECT: Rect2 = Rect2(896.0, 409.0, 771.0, 50.0)
const LANGUAGE_RECT: Rect2 = Rect2(901.0, 507.0, 766.0, 72.0)
const ARROW_RIGHT_INSET: float = 27.0

var _back_button: Button
var _music_slider: _SettingsSlider
var _sfx_slider: _SettingsSlider
var _language_option: OptionButton
var _preview_timer: Timer
var _closing: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_wire_focus()
	_sync_from_runtime()
	var preference: LanguagePreference = _get_preference()
	if preference != null and not preference.language_changed.is_connected(_on_language_changed):
		preference.language_changed.connect(_on_language_changed)
	_focus_first.call_deferred()


func _exit_tree() -> void:
	var preference: LanguagePreference = _get_preference()
	if preference != null and preference.language_changed.is_connected(_on_language_changed):
		preference.language_changed.disconnect(_on_language_changed)


func _unhandled_input(event: InputEvent) -> void:
	if _closing or not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		request_close()


## Saves the audio mix and asks the owner to remove this screen. Safe to call repeatedly.
func request_close() -> void:
	if _closing:
		return
	_closing = true
	_commit_audio()
	closed.emit()


func get_music_slider() -> Control:
	return _music_slider


func get_sfx_slider() -> Control:
	return _sfx_slider


func get_language_option() -> OptionButton:
	return _language_option


func get_back_button() -> Button:
	return _back_button


func _build_ui() -> void:
	var background: TextureRect = TextureRect.new()
	background.name = &"Background"
	background.texture = BACKGROUND_TEXTURE
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var title: Label = _make_label(&"TitleLabel", "Settings", TITLE_RECT, TITLE_FONT, TITLE_FONT_SIZE, COLOR_TITLE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_make_label(&"MusicLabel", "Game Audio", MUSIC_LABEL_RECT, LABEL_FONT, LABEL_FONT_SIZE, COLOR_BROWN)
	_make_label(&"SfxLabel", "SFX Audio", SFX_LABEL_RECT, LABEL_FONT, LABEL_FONT_SIZE, COLOR_BROWN)
	_make_label(&"LanguageLabel", "Language", LANGUAGE_LABEL_RECT, LABEL_FONT, LABEL_FONT_SIZE, COLOR_BROWN)

	_music_slider = _make_slider(&"MusicSlider", MUSIC_SLIDER_RECT)
	_music_slider.value_changed.connect(_on_music_changed)
	_music_slider.drag_ended.connect(_on_music_drag_ended)
	_sfx_slider = _make_slider(&"SfxSlider", SFX_SLIDER_RECT)
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_sfx_slider.drag_ended.connect(_on_sfx_drag_ended)

	_build_language_option()
	_build_back_button()

	_preview_timer = Timer.new()
	_preview_timer.name = &"SfxPreviewTimer"
	_preview_timer.one_shot = true
	_preview_timer.wait_time = 0.08
	_preview_timer.timeout.connect(_emit_preview)
	add_child(_preview_timer)


func _make_label(
	node_name: StringName,
	text_value: String,
	figma_rect: Rect2,
	font: Font,
	font_size: int,
	color: Color
) -> Label:
	var label: Label = Label.new()
	label.name = node_name
	label.text = text_value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	add_child(label)
	_place(label, figma_rect)
	return label


func _make_slider(node_name: StringName, figma_rect: Rect2) -> _SettingsSlider:
	var slider: _SettingsSlider = _SettingsSlider.new()
	slider.name = node_name
	slider.step_size = VOLUME_STEP
	slider.track_texture = TRACK_TEXTURE
	slider.fill_texture = FILL_TEXTURE
	slider.knob_texture = KNOB_TEXTURE
	slider.ring_color = COLOR_BROWN
	add_child(slider)
	_place(slider, figma_rect)
	return slider


func _build_back_button() -> void:
	_back_button = Button.new()
	_back_button.name = &"BackButton"
	_back_button.icon = BACK_TEXTURE
	_back_button.expand_icon = true
	_back_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_back_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	_back_button.flat = true
	_back_button.focus_mode = Control.FOCUS_ALL
	_back_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty_style: StyleBoxEmpty = StyleBoxEmpty.new()
	for style_name: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		_back_button.add_theme_stylebox_override(style_name, empty_style)
	var focus_style: StyleBoxFlat = StyleBoxFlat.new()
	focus_style.draw_center = false
	focus_style.border_color = COLOR_BACK_FOCUS
	focus_style.set_border_width_all(3)
	focus_style.set_corner_radius_all(48)
	focus_style.set_expand_margin_all(3.0)
	_back_button.add_theme_stylebox_override(&"focus", focus_style)
	_back_button.pressed.connect(request_close)
	_back_button.mouse_entered.connect(_on_back_hover_changed.bind(true))
	_back_button.mouse_exited.connect(_on_back_hover_changed.bind(false))
	add_child(_back_button)
	_place(_back_button, BACK_RECT)


func _build_language_option() -> void:
	_language_option = OptionButton.new()
	_language_option.name = &"LanguageOption"
	_language_option.focus_mode = Control.FOCUS_ALL
	_language_option.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_language_option.fit_to_longest_item = false
	_language_option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_language_option.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for index: int in range(LANGUAGE_NAMES.size()):
		_language_option.add_item(LANGUAGE_NAMES[index], index)

	var empty_arrow: ImageTexture = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	_language_option.add_theme_icon_override(&"arrow", empty_arrow)
	_language_option.add_theme_font_override(&"font", LABEL_FONT)
	_language_option.add_theme_font_size_override(&"font_size", LABEL_FONT_SIZE)
	for color_name: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		_language_option.add_theme_color_override(color_name, COLOR_BROWN)
	_language_option.add_theme_stylebox_override(&"normal", _make_pill_style(Color.WHITE, 7))
	_language_option.add_theme_stylebox_override(&"hover", _make_pill_style(Color(1.0, 0.97, 0.93, 1.0), 7))
	_language_option.add_theme_stylebox_override(&"pressed", _make_pill_style(Color(1.0, 0.94, 0.86, 1.0), 7))
	_language_option.add_theme_stylebox_override(&"focus", _make_pill_style(Color(0.0, 0.0, 0.0, 0.0), 10, false))

	var popup: PopupMenu = _language_option.get_popup()
	popup.add_theme_font_override(&"font", LABEL_FONT)
	popup.add_theme_font_size_override(&"font_size", LABEL_FONT_SIZE - 3)
	popup.add_theme_color_override(&"font_color", COLOR_BROWN)
	popup.add_theme_color_override(&"font_hover_color", COLOR_BROWN)
	popup.add_theme_color_override(&"font_focus_color", COLOR_BROWN)
	popup.add_theme_stylebox_override(&"panel", _make_pill_style(Color.WHITE, 4, true, 14))
	popup.add_theme_stylebox_override(&"hover", _make_pill_style(COLOR_POPUP_HOVER, 0, true, 10))
	popup.add_theme_constant_override(&"v_separation", 10)
	_language_option.item_selected.connect(_on_language_selected)
	add_child(_language_option)
	_place(_language_option, LANGUAGE_RECT)

	var arrow: TextureRect = TextureRect.new()
	arrow.name = &"DropdownArrow"
	arrow.texture = ARROW_TEXTURE
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.anchor_left = 1.0
	arrow.anchor_right = 1.0
	arrow.anchor_top = 0.5
	arrow.anchor_bottom = 0.5
	arrow.offset_left = -ARROW_RIGHT_INSET - 22.0
	arrow.offset_right = -ARROW_RIGHT_INSET
	arrow.offset_top = -8.2
	arrow.offset_bottom = 8.2
	_language_option.add_child(arrow)


func _make_pill_style(
	fill: Color,
	border_width: int,
	draw_fill: bool = true,
	corner_radius: int = 24
) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.draw_center = draw_fill
	style.border_color = COLOR_BROWN
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(corner_radius)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


## Places a control by exact Figma 1920x1080 rect using fractional anchors.
func _place(control: Control, figma_rect: Rect2) -> void:
	control.anchor_left = figma_rect.position.x / FIGMA_WIDTH
	control.anchor_top = figma_rect.position.y / FIGMA_HEIGHT
	control.anchor_right = (figma_rect.position.x + figma_rect.size.x) / FIGMA_WIDTH
	control.anchor_bottom = (figma_rect.position.y + figma_rect.size.y) / FIGMA_HEIGHT
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0
	control.grow_horizontal = Control.GROW_DIRECTION_BOTH
	control.grow_vertical = Control.GROW_DIRECTION_BOTH


func _wire_focus() -> void:
	var back_path: NodePath = _back_button.get_path()
	var music_path: NodePath = _music_slider.get_path()
	var sfx_path: NodePath = _sfx_slider.get_path()
	var language_path: NodePath = _language_option.get_path()
	_back_button.focus_neighbor_top = back_path
	_back_button.focus_neighbor_left = back_path
	_back_button.focus_neighbor_bottom = music_path
	_back_button.focus_neighbor_right = music_path
	_music_slider.focus_neighbor_top = back_path
	_music_slider.focus_neighbor_bottom = sfx_path
	_music_slider.focus_neighbor_left = music_path
	_music_slider.focus_neighbor_right = music_path
	_sfx_slider.focus_neighbor_top = music_path
	_sfx_slider.focus_neighbor_bottom = language_path
	_sfx_slider.focus_neighbor_left = sfx_path
	_sfx_slider.focus_neighbor_right = sfx_path
	_language_option.focus_neighbor_top = sfx_path
	_language_option.focus_neighbor_bottom = language_path
	_language_option.focus_neighbor_left = language_path
	_language_option.focus_neighbor_right = language_path


func _focus_first() -> void:
	if is_inside_tree() and is_visible_in_tree() and not _closing and _music_slider != null:
		_music_slider.grab_focus()


func _sync_from_runtime() -> void:
	var audio: Node = _get_audio()
	if audio != null:
		var music: float = float(audio.call(&"get_volume", MUSIC_BUS))
		var sfx: float = float(audio.call(&"get_volume", SFX_BUS))
		_music_slider.set_value(maxf(music, 0.0))
		_sfx_slider.set_value(maxf(sfx, 0.0))
	var preference: LanguagePreference = _get_preference()
	if preference != null:
		var selected: int = LANGUAGE_CODES.find(preference.get_language())
		_language_option.select(maxi(selected, 0))


func _on_music_changed(new_value: float) -> void:
	var audio: Node = _get_audio()
	if audio != null:
		audio.call(&"set_volume", MUSIC_BUS, new_value)
	if not _music_slider.dragging:
		_commit_audio()


func _on_music_drag_ended() -> void:
	_commit_audio()


func _on_sfx_changed(new_value: float) -> void:
	var audio: Node = _get_audio()
	if audio != null:
		audio.call(&"set_volume", SFX_BUS, new_value)
	if not _sfx_slider.dragging:
		_commit_audio()
		_preview_timer.start()


func _on_sfx_drag_ended() -> void:
	_commit_audio()
	_emit_preview()


func _on_language_selected(index: int) -> void:
	var preference: LanguagePreference = _get_preference()
	if preference == null or index < 0 or index >= LANGUAGE_CODES.size():
		return
	preference.set_language(LANGUAGE_CODES[index])
	_play_sfx(SFX_PREVIEW_ID)


func _on_language_changed(language: StringName) -> void:
	var selected: int = LANGUAGE_CODES.find(language)
	if selected >= 0 and _language_option.selected != selected:
		_language_option.select(selected)


func _on_back_hover_changed(hovered: bool) -> void:
	_back_button.modulate = Color(1.08, 1.08, 1.08, 1.0) if hovered else Color.WHITE


func _emit_preview() -> void:
	_play_sfx(SFX_PREVIEW_ID)


func _commit_audio() -> void:
	var audio: Node = _get_audio()
	if audio != null:
		audio.call(&"save_volume_preferences")


func _play_sfx(sfx_id: StringName) -> void:
	var bus: Node = get_node_or_null("/root/EventBus")
	if bus != null:
		bus.emit_signal(&"play_sfx", sfx_id)


func _get_audio() -> Node:
	return get_node_or_null("/root/AudioManager")


func _get_preference() -> LanguagePreference:
	return get_node_or_null("/root/Localization") as LanguagePreference


## Keyboard- and mouse-operable slider drawn from Akbar's brush-textured track, fill and knob.
## Value is a linear 0..1 bus volume. Left/Right step, Home/End jump, mouse drags.
class _SettingsSlider extends Control:
	signal value_changed(new_value: float)
	signal drag_ended()

	const DESIGN_WIDTH: float = 771.0
	const TRACK_PIXEL_WIDTH: float = 1031.0
	const FILL_PIXEL_WIDTH: float = 525.0
	const KNOB_FOCUS_SCALE: float = 1.12

	var value: float = 0.5
	var step_size: float = 0.05
	var dragging: bool = false
	var track_texture: Texture2D
	var fill_texture: Texture2D
	var knob_texture: Texture2D
	var ring_color: Color = Color.WHITE
	var _white_fill: StyleBoxFlat = StyleBoxFlat.new()


	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_white_fill.bg_color = Color.WHITE


	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
			dragging = false
		elif what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
			queue_redraw()


	func set_value(new_value: float, emit: bool = false) -> void:
		var clamped: float = clampf(new_value, 0.0, 1.0)
		var changed: bool = not is_equal_approx(clamped, value)
		value = clamped
		queue_redraw()
		if changed and emit:
			value_changed.emit(value)


	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var button_event: InputEventMouseButton = event as InputEventMouseButton
			if button_event.button_index == MOUSE_BUTTON_LEFT:
				if button_event.pressed:
					dragging = true
					set_value(button_event.position.x / maxf(size.x, 1.0), true)
				elif dragging:
					dragging = false
					drag_ended.emit()
				accept_event()
		elif event is InputEventMouseMotion and dragging:
			var motion_event: InputEventMouseMotion = event as InputEventMouseMotion
			set_value(motion_event.position.x / maxf(size.x, 1.0), true)
			accept_event()
		elif event.is_action_pressed(&"ui_left", true):
			set_value(value - step_size, true)
			accept_event()
		elif event.is_action_pressed(&"ui_right", true):
			set_value(value + step_size, true)
			accept_event()
		elif event.is_action_pressed(&"ui_home"):
			set_value(0.0, true)
			accept_event()
		elif event.is_action_pressed(&"ui_end"):
			set_value(1.0, true)
			accept_event()


	func _draw() -> void:
		if track_texture == null or fill_texture == null or knob_texture == null:
			return
		var track_height: float = size.x * float(track_texture.get_height()) / TRACK_PIXEL_WIDTH
		var track_top: float = (size.y - track_height) * 0.5
		# Figma fills the track and knob with white beneath the brush strokes (exports carry transparency).
		var inner_height: float = track_height * 0.72
		_white_fill.set_corner_radius_all(int(inner_height * 0.5))
		draw_style_box(_white_fill, Rect2(0.0, track_top + (track_height - inner_height) * 0.5, size.x, inner_height))
		draw_texture_rect(track_texture, Rect2(0.0, track_top, size.x, track_height), false)

		var fill_width: float = size.x * value
		if fill_width >= 1.0:
			var source_width: float = minf(TRACK_PIXEL_WIDTH * value, FILL_PIXEL_WIDTH)
			var source_rect: Rect2 = Rect2(0.0, 0.0, source_width, float(fill_texture.get_height()))
			draw_texture_rect_region(fill_texture, Rect2(0.0, track_top, fill_width, track_height), source_rect)

		var knob_scale: float = size.x / 1028.0
		if has_focus():
			knob_scale *= KNOB_FOCUS_SCALE
		var knob_size: Vector2 = Vector2(knob_texture.get_size()) * knob_scale
		var knob_center: Vector2 = Vector2(size.x * value, size.y * 0.5)
		draw_circle(knob_center, knob_size.x * 0.42, Color.WHITE)
		draw_texture_rect(knob_texture, Rect2(knob_center - knob_size * 0.5, knob_size), false)
		if has_focus():
			var ring: Color = Color(ring_color.r, ring_color.g, ring_color.b, 0.55)
			draw_arc(knob_center, knob_size.x * 0.62, 0.0, TAU, 40, ring, 2.5, true)
