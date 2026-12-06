class_name DaytimeStory
extends RefCounted
## Finalized artist-authored narrative synchronized from Figma (2026-12-06 16:48 WIB).
## Empty Indonesian fields intentionally fall back to approved English via DialogueLine
## where Figma supplies English-only lines (no invented translations).

const PAINTED_WORLD: Texture2D = preload("res://assets/sprites/backgrounds/daytime_bg.png")
const FIRST_PAINTED_LINE: int = 2


static func opening_lines() -> Array[DialogueLine]:
	return [
		_line("???", "Felice...", "Felice..."),
		_line("???", "Felice, bangun!", "FELICE, WAKE UP!"),
		_line("Felice", "Kamu...siapa...?", "Who... Are you?"),
		_line("Kuroneko", "", "Who am I? I am Kuroneko! I'm here to help you get out of this AI World!"),
		_line("Felice", "", "AI... WORLD???"),
		_line("Kuroneko", "", "Yeah! I'll accompany you to fight the AIs here!"),
		_line("Kuroneko", "", "WATCH OUT! THEY'RE COMING!"),
	]


static func ending_lines() -> Array[DialogueLine]:
	return [
		_line("Kuroneko", "KITA BERHASILL!!", "WE DID IT!"),
		_line("Felice", "YAY KITA BERHASILL!!", "YEAH WE DID IT!"),
		_line("Kuroneko", "Berkat bantuan kamu, dunia lukisan ini bisa terlindung dari monster-monster AI itu...Aku ucapkan terima kasih, Felice.",
			"This world is saved because your help...thank you so much, Felice."),
		_line("Felice", "Sama-sama, senang jika bisa membantu kamu!", "No problem, I'm glad I could help!"),
		_line("Kuroneko", "Aku harap, kamu bisa menjaga lukisan-lukisan asli hasil karya tangan manusia dari para AI itu kedepannya...dengan cara mu sendiri!",
			"I hope you can protect real arts made my humans from now on...with your own way of course!"),
		_line("Felice", "Aku akan mengusahakannya!", "I'll do my best!"),
		_line("Kuroneko", "Terima kasih, tugas kamu di sini sudah selesai, Felice. Kamu bisa kembali ke dunia kamu sekarang. Sampai jumpa.",
			"Thank you, your job here is done, Felice. You can go back to your world. See you."),
		_line("Felice", "Sampai bertemu kembali.", "It was nice to meet you, Kuroneko, see you."),
	]


static func tutorial_intro() -> Array[DialogueLine]:
	return [
		_line("Kuroneko", "Kamu bisa naik ke atas ku untuk terbang!", "You can ride this platform to fly!"),
		_line("Felice", "", "OH WHOA!!"),
		_line("Kuroneko", "Gawat, para AI sudah mendekat! Felice, cepat, ayunkan kuas mu!",
			"OH NO! They're coming closer! Quick! Swing your brush!"),
	]


static func tutorial_power() -> Array[DialogueLine]:
	return [_line("Kuroneko", "Itu adalah BASIC ATTACK, kamu bisa menyerang monster dengan itu. Setiap kali kamu menggunakan basic attack, POWER kamu akan terkumpul.",
		"That's BASIC ATTACK, you can use that to attack the AIs. Everytime you use the basic attack, you're gaining POWER.")]


static func tutorial_lightning() -> Array[DialogueLine]:
	return [_line("Kuroneko", "Sekarang, coba lakukan ULTIMATE!", "Now, let's do ULTIMATE!")]


static func tutorial_lightning_reaction() -> Array[DialogueLine]:
	return [
		_line("Felice", "...!!", "...!!"),
		_line("Kuroneko", "Itu tadi adalah ULTIMATE, sangat ampuh untuk melawan musuh.",
			"That's ULTIMATE, a very strong attack to defeat the AIs."),
	]


static func tutorial_heal(heal_cost: int = 25) -> Array[DialogueLine]:
	return [
		_line("Kuroneko",
			"POWER juga bisa digunakan untuk healing dengan menggambar bentuk HATI (%d POWER — garis hati hampir tertutup, mulai dan akhiri di lekukan atas)." % heal_cost,
			"You can also use your POWER to heal yourself by drawing a HEART shape (%d POWER — a nearly closed outline starting and ending at its upper inward notch)." % heal_cost),
	]


static func _line(speaker: String, indonesian: String, english: String) -> DialogueLine:
	var line: DialogueLine = DialogueLine.new()
	line.speaker = speaker
	line.text_id = indonesian
	line.text_en = english
	return line
