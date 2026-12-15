extends Node
## DataRegistry — Loads and validates all Bellwater JSON data via JSON.new().parse().

var characters: Dictionary = {}
var seals: Dictionary = {}
var pair_arts: Dictionary = {}
var items: Dictionary = {}
var enemies: Dictionary = {}
var encounters: Dictionary = {}
var maps: Dictionary = {}
var dialogue_scenes: Dictionary = {}
var duels: Dictionary = {}
var war_battles: Dictionary = {}


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	characters.clear()
	seals.clear()
	pair_arts.clear()
	items.clear()
	enemies.clear()
	encounters.clear()
	maps.clear()
	dialogue_scenes.clear()
	duels.clear()
	war_battles.clear()

	var c_data := _load_json("res://data/characters.json")
	if c_data.has("characters") and typeof(c_data["characters"]) == TYPE_DICTIONARY:
		characters = c_data["characters"]

	var s_data := _load_json("res://data/seals.json")
	if s_data.has("seals") and typeof(s_data["seals"]) == TYPE_DICTIONARY:
		seals = s_data["seals"]
	if s_data.has("pair_arts") and typeof(s_data["pair_arts"]) == TYPE_DICTIONARY:
		pair_arts = s_data["pair_arts"]

	var i_data := _load_json("res://data/items.json")
	if i_data.has("items") and typeof(i_data["items"]) == TYPE_DICTIONARY:
		items = i_data["items"]

	var e_data := _load_json("res://data/enemies.json")
	if e_data.has("enemies") and typeof(e_data["enemies"]) == TYPE_DICTIONARY:
		enemies = e_data["enemies"]
	if e_data.has("encounters") and typeof(e_data["encounters"]) == TYPE_DICTIONARY:
		encounters = e_data["encounters"]

	# Load known map files explicitly (works identically inside exported .pck without DirAccess traps!)
	var map_ids: PackedStringArray = [
		"oakhaven_pier",
		"oakhaven_inn",
		"sluice_road",
		"bellwater_keep",
		"bellwater_hall",
		"salt_pans",
		"highbridge_market",
		"sluice_citadel"
	]
	for mid in map_ids:
		var mp := "res://data/maps/%s.json" % mid
		if FileAccess.file_exists(mp):
			var md := _load_json(mp)
			if not md.is_empty():
				maps[mid] = md

	var dlg_files: PackedStringArray = [
		"opening_oakhaven",
		"act1_road_and_keep",
		"act1_salt_and_highbridge",
		"act1_citadel_climax",
		"companions_recruitment",
		"keep_hearth_banter",
		"coastal_chronicles"
	]
	for df in dlg_files:
		var dp := "res://data/dialogue/%s.json" % df
		if FileAccess.file_exists(dp):
			var dd := _load_json(dp)
			if dd.has("scenes") and typeof(dd["scenes"]) == TYPE_DICTIONARY:
				for sid in dd["scenes"].keys():
					dialogue_scenes[sid] = dd["scenes"][sid]

	if FileAccess.file_exists("res://data/duels/duels.json"):
		var du := _load_json("res://data/duels/duels.json")
		if du.has("duels") and typeof(du["duels"]) == TYPE_DICTIONARY:
			duels = du["duels"]

	if FileAccess.file_exists("res://data/warroom/war_battles.json"):
		var wb := _load_json("res://data/warroom/war_battles.json")
		if wb.has("war_battles") and typeof(wb["war_battles"]) == TYPE_DICTIONARY:
			war_battles = wb["war_battles"]


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataRegistry: missing JSON file %s" % path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("DataRegistry: unable to open %s" % path)
		return {}
	var text := f.get_as_text()
	f.close()
	var parser := JSON.new()
	var err := parser.parse(text)
	if err != OK:
		push_error("DataRegistry: JSON parse error in %s line %d: %s" % [path, parser.get_error_line(), parser.get_error_message()])
		return {}
	var data: Variant = parser.data
	if typeof(data) == TYPE_DICTIONARY:
		return data
	return {}


func get_character(cid: String) -> Dictionary:
	return characters.get(cid, {})


func get_seal(sid: String) -> Dictionary:
	return seals.get(sid, {})


func get_item(iid: String) -> Dictionary:
	return items.get(iid, {})


func get_enemy(eid: String) -> Dictionary:
	return enemies.get(eid, {})


func get_encounter(enc_id: String) -> Dictionary:
	return encounters.get(enc_id, {})


func get_map(mid: String) -> Dictionary:
	return maps.get(mid, {})


func get_dialogue(sid: String) -> Dictionary:
	return dialogue_scenes.get(sid, {})


func get_duel(did: String) -> Dictionary:
	return duels.get(did, {})


func get_war_battle(wid: String) -> Dictionary:
	return war_battles.get(wid, {})
