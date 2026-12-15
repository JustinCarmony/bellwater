extends Node
## GameState — Runtime campaign state with typeof()-guarded Variant helpers.

signal state_changed

var active_party: Array[String] = []        # Up to 6 hero IDs
var recruited_roster: Array[String] = []    # All recruited companions (up to 18)
var story_locked_heroes: Array[String] = [] # Temporarily unavailable due to story (e.g. Nadia at Highbridge)
var unlocked_seals: Array[String] = []      # Tide-Seals unlocked through recruited companions
var hero_state: Dictionary = {}             # id -> {level, exp, hp, max_hp, sp, max_sp, atk, def, mag, spd, row, seal_id}
var inventory: Dictionary = {}              # item_id -> count
var crowns: int = 120
var flags: Dictionary = {}
var keep_tier: int = 1
var current_map_id: String = "oakhaven_pier"
var player_pos: Vector2 = Vector2(520, 620)
var player_facing: String = "right"
var objective_text: String = "Speak with Nadia and Captain Henrik at the Oakhaven Lock-Gate."
var journal_entries: Array[String] = []
var playtime_seconds: float = 0.0

# User settings
var settings: Dictionary = {
	"fullscreen": false,
	"music_volume": 0.85,
	"sfx_volume": 0.90
}


static func safe_int(v: Variant, fallback: int = 0) -> int:
	match typeof(v):
		TYPE_INT:
			return int(v)
		TYPE_FLOAT:
			return int(round(float(v)))
		TYPE_BOOL:
			return 1 if bool(v) else 0
		TYPE_STRING:
			var s := str(v).strip_edges()
			if s.is_valid_int():
				return s.to_int()
			if s.is_valid_float():
				return int(round(s.to_float()))
			return fallback
		_:
			return fallback


static func is_truthy(v: Variant) -> bool:
	match typeof(v):
		TYPE_BOOL:
			return bool(v)
		TYPE_INT:
			return int(v) != 0
		TYPE_FLOAT:
			return absf(float(v)) > 0.0001
		TYPE_STRING:
			var s := str(v).strip_edges().to_lower()
			return s != "" and s != "false" and s != "0"
		TYPE_ARRAY:
			return (v as Array).size() > 0
		TYPE_DICTIONARY:
			return (v as Dictionary).size() > 0
		_:
			return false


func _ready() -> void:
	new_game()


func _process(delta: float) -> void:
	playtime_seconds += delta


func new_game() -> void:
	active_party.clear()
	recruited_roster.clear()
	story_locked_heroes.clear()
	unlocked_seals.clear()
	hero_state.clear()
	inventory.clear()
	flags.clear()
	journal_entries.clear()

	crowns = 140
	keep_tier = 1
	current_map_id = "oakhaven_pier"
	player_pos = Vector2(520, 620)
	player_facing = "right"
	playtime_seconds = 0.0
	objective_text = "Speak with Nadia and Captain Henrik at the Oakhaven Lock-Gate."
	journal_entries.append("Veren toll-men chained the Oakhaven canal lock before dawn. Nadia is trying to bargain with Captain Henrik at the pier.")

	for cid in ["tomas", "nadia", "bram", "sera"]:
		recruit_hero(cid, true)

	add_item("rosemary_salve", 4)
	add_item("hearth_loaf", 2)
	add_item("brine_tonic", 2)
	add_item("smelling_salts", 1)
	state_changed.emit()


func recruit_hero(cid: String, add_to_active: bool = true) -> void:
	var cdef := DataRegistry.get_character(cid)
	if cdef.is_empty():
		return
	if not recruited_roster.has(cid):
		recruited_roster.append(cid)
	story_locked_heroes.erase(cid)
	var def_seal := str(cdef.get("default_seal", ""))
	if def_seal != "" and not unlocked_seals.has(def_seal):
		unlocked_seals.append(def_seal)
	if not hero_state.has(cid):
		var bs: Dictionary = cdef.get("base_stats", {})
		var mhp := safe_int(bs.get("max_hp", 100), 100)
		var msp := safe_int(bs.get("max_sp", 30), 30)
		var temper_bonus := safe_int(flags.get("weapons_tempered_count", 0), 0) * 4
		hero_state[cid] = {
			"id": cid,
			"level": safe_int(bs.get("level", 1), 1),
			"exp": 0,
			"hp": mhp,
			"max_hp": mhp,
			"sp": msp,
			"max_sp": msp,
			"atk": safe_int(bs.get("atk", 18), 18) + temper_bonus,
			"def": safe_int(bs.get("def", 12), 12),
			"mag": safe_int(bs.get("mag", 14), 14),
			"spd": safe_int(bs.get("spd", 15), 15),
			"row": str(cdef.get("default_row", "front")),
			"seal_id": str(cdef.get("default_seal", ""))
		}
	if add_to_active and not active_party.has(cid) and active_party.size() < 6:
		active_party.append(cid)
	recalculate_keep_tier()
	state_changed.emit()


