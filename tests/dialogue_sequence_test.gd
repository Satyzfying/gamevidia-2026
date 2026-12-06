extends SceneTree

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var preference: LanguagePreference = root.get_node(^"Localization") as LanguagePreference
	var line: DialogueLine = DialogueLine.new()
	line.text_id = "Felice..."
	_expect(preference.get_language() == LanguagePreference.ENGLISH, "English is the default")
	_expect(line.localized_text(preference) == "Felice...", "Empty English uses the original ID")
	line.text_en = "English fixture"
	_expect(line.localized_text(preference) == line.text_en, "English data replaces the fallback")

	var sequence: DialogueSequence = DialogueSequence.new()
	var events: Array[String] = []
	sequence.sequence_started.connect(func() -> void: events.append("started"))
	sequence.line_changed.connect(func(_line: DialogueLine, index: int) -> void:
		events.append("line %d" % index))
	sequence.sequence_completed.connect(func(skipped: bool) -> void:
		events.append("skipped" if skipped else "completed"))
	sequence.start([line, null, line])
	sequence.advance()
	sequence.advance()
	sequence.advance()
	sequence.skip()
	_expect(events == ["started", "line 0", "line 1", "completed"] and not sequence.is_active(),
		"Ordered playback completes once and ignores null entries")
	events.clear()
	sequence.start([])
	sequence.skip()
	_expect(events == ["started", "completed"], "An empty sequence completes synchronously once")
	events.clear()
	sequence.start([line, line])
	sequence.skip()
	sequence.advance()
	_expect(events == ["started", "line 0", "skipped"], "Skip ends the whole sequence once")
	if _failures == 0:
		print("DIALOGUE SEQUENCE PASS")
	quit(0 if _failures == 0 else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
