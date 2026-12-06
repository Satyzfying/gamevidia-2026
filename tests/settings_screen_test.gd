extends SceneTree

## BATCH-SETTINGS-01 — Settings screen, language selection, audio preference persistence.
## Uses temporary user:// preference files so the real player profile is never touched.

const MENU_SCENE: PackedScene = preload("res://src/ui/menus/main_menu.tscn")
const SESSION_PATH: String = "res://src/levels/daytime_session.tscn"

var _failures: int = 0
var _test_dir: String = ""
var _audio: Node
var _loc: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_audio = root.get_node(^"AudioManager")
	_loc = root.get_node(^"Localization")
	_test_dir = "user://settings_test_%d" % Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute(_test_dir)

	var previous_audio_path: String = _audio.get(&"_preference_path")
	var previous_language_path: String = _loc.get(&"_preference_path")
	var previous_language: StringName = _loc.call(&"get_language")
	var previous_music: float = _audio.call(&"get_volume", &"Music")
	var previous_sfx: float = _audio.call(&"get_volume", &"SFX")
	_audio.set(&"_preference_path", _test_dir.path_join("audio.cfg"))
	_loc.set(&"_preference_path", _test_dir.path_join("language.cfg"))
	_loc.call(&"set_language", &"en")

	_test_audio_persistence()
	await _test_menu_and_settings()
	await _test_small_viewport()
	await _test_production_session()

	_loc.call(&"set_language", previous_language)
	_audio.set(&"_preference_path", previous_audio_path)
	_loc.set(&"_preference_path", previous_language_path)
	_audio.call(&"set_volume", &"Music", previous_music)
	_audio.call(&"set_volume", &"SFX", previous_sfx)
	_cleanup()

	if _failures > 0:
		push_error("SETTINGS FAIL: %d failures" % _failures)
		quit(1)
		return
	print("BATCH-SETTINGS-01 PASS")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("SETTINGS FAIL: " + message)


func _frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)


func _saved_value(path: String, section: String, key: String, fallback: Variant) -> Variant:
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return fallback
	return config.get_value(section, key, fallback)


func _test_audio_persistence() -> void:
	var path: String = _test_dir.path_join("audio.cfg")
	_expect(_audio.call(&"set_volume", &"Music", 0.31) and _audio.call(&"set_volume", &"SFX", 0.77), "Music and SFX volumes can be set")
	_expect(bool(_audio.call(&"save_volume_preferences")), "Volume preferences save")
	_audio.call(&"set_volume", &"Music", 0.9)
	_audio.call(&"set_volume", &"SFX", 0.1)
	_expect(bool(_audio.call(&"load_volume_preferences"))
		and is_equal_approx(float(_audio.call(&"get_volume", &"Music")), 0.31)
		and is_equal_approx(float(_audio.call(&"get_volume", &"SFX")), 0.77),
		"Saved Music and SFX volumes restore exactly")

	var bad: ConfigFile = ConfigFile.new()
	bad.set_value("volume", "music", "loud")
	bad.set_value("volume", "sfx", 5.0)
	bad.save(path)
	_audio.call(&"set_volume", &"Music", 0.4)
	_audio.call(&"load_volume_preferences")
	_expect(is_equal_approx(float(_audio.call(&"get_volume", &"Music")), 0.4), "A non-numeric saved Music value keeps the current mix")
	_expect(is_equal_approx(float(_audio.call(&"get_volume", &"SFX")), 1.0), "An excessive saved SFX value is clamped")
	DirAccess.remove_absolute(path)
	_expect(not bool(_audio.call(&"load_volume_preferences")), "A missing audio preference file is not an error")


