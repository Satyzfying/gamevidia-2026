class_name DaytimeWave
extends Resource

@export_range(1, 4, 1) var enemy_count: int = 2
@export_range(1, 300, 1, "suffix:HP") var enemy_hp: int = 60


func _init(count: int = 2, hp: int = 60) -> void:
	enemy_count = count
	enemy_hp = hp