func recalculate_keep_tier() -> void:
	var n := recruited_roster.size()
	if n >= 13:
		keep_tier = 3
	elif n >= 7:
		keep_tier = 2
	else:
		keep_tier = 1


func is_recruited(cid: String) -> bool:
	return recruited_roster.has(cid)


func remove_from_active(cid: String) -> void:
	if cid == "tomas":
		return
	active_party.erase(cid)
	state_changed.emit()


func story_lock_hero(cid: String) -> void:
	if cid == "tomas":
		return
	active_party.erase(cid)
	if not story_locked_heroes.has(cid):
		story_locked_heroes.append(cid)
	state_changed.emit()


func is_story_locked(cid: String) -> bool:
	return story_locked_heroes.has(cid)


func toggle_active_member(cid: String) -> String:
	if cid == "tomas":
		return "Tomas must lead the active squad."
	if story_locked_heroes.has(cid):
		return "%s is currently away along the coast." % str(DataRegistry.get_character(cid).get("name", cid))
	if not recruited_roster.has(cid):
		return ""
	if active_party.has(cid):
		if active_party.size() <= 1:
			return "Keep at least one companion active."
		active_party.erase(cid)
		state_changed.emit()
		return "Moved %s to Bellwater Keep reserve." % str(DataRegistry.get_character(cid).get("name", cid))
	else:
		if active_party.size() >= 6:
			return "Active squad is full (6/6). Move someone to reserve first."
		active_party.append(cid)
		state_changed.emit()
		return "Added %s to active squad." % str(DataRegistry.get_character(cid).get("name", cid))


func get_next_temper_cost() -> int:
	var tier := safe_int(flags.get("weapons_tempered_count", 0), 0)
	match tier:
		0:
			return 80
		1:
			return 140
		2:
			return 220
		_:
			return -1


func upgrade_party_weapons() -> String:
	var tier := safe_int(flags.get("weapons_tempered_count", 0), 0)
	var cost := get_next_temper_cost()
	if cost < 0:
		return "Every weapon in Bellwater is already tempered to Tier III — finest edge my forge can turn."
	if crowns < cost:
		return "Need %d Crowns for Tier %d forge tempering (you have %d)." % [cost, tier + 1, crowns]
	crowns -= cost
	for cid in hero_state.keys():
		hero_state[cid]["atk"] = safe_int(hero_state[cid]["atk"], 20) + 4
	set_flag("weapons_tempered_count", tier + 1)
	state_changed.emit()
	return "Dario completed Tier %d tempering across the entire roster (+4 ATK) for %d Crowns!" % [tier + 1, cost]


func get_hero(cid: String) -> Dictionary:
	return hero_state.get(cid, {})


func toggle_hero_row(cid: String) -> void:
	if not hero_state.has(cid):
		return
	var cur := str(hero_state[cid].get("row", "front"))
	hero_state[cid]["row"] = "back" if cur == "front" else "front"
	state_changed.emit()


func equip_seal(cid: String, seal_id: String) -> String:
	if not hero_state.has(cid):
		return ""
	if not unlocked_seals.has(seal_id):
		return "That Tide-Seal has not been unlocked yet."
	var sdef := DataRegistry.get_seal(seal_id)
	if sdef.is_empty():
		return ""
	hero_state[cid]["seal_id"] = seal_id
	state_changed.emit()
	return "%s attuned to %s." % [str(DataRegistry.get_character(cid).get("name", cid)), str(sdef.get("name", seal_id))]


func buy_item(item_id: String, qty: int = 1) -> String:
	var idef := DataRegistry.get_item(item_id)
	if idef.is_empty() or qty <= 0:
		return "That supply is out of stock."
	var unit_cost := safe_int(idef.get("price", 20), 20)
	var total := unit_cost * qty
	if crowns < total:
		return "Need %d Crowns for %s (you have %d)." % [total, str(idef.get("name", item_id)), crowns]
	crowns -= total
	add_item(item_id, qty)
	state_changed.emit()
	return "Bought %dx %s for %d Crowns." % [qty, str(idef.get("name", item_id)), total]


func set_flag(flag_name: String, val: Variant = true) -> void:
	flags[flag_name] = val
	state_changed.emit()


func has_flag(flag_name: String) -> bool:
	return is_truthy(flags.get(flag_name, false))


