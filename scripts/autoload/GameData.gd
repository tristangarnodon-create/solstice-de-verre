extends Node
## Chargeur maître Data-Driven + monteur automatique de packs DLC (.pck).

signal dlc_packs_loaded(count: int)

var factions: Dictionary = {}
var characters: Array = []
var characters_by_id: Dictionary = {}
var characters_by_slug: Dictionary = {}

var banners_config: Dictionary = {}
var banners_list: Array = []

var disciplines: Dictionary = {}
var reactions: Dictionary = {}
var fuels: Dictionary = {}

var districts: Array = []
var districts_by_id: Dictionary = {}

var relics_by_owner: Dictionary = {}
var memory_sets: Array = []
var memory_sets_by_id: Dictionary = {}

var enemies_by_id: Dictionary = {}
var bosses: Array = []
var bosses_by_id: Dictionary = {}

var story_acts: Array = []
var affinity_quests: Dictionary = {}
var relations: Array = []
var hub_barks: Dictionary = {}
var hub_duos: Array = []

var loaded_dlc_packs: Array[String] = []


func _ready() -> void:
	reload_all_data()


func reload_all_data() -> void:
	_mount_external_dlc_packs()
	_load_core_json()
	_merge_dlc_json_overrides()


func _mount_external_dlc_packs() -> void:
	loaded_dlc_packs.clear()
	var dlc_dir_path := "user://dlc"
	if not DirAccess.dir_exists_absolute(dlc_dir_path):
		DirAccess.make_dir_recursive_absolute(dlc_dir_path)
		return
	var dir := DirAccess.open(dlc_dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	var packs: Array[String] = []
	while fname != "":
		if not dir.current_is_dir() and fname.to_lower().ends_with(".pck"):
			packs.append(dlc_dir_path.path_join(fname))
		fname = dir.get_next()
	dir.list_dir_end()
	packs.sort()
	for pck in packs:
		if ProjectSettings.load_resource_pack(pck, false):
			loaded_dlc_packs.append(pck.get_file())
	dlc_packs_loaded.emit(loaded_dlc_packs.size())


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("GameData: fichier introuvable -> " + path)
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	push_error("GameData: JSON invalide -> " + path)
	return {}


func _load_core_json() -> void:
	var char_data := _read_json("res://data/characters.json")
	factions = char_data.get("factions", {})
	characters = char_data.get("characters", [])
	characters_by_id.clear()
	characters_by_slug.clear()
	for c in characters:
		characters_by_id[c["id"]] = c
		characters_by_slug[c["slug"]] = c

	banners_config = _read_json("res://data/banners.json")
	banners_list = banners_config.get("banners", [])

	var disc_data := _read_json("res://data/disciplines.json")
	disciplines = disc_data.get("disciplines", {})
	reactions = disc_data.get("reactions", {})
	fuels = disc_data.get("fuels", {})

	var dist_data := _read_json("res://data/districts.json")
	districts = dist_data.get("districts", [])
	districts_by_id.clear()
	for d in districts:
		districts_by_id[d["id"]] = d

	var rel_data := _read_json("res://data/relics_memories.json")
	relics_by_owner.clear()
	for r in rel_data.get("relics", []):
		relics_by_owner[r["owner_id"]] = r
	memory_sets = rel_data.get("memory_sets", [])
	memory_sets_by_id.clear()
	for ms in memory_sets:
		memory_sets_by_id[ms["id"]] = ms

	var eb_data := _read_json("res://data/enemies_bosses.json")
	enemies_by_id.clear()
	for e in eb_data.get("enemies", []):
		enemies_by_id[e["id"]] = e
	bosses = eb_data.get("bosses", [])
	bosses_by_id.clear()
	for b in bosses:
		bosses_by_id[b["id"]] = b

	var story_data := _read_json("res://data/story_acts.json")
	story_acts = story_data.get("acts", [])

	var aff_data := _read_json("res://data/affinity_and_hub.json")
	affinity_quests = aff_data.get("affinity_quests", {})
	relations = aff_data.get("relations", [])
	hub_barks = aff_data.get("hub_barks", {})
	hub_duos = aff_data.get("hub_duos", [])


func _merge_dlc_json_overrides() -> void:
	# Permet aux packs DLC (.pck) d'ajouter nouveaux persos, bannières, actes ou boss via res://dlc_data/*.json
	var dlc_root := "res://dlc_data"
	if not DirAccess.dir_exists_absolute(dlc_root):
		return
	var dir := DirAccess.open(dlc_root)
	if dir == null:
		return
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if not dir.current_is_dir() and fn.ends_with(".json"):
			var patch := _read_json(dlc_root.path_join(fn))
			for c in patch.get("characters", []):
				if not characters_by_id.has(c["id"]):
					characters.append(c)
				characters_by_id[c["id"]] = c
			for b in patch.get("banners", []):
				banners_list.append(b)
			for act in patch.get("acts", []):
				story_acts.append(act)
			for boss in patch.get("bosses", []):
				bosses.append(boss)
				bosses_by_id[boss["id"]] = boss
		fn = dir.get_next()
	dir.list_dir_end()


func get_character(char_id: String) -> Dictionary:
	return characters_by_id.get(char_id, {})


func get_reaction(disc_a: String, disc_b: String) -> Dictionary:
	if disc_a == "" or disc_b == "" or disc_a == disc_b:
		return {}
	var pair: Array[String] = [disc_a, disc_b]
	pair.sort()
	var key: String = pair[0] + "+" + pair[1]
	var rx: Dictionary = reactions.get(key, {})
	if rx.is_empty():
		return {}
	var out: Dictionary = rx.duplicate()
	out["key"] = key
	return out


func get_chapter(chapter_id: String) -> Dictionary:
	for act in story_acts:
		for ch in act.get("chapters", []):
			if ch["id"] == chapter_id:
				return ch
	return {}
