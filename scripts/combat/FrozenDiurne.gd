extends Node2D
## Passant Diurne figé pendant l'Heure Blanche (Loi du Diurne : le protéger rapporte un bonus de rang).

signal integrity_broken

var integrity: int = 100
@onready var bar: ProgressBar = $ProgressBar


func _ready() -> void:
	add_to_group("diurnes")
	bar.max_value = 100
	bar.value = 100


func hit_by_echo(amount: int) -> void:
	if integrity <= 0:
		return
	integrity = maxi(0, integrity - amount)
	bar.value = integrity
	modulate = Color(1.0, 0.5, 0.5)
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color.WHITE, 0.25)
	if integrity <= 0:
		integrity_broken.emit()