func _test_menu_and_settings() -> void:
	var children_before: int = _audio.get_child_count()
	var menu: Control = MENU_SCENE.instantiate() as Control
	var play_count: Array[int] = [0]
	var quit_count: Array[int] = [0]
	menu.connect(&"play_requested", func() -> void: play_count[0] += 1)
	menu.connect(&"quit_requested", func() -> void: quit_count[0] += 1)
	root.add_child(menu)
	await _frames(4)

	var play: Button = menu.get_node(^"PlayButton") as Button
	var settings_button: Button = menu.get_node_or_null(^"SettingsButton") as Button
	var exit_button: Button = menu.get_node_or_null(^"ExitButton") as Button
	_expect(settings_button != null and settings_button.text == "SETTINGS", "Main Menu shows the artist SETTINGS row")
	_expect(exit_button != null and exit_button.text == "EXIT", "Desktop Main Menu shows the artist EXIT row")
	_expect(root.gui_get_focus_owner() == play, "Main Menu still focuses START by default")
	_expect(play.get_node(play.focus_neighbor_bottom) == settings_button
		and settings_button.get_node(settings_button.focus_neighbor_bottom) == exit_button,
		"Focus order is START, SETTINGS, EXIT")

	var highlight: TextureRect = menu.get_node(^"ButtonHighlight") as TextureRect
	var start_highlight_y: float = highlight.get_global_rect().position.y
	settings_button.grab_focus()
	await _frames(2)
	_expect(absf(highlight.get_global_rect().position.y - (start_highlight_y + 50.67)) < 1.5,
		"The selection highlight follows focus to the SETTINGS row")
	play.grab_focus()
	await _frames(2)

	exit_button.pressed.emit()
	_expect(quit_count[0] == 1, "EXIT only requests quitting through its signal")

	settings_button.pressed.emit()
	await _frames(4)
	var screen: Control = menu.get_node_or_null(^"SettingsScreen") as Control
	_expect(screen != null, "SETTINGS opens the artist Settings screen")
	if screen == null:
		menu.queue_free()
		return
	var music: Control = screen.call(&"get_music_slider") as Control
	var sfx: Control = screen.call(&"get_sfx_slider") as Control
	var option: OptionButton = screen.call(&"get_language_option") as OptionButton
	var back: Button = screen.call(&"get_back_button") as Button
	_expect(root.gui_get_focus_owner() == music, "Settings focuses the Game Audio slider first")
	_expect(play.focus_mode == Control.FOCUS_NONE and settings_button.focus_mode == Control.FOCUS_NONE,
		"Menu buttons cannot take focus behind Settings")
	play.pressed.emit()
	_expect(play_count[0] == 0, "START cannot fire while Settings is open")

	var music_start: float = _audio.call(&"get_volume", &"Music")
	_key(KEY_RIGHT)
	await _frames(2)
	_expect(is_equal_approx(float(_audio.call(&"get_volume", &"Music")), clampf(music_start + 0.05, 0.0, 1.0)),
		"Right arrow raises Music volume immediately")
	_expect(is_equal_approx(float(_saved_value(_test_dir.path_join("audio.cfg"), "volume", "music", -1.0)), float(_audio.call(&"get_volume", &"Music"))),
		"A keyboard Music change is persisted immediately")
	_key(KEY_DOWN)
	await _frames(2)
	_expect(root.gui_get_focus_owner() == sfx, "Down moves focus to the SFX slider")

	# Mouse drag: press at 80%, drag to 10%, release.
	var width: float = sfx.size.x
	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(width * 0.8, 10.0)
	sfx.call(&"_gui_input", press)
	_expect(is_equal_approx(float(_audio.call(&"get_volume", &"SFX")), 0.8), "Pressing the SFX track sets SFX volume")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = Vector2(width * 0.1, 10.0)
	sfx.call(&"_gui_input", motion)
	var release: InputEventMouseButton = InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = motion.position
	sfx.call(&"_gui_input", release)
	_expect(is_equal_approx(float(_audio.call(&"get_volume", &"SFX")), 0.1)
		and is_equal_approx(float(_saved_value(_test_dir.path_join("audio.cfg"), "volume", "sfx", -1.0)), 0.1),
		"Dragging the SFX knob updates and persists SFX volume")
	_key(KEY_END)
	await _frames(1)
	_expect(is_equal_approx(float(_audio.call(&"get_volume", &"SFX")), 1.0), "End jumps SFX to maximum")
	_key(KEY_HOME)
	await _frames(1)
	_expect(is_zero_approx(float(_audio.call(&"get_volume", &"SFX"))), "Home mutes SFX")

	# Language selection through the dropdown.
	_key(KEY_DOWN)
	await _frames(2)
	_expect(root.gui_get_focus_owner() == option, "Down moves focus to the Language dropdown")
	_expect(option.item_count == 2 and option.get_item_text(0) == "English" and option.selected == 0, "Language starts on English")
	option.select(1)
	option.item_selected.emit(1)
	await _frames(2)
	_expect(_loc.call(&"get_language") == &"id" and tr("Game Audio") == "Audio Game" and tr("Settings") == "Pengaturan",
		"Choosing Bahasa Indonesia switches the live Settings labels")
	_expect(tr("SETTINGS") == "PENGATURAN" and tr("EXIT") == "KELUAR" and tr("START") == "MULAI",
		"The Main Menu rows translate with the selected language")
	_expect(String(_saved_value(_test_dir.path_join("language.cfg"), "language", "selected", "")) == "id",
		"The language choice uses the existing persisted preference")
	_expect(_controls_inside(screen, Rect2(0.0, 0.0, 1280.0, 720.0)), "Indonesian Settings controls stay inside 1280x720")
	option.select(0)
	option.item_selected.emit(0)
	await _frames(2)
	_expect(_loc.call(&"get_language") == &"en" and tr("Game Audio") == "Game Audio", "English can be restored")

	# Navigation back: Escape.
	_key(KEY_ESCAPE)
	await _frames(3)
	_expect(menu.get_node_or_null(^"SettingsScreen") == null, "Escape closes Settings")
	_expect(play.focus_mode == Control.FOCUS_ALL and root.gui_get_focus_owner() == settings_button,
		"Closing Settings restores the menu and focuses SETTINGS")

	# Navigation back: Back button.
	settings_button.pressed.emit()
	await _frames(3)
	var second: Control = menu.get_node_or_null(^"SettingsScreen") as Control
	_expect(second != null, "Settings can be reopened")
	if second != null:
		(second.call(&"get_back_button") as Button).pressed.emit()
		await _frames(3)
	_expect(menu.get_node_or_null(^"SettingsScreen") == null, "The artist Back button closes Settings")
	_expect(_audio.get_child_count() == children_before, "Settings never adds audio players")
	_expect(play_count[0] == 0, "Settings navigation never starts the game")

	menu.queue_free()
	await _frames(2)


