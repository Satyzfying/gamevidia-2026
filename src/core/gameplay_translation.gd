class_name GameplayTranslation
extends Translation

const TUTORIAL_CHARGE_HINT: String = "Basic hit +%d POWER  •  Lightning %d  •  Love %d  •  T dismisses"
const TUTORIAL_POWER_HINT: String = "Basic hit +%d POWER  •  Fill %d POWER for Lightning  •  T dismisses"
const TUTORIAL_HEAL_HINT: String = "Basic hit +%d POWER  •  Heart from top notch heals (%d POWER)  •  T dismisses"
const TUTORIAL_LIGHTNING_ONLY_HINT: String = "Full POWER: 1 continuous 3-segment zigzag (top/bottom)  •  Basic hit +%d"
const TUTORIAL_LIGHTNING_HINT: String = "Full POWER: 1 continuous 3-segment zigzag  •  Basic +%d  •  Heart (%d POWER)"
const INDONESIAN_TEXT: Dictionary[StringName, StringName] = {
	&"Move with WASD.  •  T skips the tutorial.": &"Gunakan WASD untuk bergerak.  •  T lewati tutorial.",
	&"Press E to switch targets.  •  T skips.": &"Tekan E untuk mengganti target.  •  T lewati.",
	&"Drag a straight line with the left mouse button to hit.  •  T skips.": &"Tahan klik kiri lalu tarik garis lurus untuk menyerang.  •  T lewati.",
	&"Move near an enemy or wait for the next wave.  •  T skips.": &"Dekati musuh atau tunggu gelombang berikutnya.  •  T lewati.",
	&"Hold Left Click and draw a horizontal line to hit.  •  T skips.": &"Tahan klik kiri dan gambar garis mendatar untuk menyerang.  •  T lewati.",
	&"Hold Left Click and draw a vertical line to hit.  •  T skips.": &"Tahan klik kiri dan gambar garis tegak untuk menyerang.  •  T lewati.",
	&"Defeat both training enemies to start!  •  T skips.": &"Kalahkan kedua musuh latihan untuk mulai!  •  T lewati.",
	&"Controls ([H] Hide)": &"Kontrol ([H] Sembunyikan)",
	&"Controls ([H] Resume)": &"Kontrol ([H] Lanjutkan)",
	&"[H] Resume": &"[H] Lanjutkan",
	&"WASD: Move | E: Target | Esc: Pause": &"WASD: Gerak | E: Target | Esc: Jeda",
	&"LMB Drag — Horizontal: Slash | Vertical: Cleave": &"Seret klik kiri — Mendatar: Tebas | Tegak: Belah",
	&"Continuous 3-Segment Zigzag (top/bottom): Lightning Ult (full POWER)": &"Zigzag 3 Ruas Menyambung (atas/bawah): Lightning (POWER penuh)",
	&"3-Stroke Zigzag: Lightning Ult (full POWER)": &"Zigzag 3 ruas: Lightning (POWER penuh)",
	&"3-Stroke Zigzag: Lightning Ult (full gauge)": &"Zigzag 3 ruas: Lightning (POWER penuh)",
	&"Heart Outline (top notch): Restore 1 heart": &"Garis Hati (lekukan atas): Pulihkan 1 hati",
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
	&"Heart Outline": &"Garis Hati",
	&"Heart Loop": &"Bentuk Hati",
	&"Gesture not recognized.": &"Gerakan tidak dikenali.",
	&"Basic attack cooling down.": &"Serangan dasar sedang cooldown.",
	&"Fill the gauge to cast Lightning.": &"Isi penuh POWER untuk Lightning.",
	&"No enemies to hit.": &"Tidak ada musuh untuk diserang.",
	&"No target in range.": &"Tidak ada target dalam jangkauan.",
	&"Health is already full.": &"Hati sudah penuh.",
	&"Wave %d / %d": &"Gelombang %d / %d",
	&"Wave %d / %d   •   %d left": &"Gelombang %d / %d   •   %d tersisa",
	&"Training   •   %d left": &"Latihan   •   %d tersisa",
	&"Tutorial Complete   •   Wave 1 incoming": &"Tutorial Selesai   •   Gelombang 1 berikutnya",
	&"Wave %d / %d cleared   •   Wave %d incoming": &"Gelombang %d / %d selesai   •   Gelombang %d berikutnya",
	&"Wave %d / %d cleared   •   Final Boss incoming": &"Gelombang %d / %d selesai   •   Bos Akhir berikutnya",
	&"Final Boss   %d / %d": &"Bos Akhir   %d / %d",
	&"TARGET": &"SASARAN",
	&"None": &"Tidak ada",
	&"Scout 1": &"Pengintai 1",
	&"Scout 2": &"Pengintai 2",
	&"Scout 3": &"Pengintai 3",
	&"Scout 4": &"Pengintai 4",
	&"Scout 5": &"Pengintai 5",
	&"Scout 6": &"Pengintai 6",
	&"Boss": &"Bos",
	&"PAUSE": &"JEDA",
	&"Pause (Esc)": &"Jeda (Esc)",
	&"Resume": &"Lanjutkan",
	&"Restart": &"Mulai Ulang",
	&"Main Menu": &"Menu Utama",
	&"Victory": &"Menang",
	&"Defeat": &"Kalah",
	&"Up/Down or Mouse · Enter/Space Select · Esc Resume": &"Atas/Bawah atau Mouse · Enter/Space Pilih · Esc Lanjutkan",
	&"Left Click / Space   ·   Esc to skip": &"Klik Kiri / Spasi   ·   Esc lewati",
	&"Left Click / Space   ·   Esc to skip   ·   T dismisses tutorial": &"Klik Kiri / Spasi   ·   Esc lewati   ·   T lewati tutorial",
	&"%d / %d READY!": &"%d / %d SIAP!",
	&"START": &"MULAI",
	&"SETTINGS": &"PENGATURAN",
	&"EXIT": &"KELUAR",
	&"Settings": &"Pengaturan",
	&"Game Audio": &"Audio Game",
	&"SFX Audio": &"Audio SFX",
	&"Language": &"Bahasa",
	&"Basic attack": &"Serangan Dasar",
	&"Heal": &"Pulihkan",
	&"Ultimate": &"Ultimate",
	&"Moveset Guide (H)": &"Panduan Jurus (H)",
	&"Close Moveset Guide (H)": &"Tutup Panduan Jurus (H)",
	&"WASD Move  •  E Target  •  LMB Draw  •  Esc Pause  •  [H] Resume": &"WASD Gerak  •  E Target  •  Klik Kiri Gambar  •  Esc Jeda  •  [H] Lanjut",
	&"WASD Move  •  E Target  •  LMB Draw  •  Esc Pause  •  [H] Hide": &"WASD Gerak  •  E Target  •  Klik Kiri Gambar  •  Esc Jeda  •  [H] Tutup",
}


