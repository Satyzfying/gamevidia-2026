class_name GameplayTranslation
extends Translation

const TUTORIAL_CHARGE_HINT: String = "Basic hit +%d POWER  •  Lightning %d  •  Love %d  •  T dismisses"
const TUTORIAL_HEAL_HINT: String = "Basic hit +%d POWER  •  Draw a heart to heal (%d POWER)  •  T dismisses"
const TUTORIAL_LIGHTNING_HINT: String = "Full POWER: Draw a 3-stroke zigzag  •  Basic hit +%d  •  Heart heals (%d POWER)"
const INDONESIAN_TEXT: Dictionary[StringName, StringName] = {
	&"Move with WASD.  •  T skips the tutorial.": &"Gunakan WASD untuk bergerak.  •  T lewati tutorial.",
	&"Press E to switch targets.  •  T skips.": &"Tekan E untuk mengganti target.  •  T lewati.",
	&"Drag a straight line with the left mouse button to hit.  •  T skips.": &"Tahan klik kiri lalu tarik garis lurus untuk menyerang.  •  T lewati.",
	&"Move near an enemy or wait for the next wave.  •  T skips.": &"Dekati musuh atau tunggu gelombang berikutnya.  •  T lewati.",
	&"Hold Left Click and draw a horizontal line to hit.  •  T skips.": &"Tahan klik kiri dan gambar garis mendatar untuk menyerang.  •  T lewati.",
	&"Hold Left Click and draw a vertical line to hit.  •  T skips.": &"Tahan klik kiri dan gambar garis tegak untuk menyerang.  •  T lewati.",
	&"Controls ([H] Hide)": &"Kontrol ([H] Sembunyikan)",
	&"Controls ([H] Resume)": &"Kontrol ([H] Lanjutkan)",
	&"[H] Resume": &"[H] Lanjutkan",
	&"WASD: Move | E: Target | Esc: Pause": &"WASD: Gerak | E: Target | Esc: Jeda",
	&"LMB Drag — Horizontal: Slash | Vertical: Cleave": &"Seret klik kiri — Horizontal: Tebas | Vertical: Belah",
	&"3-Stroke Zigzag: Lightning Ult (full POWER)": &"Zigzag 3 ruas: Lightning (POWER penuh)",
	&"3-Stroke Zigzag: Lightning Ult (full gauge)": &"Zigzag 3 ruas: Lightning (POWER penuh)",
	&"Heart Loop: Heal": &"Heart Loop: Pulihkan HP",
	&"[H] Controls": &"[H] Kontrol",
	&"SPELL & CONTROLS": &"MANTRA & KONTROL",
	&"[H] Hide": &"[H] Sembunyikan",
	&"WASD Move  •  E Lock Target  •  Esc Pause": &"WASD Gerak  •  E Kunci Target  •  Esc Jeda",
	&"Hold Left Click + Drag to draw spells:": &"Tahan klik kiri lalu seret untuk menggambar mantra:",
	&"Slash Attack": &"Serangan Tebas",
	&"Cleave Attack": &"Serangan Belah",
	&"Ult (full POWER)": &"Ult (POWER penuh)",
	&"Ult (full gauge)": &"Ult (POWER penuh)",
	&"Heal Self": &"Pulihkan HP",
	&"[H] Spell Guide": &"[H] Panduan Mantra",
	&"Horizontal": &"Mendatar",
	&"Vertical": &"Tegak",
	&"Heart Loop": &"Bentuk Hati",
	&"Gesture not recognized.": &"Gerakan tidak dikenali.",
	&"Fill the gauge to cast Lightning.": &"Isi penuh POWER untuk Lightning.",
	&"No target in range.": &"Tidak ada target dalam jangkauan.",
	&"Health is already full.": &"HP sudah penuh.",
	&"Wave %d / %d   •   %d left": &"Gelombang %d / %d   •   %d tersisa",
	&"Wave %d / %d cleared   •   Wave %d incoming": &"Gelombang %d / %d selesai   •   Gelombang %d berikutnya",
	&"Wave %d / %d cleared   •   Final Boss incoming": &"Gelombang %d / %d selesai   •   Bos Akhir berikutnya",
	&"Final Boss   %d / %d": &"Bos Akhir   %d / %d",
	&"TARGET": &"SASARAN",
	&"None": &"Tidak ada",
	&"Scout 1": &"Pengintai 1",
	&"Scout 2": &"Pengintai 2",
	&"Scout 3": &"Pengintai 3",
	&"Scout 4": &"Pengintai 4",
	&"Boss": &"Bos",
	&"PAUSE": &"JEDA",
	&"Pause (Esc)": &"Jeda (Esc)",
	&"Resume": &"Lanjutkan",
	&"Restart": &"Mulai Ulang",
	&"Main Menu": &"Menu Utama",
	&"Up/Down or Mouse · Enter/Space Select · Esc Resume": &"Atas/Bawah atau Mouse · Enter/Spasi Pilih · Esc Lanjut",
	&"Left Click / Space   ·   Esc to skip": &"Klik Kiri / Spasi   ·   Esc lewati",
	&"Left Click / Space   ·   Esc to skip   ·   T dismisses tutorial": &"Klik Kiri / Spasi   ·   Esc lewati   ·   T lewati tutorial",
	&"%d / %d READY!": &"%d / %d SIAP!",
}


func _init() -> void:
	locale = "id"
	for source: StringName in INDONESIAN_TEXT:
		add_message(source, INDONESIAN_TEXT[source])


## The existing guide formats its counts into the English text before the label translates it.
func add_stage_values(hit_charge: int, lightning_cost: int, heal_cost: int) -> void:
	if hit_charge > 0:
		add_message("Basic hits: +%d POWER each" % hit_charge, "Serangan dasar: +%d POWER per serangan" % hit_charge)
		add_message("Basic hits: +%d charge each" % hit_charge, "Serangan dasar: +%d POWER per serangan" % hit_charge)
	if heal_cost > 0:
		add_message("Heart Loop: Heal (%d POWER)" % heal_cost, "Heart Loop: Pulihkan HP (%d POWER)" % heal_cost)
		add_message("Heart Loop: Heal (%d charge)" % heal_cost, "Heart Loop: Pulihkan HP (%d POWER)" % heal_cost)
		add_message("Heal (%d POWER)" % heal_cost, "Pulihkan HP (%d POWER)" % heal_cost)
		add_message("Heal (%d charge)" % heal_cost, "Pulihkan HP (%d POWER)" % heal_cost)
		add_message("Love needs %d POWER." % heal_cost, "Love memerlukan %d POWER." % heal_cost)
		add_message("Love needs %d charge." % heal_cost, "Love memerlukan %d POWER." % heal_cost)
	var amounts: Array[int] = [hit_charge, lightning_cost, heal_cost]
	add_message(TUTORIAL_CHARGE_HINT % amounts, "Serangan dasar +%d POWER  •  Lightning %d  •  Love %d  •  T tutup" % amounts)
	var tutorial_costs: Array[int] = [hit_charge, heal_cost]
	add_message(TUTORIAL_HEAL_HINT % tutorial_costs, "Serangan dasar +%d POWER  •  Gambar hati untuk pulihkan HP (%d POWER)  •  T tutup" % tutorial_costs)
	add_message(TUTORIAL_LIGHTNING_HINT % tutorial_costs, "POWER penuh: Gambar zigzag 3 ruas  •  Serangan dasar +%d  •  Hati pulihkan HP (%d POWER)" % tutorial_costs)
