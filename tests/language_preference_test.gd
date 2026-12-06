extends SceneTree

const PREVIEW_ARGUMENT: String = "--preview-language="

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var preference: LanguagePreference = root.get_node(^"Localization") as LanguagePreference
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(PREVIEW_ARGUMENT):
			_preview_language(preference, StringName(argument.trim_prefix(PREVIEW_ARGUMENT)))
			return

	var previous_language: StringName = preference.get_language()
	var previous_path: String = preference.get(&"_preference_path")
	var test_path: String = "user://language-test-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	_expect(previous_path == "user://language.cfg", "The autoload persists to the gameplay user profile")
	preference.set(&"_preference_path", test_path)

	_test_preferences(preference, test_path)
	_test_dialogue_text(preference)
	await _test_live_session(preference)

	preference.set_language(previous_language)
	preference.set(&"_preference_path", previous_path)
	if FileAccess.file_exists(test_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	if _failures == 0:
		print("BILINGUAL LOCALIZATION PASS")
	quit(1 if _failures else 0)


func _preview_language(preference: LanguagePreference, code: StringName) -> void:
	var previous_path: String = preference.get(&"_preference_path")
	var preview_path: String = "res://.godot/language-preview-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	preference.set(&"_preference_path", preview_path)
	var accepted: bool = preference.set_language(code)
	preference.set(&"_preference_path", previous_path)
	if FileAccess.file_exists(preview_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(preview_path))
	if not accepted:
		push_error("Language preview expects en or id.")
		quit(1)
		return

	var entry_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(entry_scene) != OK:
		push_error("Language preview could not open the production entry scene.")
		quit(1)
		return
	print("LANGUAGE PREVIEW READY: " + preference.get_language_label())


func _test_preferences(preference: LanguagePreference, test_path: String) -> void:
	_expect(preference.call(&"_load_language") == &"en", "A missing profile falls back to ENG")
	preference.set_language(&"en")
	_expect(preference.get_language_label() == "ENG", "English uses the player-facing label ENG")

	var observed: Array[StringName] = []
	var watch: Callable = func(code: StringName) -> void: observed.append(code)
	preference.language_changed.connect(watch)
	_expect(preference.set_language(&"id") and preference.get_language() == &"id"
		and preference.get_language_label() == "ID", "Selecting id activates the ID preference")
	_expect(preference.set_language(&"id") and not preference.set_language(&"fr")
		and observed == [&"id"], "Only a supported change emits a notification")

	var saved: ConfigFile = ConfigFile.new()
	_expect(saved.load(test_path) == OK and saved.get_value("language", "selected", "") == "id"
		and preference.call(&"_load_language") == &"id", "A reopened ConfigFile restores the persisted selection")

	saved.set_value("language", "selected", 42)
	_expect(saved.save(test_path) == OK and preference.call(&"_load_language") == &"en",
		"A saved value with an invalid type falls back to English")
	saved.set_value("language", "selected", "fr")
	_expect(saved.save(test_path) == OK and preference.call(&"_load_language") == &"en",
		"An unsupported saved language falls back to English")
	saved.clear()
	saved.set_value("unrelated", "key", true)
	_expect(saved.save(test_path) == OK and preference.call(&"_load_language") == &"en",
		"A file without a language value falls back to English")

	preference.set(&"_preference_path", test_path.path_join("unavailable.cfg"))
	_expect(preference.set_language(&"en") and preference.get_language_label() == "ENG"
		and observed == [&"id", &"en"], "An unwritable destination leaves the in-memory change active")
	preference.language_changed.disconnect(watch)
	preference.set(&"_preference_path", test_path)


func _test_dialogue_text(preference: LanguagePreference) -> void:
	var line: DialogueLine = DialogueLine.new()
	_expect(line.speaker.is_empty() and line.text_en.is_empty() and line.text_id.is_empty() and line.expression == null,
		"A dialogue line accepts deferred human-authored content and an optional expression")
	line.text_en = "EN test value"
	line.text_id = "ID test value"
	preference.set_language(&"en")
	_expect(preference.pick_text(line.text_en, line.text_id) == line.text_en, "The same line supplies English")
	preference.set_language(&"id")
	_expect(preference.pick_text(line.text_en, line.text_id) == line.text_id, "The same line supplies Indonesian")
	_expect(preference.pick_text(line.text_en, "  ") == line.text_en
		and preference.pick_text(line.text_en, "") == line.text_en, "Missing and blank Indonesian text fall back to English")
	_expect(preference.pick_text("", "") == "", "An empty line stays empty")
	var power_line: DialogueLine = DaytimeStory.tutorial_power()[0]
	_expect("berhasil mengenai musuh" in power_line.localized_text(preference)
		and "hits an enemy" in power_line.text_en, "Both languages explain that an enemy hit earns POWER")
	preference.set_language(&"en")


func _test_live_session(preference: LanguagePreference) -> void:
	var source: PackedScene = load("res://src/levels/daytime_session.tscn") as PackedScene
	var session: Node = source.instantiate()
	root.add_child(session)
	await process_frame
	await process_frame
	session.get_child(1).emit_signal(&"play_requested")
	await process_frame
	await process_frame
	var opening: DialogueOverlay = session.get_child(1) as DialogueOverlay
	_expect(opening != null and opening.sequence.is_active(), "The saved session opens the dialogue")
	if opening == null:
		session.queue_free()
		await process_frame
		return
	var dialogue_text: Label = opening.find_child("DialogueText", true, false) as Label
	var opening_controls: Label = opening.find_child("DialogueControls", true, false) as Label
	_expect(dialogue_text != null and dialogue_text.text == "Felice...", "Opening begins with the first approved line")
	opening.sequence.advance()
	_expect(dialogue_text != null and dialogue_text.text == "FELICE, WAKE UP!"
		and preference.get_language() == &"en", "The finalized English opening uses the saved preference")
	_check_label(opening_controls, "Left Click / Space   ·   Esc to skip")
	preference.set_language(&"id")
	_expect(dialogue_text != null and dialogue_text.text == "Felice, bangun!",
		"Changing locale refreshes the current line with the original Indonesian")
	_check_label(opening_controls, "Klik Kiri / Spasi   ·   Esc lewati")
	var remaining_opening: Array[String] = [
		"Kamu...siapa...?",
		"Hai, Felice. Perkenalkan, aku Kuroneko. Aku adalah satu-satunya entitas yang tercipta dari seni asli di dunia AI ini.",
		"Dunia AI?",
		"Kamu adalah orang terpilih, Felice! Hanya kamu yang bisa menyelamatkan dunia ini dari monster AI.",
		"Felice, AWAS! MEREKA DATANG, CEPAT NAIK KE ATAS KU!",
	]
	for index: int in range(remaining_opening.size()):
		opening.sequence.advance()
		await process_frame
		_expect(opening.sequence.is_active() and dialogue_text != null and dialogue_text.text == remaining_opening[index]
			and dialogue_text.get_visible_line_count() == dialogue_text.get_line_count(),
			"Opening line %d displays the supplied Indonesian without clipping" % (index + 3))
	preference.set_language(&"en")
	opening.sequence.skip()
	await process_frame
	await process_frame
	var stage: Node = session.get_child(1)
	var tutorial_dialogue: DialogueOverlay = stage.get_node_or_null(^"Tutorial/TutorialDialogue") as DialogueOverlay
	_expect(tutorial_dialogue != null and tutorial_dialogue.sequence.is_active(), "Opening skip still enters eligible onboarding")
	if tutorial_dialogue != null:
		var tutorial_text: Label = tutorial_dialogue.find_child("DialogueText", true, false) as Label
		var tutorial_controls: Label = tutorial_dialogue.find_child("DialogueControls", true, false) as Label
		_expect(tutorial_text != null and tutorial_text.text == "You can ride this platform to fly!",
			"The authored English tutorial uses the saved preference")
		_check_label(tutorial_controls, "Left Click / Space   ·   Esc to skip   ·   T dismisses tutorial")
		preference.set_language(&"id")
		_check_label(tutorial_controls, "Klik Kiri / Spasi   ·   Esc lewati   ·   T lewati tutorial")
		var tutorial_lines: Array[String] = [
			"Kamu bisa naik ke platform ini untuk terbang!",
			"Uhh, WOAH!",
			"Gawat, para AI sudah mendekat! Felice, cepat, ayunkan kuasmu!",
		]
		for index: int in range(tutorial_lines.size()):
			await process_frame
			_expect(tutorial_dialogue.sequence.is_active() and tutorial_text != null and tutorial_text.text == tutorial_lines[index]
				and tutorial_text.get_visible_line_count() == tutorial_text.get_line_count(),
				"Safe Training line %d displays the supplied Indonesian without clipping" % (index + 1))
			if index < tutorial_lines.size() - 1:
				tutorial_dialogue.sequence.advance()
		preference.set_language(&"en")
		tutorial_dialogue.sequence.skip()
	var hint: Label = stage.find_child("TutorialHint", true, false) as Label
	var guide: ControlsGuide = stage.get_node(^"ControlsGuide") as ControlsGuide
	var basic_lbl: Label = _find_label(guide, "Basic attack")
	var heal_lbl: Label = _find_label(guide, "Heal (25)")
	var ult_lbl: Label = _find_label(guide, "Ultimate")
	var footer_lbl: Label = _find_label(guide, "WASD Move  •  E Target  •  LMB Draw  •  Esc Pause  •  [H] Resume")
	_expect(hint != null and basic_lbl != null and heal_lbl != null and ult_lbl != null and footer_lbl != null,
		"The saved gameplay stage loads the real Moveset guide and tutorial")
	if hint == null or basic_lbl == null or heal_lbl == null or ult_lbl == null or footer_lbl == null:
		session.queue_free()
		await process_frame
		return

	_check_label(hint, "Move with WASD.  •  T skips the tutorial.")
	_check_label(basic_lbl, "Basic attack")
	var hud: GameplayHud = stage.get_node(^"GameplayHud") as GameplayHud
	var ult_label: Label = stage.find_child("UltValueLabel", true, false) as Label
	hud.set_ult_display(60, 100)
	_expect(ult_label != null and ult_label.visible and ult_label.text == "60 / 100",
		"Charging POWER retains the visible numeric label above the artist gauge")
	hud.set_ult_display(100, 100)
	_expect(ult_label != null and ult_label.visible and ult_label.text == "100 / 100 READY!",
		"Full POWER shows numeric READY! in English")
	preference.set_language(&"id")
	await process_frame
	_expect(ult_label != null and ult_label.visible and ult_label.text == "100 / 100 SIAP!",
		"Switching to Indonesian refreshes the full POWER READY indicator to SIAP!")
	_check_label(hint, "Gunakan WASD untuk bergerak.  •  T lewati tutorial.")
	_check_label(basic_lbl, "Serangan Dasar")
	_check_label(heal_lbl, "Pulihkan (25)")
	_check_label(ult_lbl, "Ultimate")
	_check_label(footer_lbl, "WASD Gerak  •  E Target  •  Klik Kiri Gambar  •  Esc Jeda  •  [H] Lanjut")
	var previous_hint_text: String = hint.text
	var hint_variants: Array[String] = [
		GameplayTranslation.TUTORIAL_POWER_HINT % [15, 100],
		GameplayTranslation.TUTORIAL_HEAL_HINT % [15, 25],
		GameplayTranslation.TUTORIAL_LIGHTNING_ONLY_HINT % [15],
		GameplayTranslation.TUTORIAL_LIGHTNING_HINT % [15, 25],
	]
	var viewport_center_x: float = root.get_visible_rect().size.x * 0.5
	for variant_text: String in hint_variants:
		preference.set_language(&"id")
		hint.text = variant_text
		await process_frame
		var id_hint_rect: Rect2 = hint.get_global_rect()
		_expect(absf(id_hint_rect.get_center().x - viewport_center_x) <= 1.0
			and id_hint_rect.size.x <= 720.0 and id_hint_rect.end.y <= 130.0,
			"Indonesian TutorialHint stays centered within bounds: %s" % variant_text)
		preference.set_language(&"en")
		await process_frame
		var en_hint_rect: Rect2 = hint.get_global_rect()
		_expect(absf(en_hint_rect.get_center().x - viewport_center_x) <= 1.0
			and en_hint_rect.size.x <= 720.0 and en_hint_rect.end.y <= 130.0,
			"English TutorialHint stays centered within bounds: %s" % variant_text)
	preference.set_language(&"id")
	hint.text = previous_hint_text
	await process_frame
	var encounter: Label = stage.find_child("EncounterNotice", true, false) as Label
	_expect(encounter != null and encounter.text == "Latihan   •   2 tersisa",
		"The training encounter refreshes in Indonesian")
	_check_label(stage.find_child("TargetTitleLabel", true, false) as Label, "SASARAN")
	_check_label(stage.find_child("TargetValueLabel", true, false) as Label, "Pengintai 1")
	var combat: Node = stage.get(&"_combat") as Node
	combat.call(&"resolve_spell", &"lightning")
	_check_label(stage.find_child("SpellNotice", true, false) as Label, "Isi penuh POWER untuk Lightning.")
	session.call(&"request_pause")
	await process_frame
	await process_frame
	var pause_title: Label = _find_label(session.get_child(2), "PAUSE") if session.get_child_count() > 2 else null
	_check_label(pause_title, "JEDA")
	var pause_hint: Label = session.get_child(2).find_child("PauseHintLabel", true, false) as Label if session.get_child_count() > 2 else null
	_check_label(pause_hint, "Atas/Bawah atau Mouse · Enter/Space Pilih · Esc Lanjutkan")
	var quit_button: Button = session.find_child("QuitButton", true, false) as Button
	_expect(quit_button != null and TranslationServer.translate(StringName(quit_button.text)) == &"Menu Utama",
		"The pause action names its actual destination in Indonesian")
	var escape: InputEventKey = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape)
	guide.set_expanded(false)
	var toggle_btn: TextureButton = guide.get_toggle_button()
	_expect(toggle_btn != null and toggle_btn.tooltip_text == "Panduan Jurus (H)",
		"Collapsed MovesetButton updates tooltip in Indonesian")
	stage.get_node(^"Tutorial").call(&"finish_training_practice")
	_expect(encounter != null and encounter.text.begins_with("Tutorial Selesai"),
		"The training-to-combat transition is localized")
	preference.prepare_stage_text(42, 100, 15)
	_expect(TranslationServer.translate(&"Heart Outline (top notch): Restore 1 heart (15 POWER)") == &"Garis Hati (lekukan atas): Pulihkan 1 hati (15 POWER)"
		and TranslationServer.translate(&"Heart Loop: Heal (15 POWER)") == &"Heart Loop: Pulihkan HP (15 POWER)"
		and TranslationServer.translate(&"Basic hit +42 POWER  •  Lightning 100  •  Love 15  •  T dismisses")
			== &"Serangan dasar +42 POWER  •  Lightning 100  •  Love 15  •  T tutup",
		"Localized gameplay copy uses the stage's configured values and fixed spell names")
	_expect(TranslationServer.translate(&"Victory") == &"Menang"
		and TranslationServer.translate(&"Defeat") == &"Kalah", "The two outcome titles are localized")
	var timer: Timer = stage.get_node(^"WaveIntermission") as Timer
	var opponents: Node = stage.get_node(^"Opponents")
	await timer.timeout
	for wave: int in range(1, 5):
		_expect(encounter != null and encounter.text == "Gelombang %d / 4" % wave,
			"Combat Wave %d shows the localized wave counter without remaining-enemy suffix" % wave)
		if wave == 4:
			var selector: Node = stage.get_node(^"Player/TargetSelector")
			var target_label: Label = stage.find_child("TargetValueLabel", true, false) as Label
			var shown: Array[StringName] = []
			for target: int in range(opponents.get_child_count()):
				shown.append(TranslationServer.translate(StringName(target_label.text)))
				selector.call(&"cycle_target")
			_expect(&"Pengintai 5" in shown and &"Pengintai 6" in shown, "The two new Wave 4 target names are localized")
		for enemy: Node in opponents.get_children():
			enemy.call(&"die")
		await timer.timeout
	_expect(encounter != null and encounter.text == "Bos Akhir   450 / 450", "The live boss notice uses Indonesian")
	_check_label(stage.find_child("TargetValueLabel", true, false) as Label, "Bos")

	root.get_node(^"EventBus").emit_signal(&"game_over")
	await process_frame
	await process_frame
	var outcome: Node = session.get_child(1)
	_expect(outcome.scene_file_path.ends_with("/outcome_screen.tscn") and preference.get_language() == &"id",
		"The chosen language survives the transition to the real outcome")
	_check_label(outcome.find_child("OutcomeTitleLabel", true, false) as Label, "Kalah")
	outcome.emit_signal(&"restart_requested")
	await process_frame
	await process_frame
	var restarted: Node = session.get_child(1)
	_expect(not is_instance_valid(stage) and restarted.find_child("TutorialHint", true, false) == null
		and preference.get_language() == &"id", "Restart retains ID and skips the first-run lesson")
	var live_encounter: Label = restarted.find_child("EncounterNotice", true, false) as Label
	_expect(live_encounter != null and live_encounter.text.begins_with("Gelombang 1 / 4"),
		"The first live encounter refreshes in Indonesian")
	var restarted_guide: Node = restarted.get_node(^"ControlsGuide")
	var restarted_heading: Label = _find_label(restarted_guide, "Serangan Dasar")
	_check_label(restarted_heading, "Serangan Dasar")
	preference.set_language(&"en")
	await process_frame
	_check_label(restarted_heading, "Basic attack")
	var help: InputEventKey = InputEventKey.new()
	help.keycode = KEY_H
	help.pressed = true
	root.push_input(help)
	_expect(paused, "The restarted stage can open the guide")
	session.queue_free()
	# Let the headless audio driver release stopped menu and outcome cues.
	await create_timer(0.25).timeout
	_expect(not paused, "Session exit releases the guide-owned pause")
	await _test_ending_dialogue_localization(preference)


