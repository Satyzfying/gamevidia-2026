class_name DialogueSequence
extends RefCounted
## Owns playback for one ordered sequence. Connect before calling start().

signal sequence_started()
signal line_changed(line: DialogueLine, index: int)
signal sequence_completed(skipped: bool)

var _lines: Array[DialogueLine] = []
var _index: int = 0
var _active: bool = false


func start(lines: Array[DialogueLine]) -> void:
	if _active:
		return
	_lines.clear()
	for line: DialogueLine in lines:
		if line != null:
			_lines.append(line)
	_index = 0
	_active = true
	sequence_started.emit()
	# A start observer may skip or advance synchronously.
	if not _active or _index != 0:
		return
	if _lines.is_empty():
		_finish(false)
	else:
		line_changed.emit(_lines[0], 0)


func is_active() -> bool:
	return _active


func advance() -> void:
	if not _active:
		return
	_index += 1
	if _index >= _lines.size():
		_finish(false)
	else:
		line_changed.emit(_lines[_index], _index)


func skip() -> void:
	if _active:
		_finish(true)


func _finish(skipped: bool) -> void:
	_active = false
	_lines.clear()
	sequence_completed.emit(skipped)
