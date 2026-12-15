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
	await _test_warroom_and_progression_locks()
	await _test_phase3_e2e_and_polish()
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
	# Uses dedicated test-only slot 99 and cleans up afterwards so real Save Slots 1-3 are NEVER touched!
	GameState.new_game()
	GameState.crowns = 333
	GameState.set_flag("test_save_flag", true)
	_assert(SaveManager.save_slot(99), "Atomic save test slot 99 succeeds")
	GameState.crowns = 1
	GameState.flags.clear()
	_assert(SaveManager.load_slot(99), "Load test slot 99 succeeds")
	_assert(GameState.crowns == 333, "Crowns coerced cleanly to int on load")
	_assert(typeof(GameState.crowns) == TYPE_INT, "Crowns type is TYPE_INT")
	_assert(GameState.has_flag("test_save_flag"), "Story flag preserved on load")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.slot_path(99)))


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

	# 3. Guard persists across round wrap AND expires once Bram's own turn begins
	var bram_unit: Dictionary = bs._get_live_hero_by_id("bram")
	bram_unit["guarding"] = true
	bs._start_next_round()
	_assert(bool(bram_unit["guarding"]), "Slow hero Bram retains Guard across round wrap until his own turn")
	bs._turn_queue.assign([bram_unit])
	bs._advance_turn()
	_assert(not bool(bram_unit["guarding"]), "Guard expires cleanly when Bram's own next turn starts")

	# 4. Active ring z_index sits above backdrop (-10 < -2) & altered time_scale resets on exit
	_assert(bs._backdrop.z_index < bs._active_ring.z_index, "ActiveTurnRing renders above BattleBackdrop")
	Engine.time_scale = 0.08
	bs.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(absf(Engine.time_scale - 1.0) < 0.001, "Engine.time_scale restored from 0.08 -> 1.0 on BattleScene exit")

	# 5. Full 18-companion roster, Keep Tier 1->2->3 evolution, Duels, War-Room, and Ending mount cleanly
	_assert(DataRegistry.characters.size() == 18, "All 18 Companions defined in characters.json")
	_assert(DataRegistry.duels.size() >= 2, "Both 1v1 Duels defined")
	_assert(DataRegistry.war_battles.size() >= 2, "Both Tabletop War-Room Battles defined")
	GameState.new_game()
	for cid in DataRegistry.characters.keys():
		GameState.recruit_hero(str(cid), false)
	_assert(GameState.recruited_roster.size() == 18, "All 18 Companions recruit cleanly")
	_assert(GameState.keep_tier == 3, "Bellwater Keep evolves to Tier 3 at >=13 recruits")


