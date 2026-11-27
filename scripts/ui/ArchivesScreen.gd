extends Control
## Archives Mnésiques & Journal d'Enquête :
## 100% du lore, des 24 fiches psychologiques, des 14 relations secrètes et des 6 quartiers.

signal back_to_hub

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var tabs: TabContainer = $Margin/VBox/Tabs
@onready var chars_list: VBoxContainer = $Margin/VBox/Tabs/Personnages/Scroll/List
@onready var relations_list: VBoxContainer = $Margin/VBox/Tabs/Relations/Scroll/List
@onready var lore_list: VBoxContainer = $Margin/VBox/Tabs/Val_dOrphee/Scroll/List


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	refresh()


func refresh() -> void:
	for box in [chars_list, relations_list, lore_list]:
		for c in box.get_children():
			c.queue_free()

	for c in GameData.characters:
		var owned := ProgressionManager.is_char_owned(c["id"])
		var aff := int(ProgressionManager.state.get("affinity_points", {}).get(c["id"], 0))
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		var secret_txt: String = c["secret"] if (owned and aff >= 10) else "[Débloquez ce personnage et augmentez son Affinité pour révéler son secret inavouable]"
		lbl.text = "%02d. %s — %s [%s | %s]\nCitation : « %s »\nPsychologie : %s\nSecret : %s\n" % [
			int(c["num"]), c["name"], c["title"], c["rarity"], c["faction_name"],
			c["quote"].replace("\n", " "), c["psychology"], secret_txt
		]
		chars_list.add_child(lbl)
		chars_list.add_child(HSeparator.new())

	for rel in GameData.relations:
		var ca := GameData.get_character(rel["a"])
		var cb := GameData.get_character(rel["b"])
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		lbl.text = "✦ %s  ↔  %s\n   %s" % [ca.get("name", rel["a"]), cb.get("name", rel["b"]), rel["label"]]
		relations_list.add_child(lbl)

	var collected: Array = ProgressionManager.state.get("collected_secrets", [])
	for d in GameData.districts:
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		var found_cnt := 0
		for s in d.get("secrets", []):
			if s in collected:
				found_cnt += 1
		lbl.text = "◆ %s (%s) — Secrets trouvés : %d/%d\n  %s\n" % [
			d["name"], d["key_place"], found_cnt, d.get("secrets", []).size(), d["desc"]
		]
		lore_list.add_child(lbl)

	var rx_title := Label.new()
	rx_title.text = "\n=== LES 10 RÉACTIONS MNÉSIQUES ==="
	lore_list.add_child(rx_title)
	for k in GameData.reactions.keys():
		var rx: Dictionary = GameData.reactions[k]
		var rl := Label.new()
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD
		rl.text = "• %s (%s) : %s" % [rx["name"], k, rx["desc"]]
		lore_list.add_child(rl)