func _init() -> void:
	locale = "id"
	for source: StringName in INDONESIAN_TEXT:
		add_message(source, INDONESIAN_TEXT[source])


## The existing guide formats its counts into the English text before the label translates it.
func add_stage_values(hit_charge: int, lightning_cost: int, heal_cost: int) -> void:
	if hit_charge > 0:
		add_message("Basic hits: +%d POWER each" % hit_charge, "Serangan dasar tepat sasaran: +%d POWER" % hit_charge)
		add_message("Basic hits: +%d charge each" % hit_charge, "Serangan dasar tepat sasaran: +%d POWER" % hit_charge)
	if heal_cost > 0:
		add_message("Heart Outline (top notch): Restore 1 heart (%d POWER)" % heal_cost,
			"Garis Hati (lekukan atas): Pulihkan 1 hati (%d POWER)" % heal_cost)
		add_message("Heart Loop: Heal (%d POWER)" % heal_cost, "Heart Loop: Pulihkan HP (%d POWER)" % heal_cost)
		add_message("Heart Loop: Heal (%d charge)" % heal_cost, "Heart Loop: Pulihkan HP (%d POWER)" % heal_cost)
		add_message("Heal (%d POWER)" % heal_cost, "Pulihkan HP (%d POWER)" % heal_cost)
		add_message("Heal (%d charge)" % heal_cost, "Pulihkan HP (%d POWER)" % heal_cost)
		add_message("Love needs %d POWER." % heal_cost, "Love memerlukan %d POWER." % heal_cost)
		add_message("Love needs %d charge." % heal_cost, "Love memerlukan %d POWER." % heal_cost)
	var amounts: Array[int] = [hit_charge, lightning_cost, heal_cost]
	add_message(TUTORIAL_CHARGE_HINT % amounts, "Serangan dasar +%d POWER  •  Lightning %d  •  Love %d  •  T tutup" % amounts)
	var power_amounts: Array[int] = [hit_charge, lightning_cost]
	add_message(TUTORIAL_POWER_HINT % power_amounts, "Serangan dasar +%d POWER  •  Penuhi %d POWER untuk Lightning  •  T tutup" % power_amounts)
	var tutorial_costs: Array[int] = [hit_charge, heal_cost]
	add_message(TUTORIAL_HEAL_HINT % tutorial_costs, "Serangan dasar +%d POWER  •  Hati dari lekukan atas (%d POWER)  •  T tutup" % tutorial_costs)
	add_message(TUTORIAL_LIGHTNING_ONLY_HINT % [hit_charge], "POWER penuh: 1 zigzag 3 ruas menyambung (atas/bawah)  •  Dasar +%d" % [hit_charge])
	add_message(TUTORIAL_LIGHTNING_HINT % tutorial_costs, "POWER penuh: 1 zigzag 3 ruas menyambung  •  Dasar +%d  •  Hati (%d POWER)" % tutorial_costs)