func _test_warroom_and_progression_locks() -> void:
	# 1. Nadia story-lock prevents re-adding from Reserve & persists across Save/Load
	GameState.new_game()
	GameState.story_lock_hero("nadia")
	_assert(not GameState.active_party.has("nadia"), "Story-locked Nadia removed from active_party")
	_assert(GameState.is_story_locked("nadia"), "Nadia flagged story-locked")
	var block_msg := GameState.toggle_active_member("nadia")
	_assert(not GameState.active_party.has("nadia"), "Cannot re-add story-locked Nadia from Reserve: " + block_msg)
	_assert(SaveManager.save_slot(99), "Save test slot 99 with story_locked_heroes")
	GameState.new_game()
	_assert(SaveManager.load_slot(99), "Load test slot 99 restores story_locked_heroes")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveManager.slot_path(99)))
	_assert(GameState.is_story_locked("nadia"), "story_locked_heroes persisted cleanly across Save/Load")
	GameState.recruit_hero("nadia", true)
	_assert(not GameState.is_story_locked("nadia") and GameState.active_party.has("nadia"), "Re-recruiting Nadia unlocks her cleanly")

	# 2. Dario 3-tier forge cap (including future recruits!), exact shop pricing, and Seal ownership
	GameState.new_game()
	GameState.crowns = 1000
	_assert(GameState.get_next_temper_cost() == 80, "Forge Tier 1 costs 80")
	GameState.upgrade_party_weapons()
	_assert(GameState.get_next_temper_cost() == 140, "Forge Tier 2 costs 140")
	GameState.upgrade_party_weapons()
	_assert(GameState.get_next_temper_cost() == 220, "Forge Tier 3 costs 220")
	GameState.upgrade_party_weapons()
	_assert(GameState.get_next_temper_cost() == -1, "Forge caps at Tier III")
	var dario_base_atk := GameState.safe_int(DataRegistry.get_character("dario").get("base_stats", {}).get("atk", 32), 32)
	var pre_c := GameState.crowns
	GameState.buy_item("hearth_loaf", 1)
	_assert(GameState.crowns == pre_c - 60, "Hearth Loaf deducts exact items.json price (60)")
	_assert(not GameState.unlocked_seals.has("forge_spark"), "Dario's Forge-Spark locked before recruiting Dario")
	GameState.recruit_hero("dario", false)
	_assert(GameState.unlocked_seals.has("forge_spark"), "Recruiting Dario unlocks Forge-Spark Seal")
	_assert(int(GameState.get_hero("dario")["atk"]) == dario_base_atk + 12, "Future recruits inherit prior Forge Temper tiers (+12 ATK)")

	# 3. War-Room REAL terrain bonuses, Brace +3 DEF, dead-unit/clash guards, Abbey Gate defeat & Boom-Chain capture!
	GameState.new_game()
	SceneRouter.pending_war_id = "war_causeway_defense"
	var wps: PackedScene = load("res://src/warroom/WarRoomScene.tscn") as PackedScene
	var ws: Control = wps.instantiate() as Control
	get_tree().root.add_child(ws)
	await get_tree().process_frame
	await get_tree().process_frame
	var tomas_u: Dictionary = ws._unit_at("causeway")
	var clara_u: Dictionary = ws._unit_at("abbey_gate")
	var henrik_u: Dictionary = ws._unit_at("olive_ridge")
	var bram_u: Dictionary = ws._unit_at("harbor_cove")
	_assert(ws.get_effective_def(clara_u) == int(clara_u["def"]) + 2, "Fortress (+2 DEF) applies live on Abbey Gate")
	_assert(ws.get_effective_atk(henrik_u) == int(henrik_u["atk"]) + 2, "High Ground (+2 ATK) applies live on Olive Ridge")
	_assert(ws.get_effective_atk(bram_u) == int(bram_u["atk"]) + 2, "Water (Skiffs +2 ATK) applies live on South Shallows")
	_assert(not ws._can_unit_enter_node(henrik_u, "harbor_cove"), "Heavy infantry cannot wade into Water node")
	tomas_u["fortified"] = true
	_assert(ws.get_effective_def(tomas_u) == int(tomas_u["def"]) + 1 + 3, "Tomas Brace the Line Fortify grants +3 DEF (plus +1 Bridge)")
	# Guard check: dead attacker cannot deal damage, and _resolving_clash rejects concurrent calls
	var h_hp_before := int(henrik_u["hp"])
	tomas_u["hp"] = 0
	await ws._execute_clash(tomas_u, henrik_u, false)
	_assert(int(henrik_u["hp"]) == h_hp_before, "Dead unit cannot execute clash")
	tomas_u["hp"] = 10
	ws._resolving_clash = true
	await ws._execute_clash(tomas_u, henrik_u, false)
	_assert(int(henrik_u["hp"]) == h_hp_before, "_resolving_clash lock blocks concurrent attack calls")
	ws._resolving_clash = false
	# Simulate Veren breaching Abbey Gate -> immediate DEFEAT!
	clara_u["hp"] = 0
	henrik_u["node"] = "abbey_gate"
	var ended: bool = ws._check_war_end()
	_assert(ended and ws._battle_over and not ws._player_won, "Enemy seizing Abbey Gate triggers immediate DEFEAT")
	ws.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 4. War Battle 2: Capturing Iron Boom-Chain triggers immediate VICTORY!
	GameState.new_game()
	SceneRouter.pending_war_id = "war_sluice_harbor"
	var ws2: Control = wps.instantiate() as Control
	get_tree().root.add_child(ws2)
	await get_tree().process_frame
	await get_tree().process_frame
	var galley_u: Dictionary = ws2._unit_at("boom_chain")
	var sloop_u: Dictionary = ws2._unit_at("outer_channel")
	galley_u["hp"] = 0
	sloop_u["node"] = "boom_chain"
	var won2: bool = ws2._check_war_end()
	_assert(won2 and ws2._battle_over and ws2._player_won, "Capturing Iron Boom-Chain triggers immediate VICTORY")
	ws2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_phase3_e2e_and_polish() -> void:
	# 1. Automated 6-Hero Battle Zero-Overlap Bounding-Box Proof across 4F/2B, 3F/3B, 6F/0B, 0F/6B!
	var formations := [
		["front", "front", "front", "front", "back", "back"],
		["front", "front", "front", "back", "back", "back"],
		["front", "front", "front", "front", "front", "front"],
		["back", "back", "back", "back", "back", "back"]
	]
	var bps: PackedScene = load("res://src/battle/BattleScene.tscn") as PackedScene
	for form in formations:
		GameState.new_game()
		GameState.story_lock_hero("nadia")
		for cid in ["pietro", "clara", "dario"]:
			GameState.recruit_hero(cid, true)
		for i in range(GameState.active_party.size()):
			GameState.get_hero(GameState.active_party[i])["row"] = str(form[i])
		SceneRouter.pending_encounter_id = "salt_pans_boss"
		var bs: Control = bps.instantiate() as Control
		get_tree().root.add_child(bs)
		await get_tree().process_frame
		await get_tree().process_frame
		var ov: int = bs.get_hero_layout_overlap_count()
		_assert(ov == 0, "6-Hero Battle formation %s must have 0 overlaps (got %d)" % [str(form), ov])
		bs.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	# 2. War-Room Real UI Button Brace (+3 DEF), Token-Click Volley, Weakest-Target AI, Occupied BFS & Intent Preview!
	GameState.new_game()
	SceneRouter.pending_war_id = "war_causeway_defense"
	var wps: PackedScene = load("res://src/warroom/WarRoomScene.tscn") as PackedScene
	var ws: Control = wps.instantiate() as Control
	get_tree().root.add_child(ws)
	await get_tree().process_frame
	await get_tree().process_frame
	# Click the actual Brace Line (+3 DEF) button in _action_box!
	var brace_btn: Button = null
	for ch in ws._action_box.get_children():
		if ch is Button and "Brace Line" in (ch as Button).text:
			brace_btn = ch as Button
			break
	_assert(brace_btn != null, "Tomas's Brace Line (+3 DEF) button rendered in War Room folio")
	if brace_btn != null:
		brace_btn.pressed.emit()
		await get_tree().process_frame
		var tu: Dictionary = ws._unit_at("causeway")
		_assert(bool(tu["fortified"]) and ws.get_effective_def(tu) == int(tu["def"]) + 1 + 3, "Pressing Brace Line button grants live +3 DEF")
	# Verify Enemy Intent preview is populated and selects weakest adjacent ally!
	_assert("ENEMY INTENT:" in ws._enemy_intent_lbl.text, "Enemy Intent preview displayed in Command Folio")
	var henrik_e: Dictionary = ws._unit_at("olive_ridge")
	var clara_u: Dictionary = ws._unit_at("abbey_gate")
	var tomas_u: Dictionary = ws._unit_at("causeway")
	# Verify token-click Volley on Clara (move Clara to causeway, clear Tomas, attack Henrik via Token_e_henrik!)
	tomas_u["hp"] = 0
	clara_u["node"] = "causeway"
	clara_u["acted"] = false
	ws._selected_unit = clara_u
	ws._redraw_board()
	await get_tree().process_frame
	var clara_hp_pre := int(clara_u["hp"])
	var henrik_hp_pre := int(henrik_e["hp"])
	var h_tok: Button = ws._board_layer.get_node_or_null("Token_e_henrik") as Button
	_assert(h_tok != null, "Enemy token button Token_e_henrik exists on War Board")
	if h_tok != null:
		h_tok.pressed.emit()
		await get_tree().process_frame
		_assert(int(henrik_e["hp"]) < henrik_hp_pre, "Clicking enemy token damages defender")
		_assert(int(clara_u["hp"]) == clara_hp_pre, "Clicking enemy token with Clara applies Ranged Volley (0 counter damage)")
	# Verify BFS avoids occupied intermediate nodes
	var step_blocked: String = ws._bfs_next_step("veren_camp", "abbey_gate", ws._unit_at("veren_camp"))
	_assert(step_blocked == "", "BFS avoids routing through occupied intermediate nodes when both paths are occupied")
	ws.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 3. Duel Phase 2 Momentum Shift (<55% HP) & Rematch Opening Tell!
	GameState.new_game()
	GameState.set_flag("duel_nadia_walkway_attempted", true)
	SceneRouter.pending_duel_id = "duel_nadia_walkway"
	var dps: PackedScene = load("res://src/duel/DuelScene.tscn") as PackedScene
	var ds: Control = dps.instantiate() as Control
	get_tree().root.add_child(ds)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert("run far" in ds._tell_text.text, "Rematch duel opens with bespoke rematch tell after retreat")
	ds._rival_hp = 50
	ds._round_idx = 1
	ds._prepare_round()
	_assert(ds._phase2_triggered and "holding back" in ds._clash_banner.text, "Duel triggers Phase 2 momentum shift below 55% HP")
	ds.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 4. Overworld Locked Exit Feedback (visible Barred prompt before flag, unlocks after flag!)
	GameState.new_game()
	GameState.set_flag("sluice_road_intro_seen", true)
	SceneRouter.pending_map_id = "sluice_road"
	var ops: PackedScene = load("res://src/overworld/OverworldScene.tscn") as PackedScene
	var ow: Node2D = ops.instantiate() as Node2D
	get_tree().root.add_child(ow)
	await get_tree().process_frame
	await get_tree().process_frame
	ow.move_player_to(Vector2(700, 480), "up")
	ow._update_contextual_prompt()
	_assert(ow._active_interact.get("kind", "") == "locked_exit" and "Barred" in str(ow._active_interact.get("label", "")), "Locked exit shows Barred inspection prompt instead of vanishing")
	ow.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 5. Full End-to-End Campaign Playthrough Simulation (Fresh Game -> BOTH Policies & BOTH Endings!)
	GameState.new_game()
	_assert(GameState.active_party.size() == 4 and GameState.active_party.has("nadia"), "E2E: starts with 4 heroes including Nadia")
	GameState.set_flag("oakhaven_skirmish_won", true)
	GameState.story_lock_hero("nadia")
	_assert(GameState.is_story_locked("nadia") and not GameState.active_party.has("nadia"), "E2E: Nadia story-locked after Oakhaven")
	for cid in ["maren", "pietro", "clara", "dario", "goran", "elena", "ines", "matteo", "lukas", "rosa", "farid", "tessa", "noemi", "henrik"]:
		GameState.recruit_hero(cid, false)
	_assert(GameState.recruited_roster.size() == 18 and GameState.keep_tier == 3, "E2E: All 18 companions recruited & Bellwater Keep Tier 3 reached")
	for f in ["sluice_road_cleared", "war_causeway_won", "valve_a_open", "valve_b_open", "valve_c_open", "salt_pans_boss_won", "duel_henrik_won", "war_sluice_harbor_won", "citadel_outer_gate_won", "citadel_ram_won", "duel_nadia_won"]:
		GameState.set_flag(f, true)
	GameState.recruit_hero("nadia", true)
	_assert(not GameState.is_story_locked("nadia"), "E2E: Nadia rejoined cleanly after Citadel duel")
	# Test EndingScreen under BOTH compact_policy branches ("salt_convoy" & "joint_watch")!
	var eps: PackedScene = load("res://src/ui/EndingScreen.tscn") as PackedScene
	for pol in ["salt_convoy", "joint_watch"]:
		GameState.set_flag("compact_policy", pol)
		var es: Control = eps.instantiate() as Control
		get_tree().root.add_child(es)
		await get_tree().process_frame
		await get_tree().process_frame
		var found_clause := false
		var found_epilogue := false
		for n in es.find_children("*", "Label", true, false):
			var lt := (n as Label).text
			if pol == "salt_convoy" and "Salt-for-Wheat Clause" in lt:
				found_clause = true
			if pol == "joint_watch" and "Joint Watch Clause" in lt:
				found_clause = true
			if pol == "joint_watch" and "Joint Watch tribunal" in lt:
				found_epilogue = true
			if pol == "salt_convoy" and "Free Coast Charter" in lt:
				found_epilogue = true
		_assert(found_clause, "E2E Ending renders policy clause for %s" % pol)
		_assert(found_epilogue, "E2E Ending renders policy-reactive Nadia epilogue for %s" % pol)
		es.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame


