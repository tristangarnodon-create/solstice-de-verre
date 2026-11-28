extends Control
## Carnet de Veille (20 Hauts Faits & Missions Permanentes) V4.0.

signal back_to_hub

@onready var bg_tex: TextureRect = $BG
@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var title_lbl: Label = $Margin/VBox/Header/Title
@onready var btn_claim_all: Button = $Margin/VBox/Header/BtnClaimAll
@onready var cat_row: HBoxContainer = $Margin/VBox/CatRow
@onready var list_box: VBoxContainer = $Margin/VBox/Scroll/MissionList

var current_cat: String = "Toutes"


func _ready() -> void:
	if ResourceLoader.exists("res://assets/pixel/maps/hub_refuge_white.png"):
		bg_tex.texture = load("res://assets/pixel/maps/hub_refuge_white.png")
	btn_back.pressed.connect(func(): back_to_hub.emit())
	btn_claim_all.pressed.connect(func():
		var cnt := ProgressionManager.claim_all_missions()
		if cnt > 0:
			AudioManager.play_sfx("minigame_win")
		refresh()
	)
	for cat in ["Toutes", "Histoire", "Combat", "Exploration", "Collection"]:
		var b := Button.new()
		b.text = cat
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			current_cat = cat
			refresh()
		)
		cat_row.add_child(b)
	refresh()


func refresh() -> void:
	for b in cat_row.get_children():
		if b is Button:
			b.modulate = Color("#FFE27A") if b.text == current_cat else Color.WHITE

	for c in list_box.get_children():
		c.queue_free()

	var all_m := ProgressionManager.get_missions_status()
	var total_done := 0
	var claimable_cnt := 0
	for m in all_m:
		if bool(m["completed"]):
			total_done += 1
		if bool(m["completed"]) and not bool(m["claimed"]):
			claimable_cnt += 1

	title_lbl.text = "Carnet de Veille — %d/20 Hauts Faits" % total_done
	btn_claim_all.disabled = (claimable_cnt == 0)
	btn_claim_all.modulate = Color("#FFE27A") if claimable_cnt > 0 else Color.WHITE

	for m in all_m:
		if current_cat != "Toutes" and str(m["category"]) != current_cat:
			continue
		var pc := PanelContainer.new()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		pc.add_child(hb)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 4)
		hb.add_child(vb)

		var tl := Label.new()
		tl.add_theme_font_size_override("font_size", 16)
		tl.text = "[%s] %s (%d/%d)" % [m["category"], m["title"], int(m["progress"]), int(m["target"])]
		vb.add_child(tl)

		var dl := Label.new()
		dl.modulate = Color(0.82, 0.85, 0.92)
		dl.text = "%s  |  Récompenses : +%d Perles, +%d Encre, +%d Éclats" % [
			m["desc"], int(m["reward_pearls"]), int(m["reward_ink"]), int(m["reward_shards"])
		]
		vb.add_child(dl)

		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(0, 8)
		pb.max_value = float(m["target"])
		pb.value = float(m["progress"])
		pb.show_percentage = false
		vb.add_child(pb)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(148, 44)
		if bool(m["claimed"]):
			btn.text = "Réclamé ✓"
			btn.disabled = true
			pc.modulate = Color(0.70, 0.74, 0.82, 0.85)
		elif bool(m["completed"]):
			btn.text = "Réclamer !"
			btn.modulate = Color("#FFE27A")
			var mid: String = str(m["id"])
			btn.pressed.connect(func():
				if ProgressionManager.claim_mission(mid):
					AudioManager.play_sfx("ui_confirm")
					refresh()
			)
		else:
			btn.text = "En cours"
			btn.disabled = true
		hb.add_child(btn)
		list_box.add_child(pc)
