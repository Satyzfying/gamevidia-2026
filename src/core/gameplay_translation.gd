class_name GameplayTranslation
extends Translation

const TUTORIAL_CHARGE_HINT: String = "Scout defeat +%d charge  •  Lightning %d  •  Love %d  •  T dismisses"
const INDONESIAN_TEXT: Dictionary[StringName, StringName] = {
	&"Move with WASD.  •  T skips the tutorial.": &"Gunakan WASD untuk bergerak.  •  T lewati tutorial.",
	&"Press E to switch targets.  •  T skips.": &"Tekan E untuk mengganti target.  •  T lewati.",
	&"Drag a straight line with the left mouse button to hit.  •  T skips.": &"Tahan klik kiri lalu tarik garis lurus untuk menyerang.  •  T lewati.",
	&"Controls ([H] Hide)": &"Kontrol ([H] Sembunyikan)",
	&"WASD: Move | E: Target | Esc: Pause": &"WASD: Gerak | E: Target | Esc: Jeda",
	&"LMB Drag — Horizontal: Slash | Vertical: Cleave": &"Seret klik kiri — Horizontal: Tebas | Vertical: Belah",
	&"3-Stroke Zigzag: Lightning Ult (full gauge)": &"Zigzag 3 ruas: Lightning (meter penuh)",
	&"Heart Loop: Heal": &"Heart Loop: Pulihkan HP",
	&"[H] Controls": &"[H] Kontrol",
	&"SPELL & CONTROLS": &"MANTRA & KONTROL",
	&"[H] Hide": &"[H] Sembunyikan",
	&"WASD Move  •  E Lock Target  •  Esc Pause": &"WASD Gerak  •  E Kunci Target  •  Esc Jeda",
	&"Hold Left Click + Drag to draw spells:": &"Tahan klik kiri lalu seret untuk menggambar mantra:",
	&"Slash Attack": &"Serangan Tebas",
	&"Cleave Attack": &"Serangan Belah",
	&"Ult (full gauge)": &"Ult (meter penuh)",
	&"Heal Self": &"Pulihkan HP",
	&"[H] Spell Guide": &"[H] Panduan Mantra",
}


func _init() -> void:
	locale = "id"
	for source: StringName in INDONESIAN_TEXT:
		add_message(source, INDONESIAN_TEXT[source])


## The existing guide formats its counts into the English text before the label translates it.
func add_stage_values(scout_charge: int, lightning_cost: int, heal_cost: int) -> void:
	if scout_charge > 0:
		add_message("Defeat scouts: +%d charge each" % scout_charge, "Kalahkan scout: +%d poin per musuh" % scout_charge)
	if heal_cost > 0:
		add_message("Heart Loop: Heal (%d charge)" % heal_cost, "Heart Loop: Pulihkan HP (%d poin)" % heal_cost)
		add_message("Heal (%d charge)" % heal_cost, "Pulihkan HP (%d poin)" % heal_cost)
	var amounts: Array[int] = [scout_charge, lightning_cost, heal_cost]
	add_message(TUTORIAL_CHARGE_HINT % amounts, "Kalahkan scout: +%d poin  •  Lightning %d  •  Love %d  •  T tutup" % amounts)
