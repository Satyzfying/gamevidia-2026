class_name DialogueLine
extends Resource

@export var speaker: String = ""
@export_multiline var text_id: String = ""
@export_multiline var text_en: String = ""
@export var expression: Texture2D


## An untranslated English narrative line temporarily uses the original ID text.
func localized_text(preference: LanguagePreference) -> String:
	var english: String = text_id if text_en.strip_edges().is_empty() else text_en
	return preference.pick_text(english, text_id)
