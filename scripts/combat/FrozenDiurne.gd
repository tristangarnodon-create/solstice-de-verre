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
	var final_amt := amount
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		var p: Node = players[0]
		var team: Array = p.get("team_ids") if p.get("team_ids") is Array else []
		if ("noemi" in team) and (p is Node2D) and global_position.distance_to((p as Node2D).global_position) <= 180.0:
			final_amt = maxi(1, int(float(final_amt) * 0.65))
		var perks: Array = p.get("rift_perks") if p.get("rift_perks") is Array else []
		for pk in perks:
			if "Protection Diurne" in str(pk):
				final_amt = maxi(1, int(float(final_amt) * 0.75))
				break
	integrity = maxi(0, integrity - final_amt)
	bar.value = integrity
	modulate = Color(1.0, 0.5, 0.5)
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color.WHITE, 0.25)
	if integrity <= 0:
		integrity_broken.emit()
