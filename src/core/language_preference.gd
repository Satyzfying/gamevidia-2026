class_name LanguagePreference
extends Node

signal language_changed(language: StringName)

const ENGLISH: StringName = &"en"
const INDONESIAN: StringName = &"id"
const SAVE_PATH: String = "user://language.cfg"
const SECTION: String = "language"
const KEY: String = "selected"

var _language: StringName = ENGLISH
var _preference_path: String = SAVE_PATH
var _gameplay_translation: GameplayTranslation = GameplayTranslation.new()


func _ready() -> void:
	_language = _load_language()
	TranslationServer.add_translation(_gameplay_translation)
	TranslationServer.set_locale(String(_language))


func _exit_tree() -> void:
	TranslationServer.remove_translation(_gameplay_translation)


func get_language() -> StringName:
	return _language


func get_language_label() -> String:
	return "ID" if _language == INDONESIAN else "ENG"


## Returns whether the code is accepted. A storage failure leaves the choice active in memory.
func set_language(language: StringName) -> bool:
	if not _is_supported(language):
		return false
	if language == _language:
		return true

	_language = language
	TranslationServer.set_locale(String(_language))
	var config: ConfigFile = ConfigFile.new()
	config.set_value(SECTION, KEY, String(_language))
	config.save(_preference_path)
	language_changed.emit(_language)
	return true


## Chooses a supplied dialogue variant. A missing or whitespace-only ID line falls back to English.
func pick_text(english: String, indonesian: String) -> String:
	return indonesian if _language == INDONESIAN and not indonesian.strip_edges().is_empty() else english


## Registers the actual values displayed by a stage's tutorial and Controls Guide.
func prepare_stage_text(scout_charge: int, lightning_cost: int, heal_cost: int) -> void:
	_gameplay_translation.add_stage_values(scout_charge, lightning_cost, heal_cost)


func _load_language() -> StringName:
	var config: ConfigFile = ConfigFile.new()
	if config.load(_preference_path) != OK:
		return ENGLISH
	var saved: Variant = config.get_value(SECTION, KEY, String(ENGLISH))
	if saved is String or saved is StringName:
		var language: StringName = StringName(saved)
		if _is_supported(language):
			return language
	return ENGLISH


func _is_supported(language: StringName) -> bool:
	return language == ENGLISH or language == INDONESIAN