func _test_ending_dialogue_localization(preference: LanguagePreference) -> void:
	var ending: DialogueOverlay = DialogueOverlay.new()
	ending.name = &"EndingDialogue"
	root.add_child(ending)
	await process_frame
	preference.set_language(&"en")
	ending.start(DaytimeStory.ending_lines())
	await process_frame
	var box: Control = ending.find_child("DialogueBox", true, false) as Control
	var frame: Control = ending.find_child("DialogueFrame", true, false) as Control
	var nameplate: Control = ending.find_child("Nameplate", true, false) as Control
	var skip_btn: Control = ending.find_child("SkipButton", true, false) as Control
	var speaker: Label = ending.find_child("Speaker", true, false) as Label
	var body: Label = ending.find_child("DialogueText", true, false) as Label
	var controls: Label = ending.find_child("DialogueControls", true, false) as Label
	_expect(box != null and frame != null and nameplate != null and skip_btn != null
		and ending.get_node_or_null(^"PortraitLayer") == null and ending.get_node_or_null(^"PaintedWorld") == null,
		"BATCH-DIALOGUE-03: Ending reuses Opening artist UI without duplicate portraits or opaque backdrop")
	_expect(speaker != null and speaker.text == "Kuroneko" and body != null and body.text == "WE DID IT!",
		"Ending starts on Kuroneko's finalized English celebration line")
	var left_nameplate_x: float = nameplate.get_global_rect().position.x if nameplate != null else 0.0
	_check_label(controls, "Left Click / Space   ·   Esc to skip")
	ending.sequence.advance()
	await process_frame
	_expect(speaker != null and speaker.text == "Felice" and body != null and body.text == "YEAH WE DID IT!",
		"BATCH-DIALOGUE-03: Ending speaker uses official name Felice")
	var right_nameplate_x: float = nameplate.get_global_rect().position.x if nameplate != null else 0.0
	_expect(right_nameplate_x > left_nameplate_x + 400.0,
		"BATCH-DIALOGUE-03: Felice nameplate moves cleanly to the right side under Felice")
	ending.sequence.advance()
	await process_frame
	_expect(body != null and "Felice" in body.text and not ("Okayo" in body.text),
		"BATCH-DIALOGUE-03: English Ending body references Felice")
	preference.set_language(&"id")
	await process_frame
	_expect(body != null and "Felice" in body.text and not ("Okayo" in body.text)
		and body.get_visible_line_count() >= body.get_line_count(),
		"BATCH-DIALOGUE-03: Indonesian Ending body references Felice and wraps without clipping")
	_check_label(controls, "Klik Kiri / Spasi   ·   Esc lewati")
	ending.sequence.advance()
	ending.sequence.advance()
	await process_frame
	_expect(body != null and body.get_visible_line_count() >= body.get_line_count(),
		"BATCH-DIALOGUE-03: Longest Indonesian Ending line wraps cleanly inside Opening box")
	preference.set_language(&"en")
	await process_frame
	_expect(body != null and body.get_visible_line_count() >= body.get_line_count(),
		"BATCH-DIALOGUE-03: Longest English Ending line wraps cleanly inside Opening box")
	ending.sequence.skip()
	ending.queue_free()
	await process_frame


func _find_label(parent: Node, text: String) -> Label:
	for child: Node in parent.find_children("*", "Label", true, false):
		var label: Label = child as Label
		if label.text == text:
			return label
	return null


func _check_label(label: Label, expected: String) -> void:
	_expect(label != null and String(TranslationServer.translate(StringName(label.text))) == expected
		and label.get_total_character_count() == expected.length(),
		"The actual label renders the selected language: %s" % expected)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("LOCALIZATION FAIL: " + message)