func _test_small_viewport() -> void:
	for viewport_size: Vector2i in [Vector2i(960, 540), Vector2i(800, 450)]:
		var holder: SubViewport = SubViewport.new()
		holder.size = viewport_size
		root.add_child(holder)
		var menu: Control = MENU_SCENE.instantiate() as Control
		holder.add_child(menu)
		await _frames(3)
		(menu.get_node(^"SettingsButton") as Button).pressed.emit()
		await _frames(4)
		var screen: Control = menu.get_node_or_null(^"SettingsScreen") as Control
		_expect(screen != null and _controls_inside(screen, Rect2(Vector2.ZERO, Vector2(viewport_size))),
			"Settings controls fit inside %dx%d" % [viewport_size.x, viewport_size.y])
		holder.queue_free()
		await _frames(2)


func _test_production_session() -> void:
	var audio_path: String = _test_dir.path_join("audio.cfg")
	var seeded: ConfigFile = ConfigFile.new()
	seeded.set_value("volume", "music", 0.2)
	seeded.set_value("volume", "sfx", 0.8)
	seeded.save(audio_path)

	var session: Node = (load(SESSION_PATH) as PackedScene).instantiate()
	root.add_child(session)
	await _frames(4)
	_expect(is_equal_approx(float(_audio.call(&"get_volume", &"Music")), 0.2)
		and is_equal_approx(float(_audio.call(&"get_volume", &"SFX")), 0.8),
		"The production session applies the saved Settings mix over the defaults")

	var menu: Node = session.get_child(1)
	var children_before: int = _audio.get_child_count()
	var music_id: StringName = _audio.call(&"get_current_music_id")
	(menu.get_node(^"SettingsButton") as Button).pressed.emit()
	await _frames(3)
	(menu.get_node(^"SettingsScreen").call(&"get_music_slider") as Control).call(&"set_value", 0.5, true)
	await _frames(2)
	(menu.get_node(^"SettingsScreen").call(&"request_close"))
	await _frames(3)
	_expect(_audio.get_child_count() == children_before and _audio.call(&"get_current_music_id") == music_id,
		"Changing Settings in the real session neither duplicates nor restarts BGM")
	_expect(is_equal_approx(float(_audio.call(&"get_volume", &"Music")), 0.5), "The production Music bus follows the slider")

	menu.emit_signal(&"play_requested")
	await _frames(4)
	_expect(session.get_child(1) is DialogueOverlay, "Opening still starts after visiting Settings")
	session.queue_free()
	await _frames(3)
	await create_timer(0.06).timeout


func _controls_inside(node: Node, bounds: Rect2) -> bool:
	for child: Node in node.get_children():
		if child is Control:
			var control: Control = child as Control
			if control.visible and not control.get_global_rect().size.is_zero_approx():
				var rect: Rect2 = control.get_global_rect()
				if not bounds.grow(1.0).encloses(rect):
					push_error("Control outside bounds: %s %s" % [control.name, rect])
					return false
		if not _controls_inside(child, bounds):
			return false
	return true


func _cleanup() -> void:
	var dir: DirAccess = DirAccess.open(_test_dir)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		DirAccess.remove_absolute(_test_dir.path_join(file_name))
	DirAccess.remove_absolute(_test_dir)
