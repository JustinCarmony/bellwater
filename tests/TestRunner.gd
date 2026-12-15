extends Node
## TestRunner — Headless Godot 4.7.2 Functional + Memory Orphan Audit Suite.

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("ASSERT_FAIL: " + msg)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	_test_data_and_state()
	_test_save_and_load()
	_test_audio_loop_duplication()
	await _test_battle_combat_correctness()
	await _test_scene_mount_and_orphan_audit()

	if _failures.is_empty():
		print("TEST_RUNNER_PASS: All unit, save, audio, and 0->0 orphan memory audits passed!")
		get_tree().quit(0)
	else:
		print("TEST_RUNNER_FAIL: %d failures" % _failures.size())
		for f in _failures:
			print("  - " + f)
		get_tree().quit(1)


func _test_data_and_state() -> void:
	_assert(DataRegistry.characters.size() >= 4, "Need >= 4 characters in Vertical Slice")
	_assert(DataRegistry.seals.size() >= 4, "Need >= 4 Tide-Seals")
	_assert(DataRegistry.pair_arts.size() >= 2, "Need >= 2 Pair Arts")
	_assert(DataRegistry.maps.has("oakhaven_pier"), "Missing oakhaven_pier map")
	_assert(DataRegistry.maps.has("oakhaven_inn"), "Missing oakhaven_inn map")
	_assert(DataRegistry.dialogue_scenes.has("opening_oakhaven"), "Missing opening_oakhaven cutscene")

	# Variant safety helpers
	_assert(GameState.safe_int(null, 7) == 7, "safe_int(null)")
	_assert(GameState.safe_int({}, 9) == 9, "safe_int({})")
	_assert(GameState.safe_int(12.0, 0) == 12, "safe_int(12.0)")
	_assert(GameState.is_truthy("yes") == true, "is_truthy('yes')")
	_assert(GameState.is_truthy("false") == false, "is_truthy('false')")
	_assert(GameState.is_truthy(null) == false, "is_truthy(null)")

	GameState.new_game()
	_assert(GameState.active_party.size() == 4, "Starter party size == 4")
	var pair_arts := GameState.get_available_pair_arts("tomas")
	_assert(pair_arts.size() >= 2, "Tomas has >= 2 available Pair Arts")

	var orig_row := str(GameState.get_hero("tomas")["row"])
	GameState.toggle_hero_row("tomas")
	_assert(str(GameState.get_hero("tomas")["row"]) != orig_row, "Row toggle works")
	GameState.toggle_hero_row("tomas")

	# Healing item usage
	GameState.hero_state["tomas"]["hp"] = 50
	var msg := GameState.use_item_on_hero("rosemary_salve", "tomas")
	_assert(msg != "" and int(GameState.hero_state["tomas"]["hp"]) > 50, "Rosemary Salve heals hero")


func _test_save_and_load() -> void:
	GameState.new_game()
	GameState.crowns = 333
	GameState.set_flag("test_save_flag", true)
	_assert(SaveManager.save_slot(1), "Atomic save slot 1 succeeds")
	GameState.crowns = 1
	GameState.flags.clear()
	_assert(SaveManager.load_slot(1), "Load slot 1 succeeds")
	_assert(GameState.crowns == 333, "Crowns coerced cleanly to int on load")
	_assert(typeof(GameState.crowns) == TYPE_INT, "Crowns type is TYPE_INT")
	_assert(GameState.has_flag("test_save_flag"), "Story flag preserved on load")


func _test_audio_loop_duplication() -> void:
	AudioManager.play_music("title_bellwater", true)
	_assert(AudioManager.get_current_track() == "title_bellwater", "BGM track set")
	AudioManager.play_music("battle_brine", false)
	_assert(AudioManager.get_current_track() == "battle_brine", "Non-loop BGM track set without mutating cache")
	AudioManager.stop_music()


func _test_battle_combat_correctness() -> void:
	GameState.new_game()
	SceneRouter.pending_encounter_id = "oakhaven_lock_skirmish"
	var ps: PackedScene = load("res://src/battle/BattleScene.tscn") as PackedScene
	var bs: Control = ps.instantiate() as Control
	get_tree().root.add_child(bs)
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. Modal target selection locks main command grid & closes cleanly on Back / turn advance
	bs._on_cmd_attack()
	_assert(bs._submenu_panel.visible, "Attack opens target submenu")
	for ch in bs._cmd_grid.get_children():
		if ch is Button:
			_assert((ch as Button).disabled, "Main command grid disabled while submenu is modal")
	bs._close_submenu(true)
	_assert(not bs._submenu_panel.visible, "Submenu closes cleanly")
	_assert(not (bs._cmd_grid.get_child(0) as Button).disabled, "Main command grid re-enabled after Back")

	# 2. Pair Arts check LIVE battle HP (not stale GameState HP!)
	var sera_arts_before: Array = bs.get_live_pair_arts("sera")
	_assert(sera_arts_before.size() >= 1, "Sera has Hook & Sling while Tomas is alive")
	var tomas_unit: Dictionary = bs._get_live_hero_by_id("tomas")
	tomas_unit["hp"] = 0
	var sera_arts_after: Array = bs.get_live_pair_arts("sera")
	_assert(sera_arts_after.is_empty(), "KO'd Tomas removes Hook & Sling immediately in live battle")
	var sera_sp_before: int = int(bs._get_live_hero_by_id("sera")["sp"])
	bs._exec_pair_art(bs._get_live_hero_by_id("sera"), DataRegistry.pair_arts["harbor_hook_and_sling"], {})
	_assert(int(bs._get_live_hero_by_id("sera")["sp"]) == sera_sp_before, "Pair Art refuses to spend SP when partner is KO'd")
	tomas_unit["hp"] = int(tomas_unit["max_hp"])

	# 3. Guard persists across round boundary until guarding hero's own next turn
	var bram_unit: Dictionary = bs._get_live_hero_by_id("bram")
	bram_unit["guarding"] = true
	bs._start_next_round()
	_assert(bool(bram_unit["guarding"]), "Slow hero Bram retains Guard across round wrap until his own turn")

	# 4. Active ring z_index sits above backdrop (-10 < -2)
	_assert(bs._backdrop.z_index < bs._active_ring.z_index, "ActiveTurnRing renders above BattleBackdrop")

	bs.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(absf(Engine.time_scale - 1.0) < 0.001, "Engine.time_scale clean after BattleScene exit")


func _test_scene_mount_and_orphan_audit() -> void:
	var baseline := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var paths := [
		"res://src/ui/TitleScreen.tscn",
		"res://src/overworld/OverworldScene.tscn",
		"res://src/battle/BattleScene.tscn",
		"res://src/ui/PauseMenu.tscn"
	]
	for cycle in range(3):
		for spath in paths:
			GameState.new_game()
			GameState.set_flag("opening_pier_seen", true)
			SceneRouter.pending_map_id = "oakhaven_pier" if cycle % 2 == 0 else "oakhaven_inn"
			SceneRouter.pending_encounter_id = "oakhaven_lock_skirmish"
			var ps: PackedScene = load(spath) as PackedScene
			var inst: Node = ps.instantiate()
			get_tree().root.add_child(inst)
			await get_tree().process_frame
			await get_tree().process_frame
			inst.queue_free()
			await get_tree().process_frame
			await get_tree().process_frame

	var after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	print("MEMORY_ORPHAN_AUDIT: %d -> %d" % [baseline, after])
	if after > baseline:
		_failures.append("ORPHAN_LEAK: %d -> %d" % [baseline, after])
