extends Node
## SaveManager — Atomic .tmp -> rename saves with JSON float-to-int coercion on load.

const SAVE_DIR: String = "user://saves"


func _ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))


func slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]


func has_any_save() -> bool:
	for s in [1, 2, 3]:
		if FileAccess.file_exists(slot_path(s)):
			return true
	return false


func get_slot_summary(slot: int) -> Dictionary:
	var p := slot_path(slot)
	if not FileAccess.file_exists(p):
		return {}
	var data := _read_json(p)
	if data.is_empty():
		return {}
	var map_id := str(data.get("current_map_id", "oakhaven_pier"))
	var map_name := str(DataRegistry.get_map(map_id).get("name", map_id))
	var party: Array = data.get("active_party", [])
	return {
		"slot": slot,
		"map_name": map_name,
		"party_count": party.size(),
		"crowns": GameState.safe_int(data.get("crowns", 0), 0),
		"playtime": float(data.get("playtime_seconds", 0.0)),
		"saved_at": str(data.get("saved_at", ""))
	}


func save_slot(slot: int) -> bool:
	_ensure_dir()
	var payload := GameState.serialize()
	payload["saved_at"] = Time.get_datetime_string_from_system(false, true)
	var final_abs := ProjectSettings.globalize_path(slot_path(slot))
	var tmp_abs := final_abs + ".tmp"
	var f := FileAccess.open(tmp_abs, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: failed to open %s" % tmp_abs)
		return false
	f.store_string(JSON.stringify(payload, "  "))
	f.flush()
	f.close()
	var err := DirAccess.rename_absolute(tmp_abs, final_abs)
	if err != OK:
		push_error("SaveManager: atomic rename failed (%d)" % err)
		return false
	return true


func load_slot(slot: int) -> bool:
	var p := slot_path(slot)
	if not FileAccess.file_exists(p):
		return false
	var data := _read_json(p)
	if data.is_empty():
		return false
	GameState.deserialize(data)
	GameState.apply_window_mode()
	AudioManager.apply_volumes()
	return true


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return {}
	if typeof(parser.data) == TYPE_DICTIONARY:
		return parser.data
	return {}