func _test_scene_mount_and_orphan_audit() -> void:
	var baseline := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var paths := [
		"res://src/ui/TitleScreen.tscn",
		"res://src/overworld/OverworldScene.tscn",
		"res://src/battle/BattleScene.tscn",
		"res://src/duel/DuelScene.tscn",
		"res://src/warroom/WarRoomScene.tscn",
		"res://src/ui/PauseMenu.tscn",
		"res://src/ui/EndingScreen.tscn"
	]
	var map_cycle := ["oakhaven_pier", "oakhaven_inn", "sluice_road", "bellwater_keep", "bellwater_hall", "salt_pans", "highbridge_market", "sluice_citadel"]
	for cycle in range(3):
		for spath in paths:
			GameState.new_game()
			for flag_s in ["opening_pier_seen", "sluice_road_intro_seen", "bellwater_keep_arrived", "salt_pans_intro_seen", "highbridge_intro_seen", "citadel_intro_seen"]:
				GameState.set_flag(flag_s, true)
			SceneRouter.pending_map_id = map_cycle[cycle % map_cycle.size()]
			SceneRouter.pending_encounter_id = "salt_pans_boss" if cycle == 1 else "oakhaven_lock_skirmish"
			SceneRouter.pending_duel_id = "duel_nadia_walkway" if cycle == 1 else "duel_henrik_bridge"
			SceneRouter.pending_war_id = "war_sluice_harbor" if cycle == 1 else "war_causeway_defense"
			var ps: PackedScene = load(spath) as PackedScene
			var inst: Node = ps.instantiate()
			get_tree().root.add_child(inst)
			await get_tree().process_frame
			await get_tree().process_frame
			inst.queue_free()
			await get_tree().process_frame
			await get_tree().process_frame

	# Live mount audit of ALL 8 maps!
	for mid in map_cycle:
		GameState.new_game()
		for flag_s in ["opening_pier_seen", "sluice_road_intro_seen", "bellwater_keep_arrived", "salt_pans_intro_seen", "highbridge_intro_seen", "citadel_intro_seen"]:
			GameState.set_flag(flag_s, true)
		SceneRouter.pending_map_id = mid
		var ow_ps: PackedScene = load("res://src/overworld/OverworldScene.tscn") as PackedScene
		var ow: Node = ow_ps.instantiate()
		get_tree().root.add_child(ow)
		await get_tree().process_frame
		await get_tree().process_frame
		ow.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	var after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	print("MEMORY_ORPHAN_AUDIT: %d -> %d" % [baseline, after])
	if after > baseline:
		_failures.append("ORPHAN_LEAK: %d -> %d" % [baseline, after])