func add_journal(entry: String) -> void:
	if entry != "" and not journal_entries.has(entry):
		journal_entries.push_front(entry)
		state_changed.emit()


func add_item(item_id: String, qty: int = 1) -> void:
	if qty <= 0:
		return
	inventory[item_id] = safe_int(inventory.get(item_id, 0), 0) + qty
	state_changed.emit()


func consume_item(item_id: String, qty: int = 1) -> bool:
	var cur := safe_int(inventory.get(item_id, 0), 0)
	if cur < qty:
		return false
	cur -= qty
	if cur <= 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = cur
	state_changed.emit()
	return true


func use_item_on_hero(item_id: String, cid: String) -> String:
	var idef := DataRegistry.get_item(item_id)
	if idef.is_empty():
		return ""
	var kind := str(idef.get("kind", ""))
	var power := safe_int(idef.get("power", 30), 30)
	if kind == "heal_party_hp":
		if not consume_item(item_id, 1):
			return ""
		for hid in active_party:
			var h: Dictionary = hero_state[hid]
			if safe_int(h["hp"], 0) > 0:
				h["hp"] = mini(safe_int(h["max_hp"], 100), safe_int(h["hp"], 0) + power)
		state_changed.emit()
		return "Whole party restored %d HP." % power

	if not hero_state.has(cid):
		return ""
	var hs: Dictionary = hero_state[cid]
	var cname := str(DataRegistry.get_character(cid).get("name", cid))
	if kind == "heal_hp":
		var cur_hp := safe_int(hs["hp"], 0)
		var max_hp := safe_int(hs["max_hp"], 100)
		if cur_hp <= 0 or cur_hp >= max_hp:
			return ""
		if not consume_item(item_id, 1):
			return ""
		hs["hp"] = mini(max_hp, cur_hp + power)
		state_changed.emit()
		return "%s recovered %d HP." % [cname, power]
	elif kind == "heal_sp":
		var cur_sp := safe_int(hs["sp"], 0)
		var max_sp := safe_int(hs["max_sp"], 30)
		if cur_sp >= max_sp:
			return ""
		if not consume_item(item_id, 1):
			return ""
		hs["sp"] = mini(max_sp, cur_sp + power)
		state_changed.emit()
		return "%s recovered %d SP." % [cname, power]
	elif kind == "revive":
		if safe_int(hs["hp"], 0) > 0:
			return ""
		if not consume_item(item_id, 1):
			return ""
		hs["hp"] = mini(safe_int(hs["max_hp"], 100), power)
		state_changed.emit()
		return "%s stood back up!" % cname
	return ""


func rest_party() -> void:
	for cid in hero_state.keys():
		var h: Dictionary = hero_state[cid]
		h["hp"] = safe_int(h["max_hp"], 100)
		h["sp"] = safe_int(h["max_sp"], 30)
	state_changed.emit()


func grant_battle_rewards(exp_gain: int, crowns_gain: int) -> Array[String]:
	crowns += maxi(0, crowns_gain)
	flags["tessa_daily_salve_given"] = false
	var level_ups: Array[String] = []
	for cid in active_party:
		var h: Dictionary = hero_state[cid]
		if safe_int(h["hp"], 0) <= 0:
			h["hp"] = 1
		h["exp"] = safe_int(h["exp"], 0) + maxi(0, exp_gain)
		var needed := safe_int(h["level"], 1) * 60
		while safe_int(h["exp"], 0) >= needed:
			h["exp"] = safe_int(h["exp"], 0) - needed
			h["level"] = safe_int(h["level"], 1) + 1
			h["max_hp"] = safe_int(h["max_hp"], 100) + 12
			h["hp"] = safe_int(h["max_hp"], 100)
			h["max_sp"] = safe_int(h["max_sp"], 30) + 4
			h["sp"] = safe_int(h["max_sp"], 30)
			h["atk"] = safe_int(h["atk"], 20) + 2
			h["def"] = safe_int(h["def"], 12) + 2
			h["mag"] = safe_int(h["mag"], 14) + 2
			h["spd"] = safe_int(h["spd"], 15) + 1
			var cname := str(DataRegistry.get_character(cid).get("name", cid))
			level_ups.append("%s reached Lv.%d!" % [cname, safe_int(h["level"], 1)])
			needed = safe_int(h["level"], 1) * 60
	state_changed.emit()
	return level_ups


