class_name DaytimeStory
extends RefCounted
## Quinta's Indonesian drafts. Populate text_en here when the English copy is approved.

const PAINTED_WORLD: Texture2D = preload("res://assets/sprites/backgrounds/daytime_bg.png")
const FIRST_PAINTED_LINE: int = 2


static func opening_lines() -> Array[DialogueLine]:
	return [
		_line("???", "Okayo..."),
		_line("???", "Okayo, bangun!"),
		_line("???", "Okayo, akhirnya kamu bangun!"),
		_line("Okayo", "Kamu...siapa...?"),
		_line("???", "Hai, Okayo. Perkenalkan, aku Kuroneko. Aku adalah pemilik dunia lukisan ini!"),
		_line("Okayo", "Dunia lukisan?"),
		_line("Kuroneko", "Kamu adalah orang terpilih, Okayo! Hanya kamu yang bisa menyelamatkan dunia ini dari monster AI."),
		_line("Kuroneko", "Okayo, AWAS! MEREKA DATANG, CEPAT NAIK KE ATAS KU!"),
	]


static func ending_lines() -> Array[DialogueLine]:
	return [
		_line("Kuroneko", "KITA BERHASILL!!"),
		_line("Okayo", "YAY KITA BERHASILL!!"),
		_line("Kuroneko", "Berkat bantuan kamu, dunia lukisan ini bisa terlindung dari monster-monster AI itu...Aku ucapkan terima kasih, Okayo."),
		_line("Okayo", "Sama-sama, senang jika bisa membantu kamu!"),
		_line("Kuroneko", "Aku harap, kamu bisa menjaga lukisan-lukisan asli hasil karya tangan manusia dari para AI itu kedepannya...dengan cara mu sendiri!"),
		_line("Okayo", "Aku akan mengusahakannya!"),
		_line("Kuroneko", "Terima kasih, tugas kamu di sini sudah selesai, Okayo. Kamu bisa kembali ke dunia kamu sekarang. Sampai jumpa."),
		_line("Okayo", "Sampai bertemu kembali."),
	]


static func tutorial_intro() -> Array[DialogueLine]:
	return [
		_line("Kuroneko", "Kamu bisa naik ke atas ku untuk terbang!"),
		_line("Okayo", "Uhh, WOAH!"),
		_line("Kuroneko", "Gawat, para AI sudah mendekat! Okayo, cepat, ayunkan kuas mu!"),
	]


static func tutorial_power() -> Array[DialogueLine]:
	return [_line("Kuroneko", "Itu adalah BASIC ATTACK, kamu bisa menyerang monster dengan itu. Setiap kali kamu menggunakan basic attack, POWER kamu akan terkumpul.")]


static func tutorial_lightning() -> Array[DialogueLine]:
	return [_line("Kuroneko", "Sekarang, coba lakukan ULTIMATE!")]


static func tutorial_lightning_reaction() -> Array[DialogueLine]:
	return [
		_line("Okayo", "...!!"),
		_line("Kuroneko", "Itu tadi adalah ULTIMATE, sangat ampuh untuk melawan musuh. POWER juga bisa digunakan untuk healing dengan menggambar bentuk HATI"),
	]


static func _line(speaker: String, indonesian: String, english: String = "") -> DialogueLine:
	var line: DialogueLine = DialogueLine.new()
	line.speaker = speaker
	line.text_id = indonesian
	line.text_en = english
	return line