func get_available_pair_arts(actor_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pid in DataRegistry.pair_arts.keys():
		var pa: Dictionary = DataRegistry.pair_arts[pid]
		var partners: Array = pa.get("partners", [])
		if not partners.has(actor_id):
			continue
		var all_ok := true
		for p in partners:
			var ps := str(p)
			if not active_party.has(ps):
				all_ok = false
				break
			var hs := get_hero(ps)
			if safe_int(hs.get("hp", 0), 0) <= 0:
				all_ok = false
				break
		if all_ok:
			out.append(pa)
	return out


func format_playtime() -> String:
	var total := int(playtime_seconds)
	var hrs := total / 3600
	var mins := (total % 3600) / 60
	var secs := total % 60
	return "%02d:%02d:%02d" % [hrs, mins, secs]


func apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var is_fs := is_truthy(settings.get("fullscreen", false))
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if is_fs else DisplayServer.WINDOW_MODE_WINDOWED
	)


func serialize() -> Dictionary:
	return {
		"version": 2,
		"active_party": active_party.duplicate(),
		"recruited_roster": recruited_roster.duplicate(),
		"story_locked_heroes": story_locked_heroes.duplicate(),
		"unlocked_seals": unlocked_seals.duplicate(),
		"hero_state": hero_state.duplicate(true),
		"inventory": inventory.duplicate(true),
		"crowns": crowns,
		"flags": flags.duplicate(true),
		"keep_tier": keep_tier,
		"current_map_id": current_map_id,
		"player_pos": [player_pos.x, player_pos.y],
		"player_facing": player_facing,
		"objective_text": objective_text,
		"journal_entries": journal_entries.duplicate(),
		"playtime_seconds": playtime_seconds,
		"settings": settings.duplicate(true)
	}


func deserialize(data: Dictionary) -> void:
	active_party.clear()
	for x in data.get("active_party", []):
		active_party.append(str(x))
	recruited_roster.clear()
	for x in data.get("recruited_roster", []):
		recruited_roster.append(str(x))
	story_locked_heroes.clear()
	for x in data.get("story_locked_heroes", []):
		story_locked_heroes.append(str(x))
	unlocked_seals.clear()
	for x in data.get("unlocked_seals", []):
		unlocked_seals.append(str(x))
	if unlocked_seals.is_empty():
		for cid in recruited_roster:
			var ds := str(DataRegistry.get_character(cid).get("default_seal", ""))
			if ds != "" and not unlocked_seals.has(ds):
				unlocked_seals.append(ds)

	hero_state.clear()
	var raw_hs: Variant = data.get("hero_state", {})
	if typeof(raw_hs) == TYPE_DICTIONARY:
		for cid in (raw_hs as Dictionary).keys():
			var src: Dictionary = raw_hs[cid]
			hero_state[str(cid)] = {
				"id": str(cid),
				"level": safe_int(src.get("level", 1), 1),
				"exp": safe_int(src.get("exp", 0), 0),
				"hp": safe_int(src.get("hp", 100), 100),
				"max_hp": safe_int(src.get("max_hp", 100), 100),
				"sp": safe_int(src.get("sp", 30), 30),
				"max_sp": safe_int(src.get("max_sp", 30), 30),
				"atk": safe_int(src.get("atk", 18), 18),
				"def": safe_int(src.get("def", 12), 12),
				"mag": safe_int(src.get("mag", 14), 14),
				"spd": safe_int(src.get("spd", 15), 15),
				"row": str(src.get("row", "front")),
				"seal_id": str(src.get("seal_id", ""))
			}

	inventory.clear()
	var raw_inv: Variant = data.get("inventory", {})
	if typeof(raw_inv) == TYPE_DICTIONARY:
		for iid in (raw_inv as Dictionary).keys():
			var cnt := safe_int(raw_inv[iid], 0)
			if cnt > 0:
				inventory[str(iid)] = cnt

	crowns = safe_int(data.get("crowns", 0), 0)
	flags = data.get("flags", {}).duplicate(true) if typeof(data.get("flags", {})) == TYPE_DICTIONARY else {}
	keep_tier = safe_int(data.get("keep_tier", 1), 1)
	current_map_id = str(data.get("current_map_id", "oakhaven_pier"))
	var pp: Variant = data.get("player_pos", [520, 620])
	if typeof(pp) == TYPE_ARRAY and (pp as Array).size() >= 2:
		player_pos = Vector2(float(pp[0]), float(pp[1]))
	player_facing = str(data.get("player_facing", "right"))
	objective_text = str(data.get("objective_text", ""))
	journal_entries.clear()
	for je in data.get("journal_entries", []):
		journal_entries.append(str(je))
	playtime_seconds = float(data.get("playtime_seconds", 0.0))
	if typeof(data.get("settings", {})) == TYPE_DICTIONARY:
		for sk in (data["settings"] as Dictionary).keys():
			settings[sk] = data["settings"][sk]
	state_changed.emit()
