extends Control
## WarRoomScene — Illustrated Tabletop War-Room Battle on a Hand-Painted Parchment & Wood Map.
## Real terrain combat modifiers (Fortress, Bridge, High Ground, Water/Skiff), real movement rules,
## scenario objectives (Abbey Gate breach defeat / Iron Boom-Chain capture victory), objective-seeking
## BFS enemy AI, clash-in-progress input lock, and portrait clash banners.

var war_id: String = "war_causeway_defense"
var war_data: Dictionary = {}

var _map_tex: TextureRect
var _board_layer: Control
var _header_title: Label
var _turn_lbl: Label
var _objective_lbl: Label
var _selected_card_lbl: Label
var _terrain_info_lbl: Label
var _enemy_intent_lbl: Label
var _action_box: VBoxContainer
var _end_btn: Button
var _clash_overlay: Control
var _clash_left_p: TextureRect
var _clash_right_p: TextureRect
var _clash_text: Label
var _result_overlay: Control
var _result_title: Label
var _result_body: Label
var _result_btn: Button
var _discard_bin: Node

var _nodes: Dictionary = {}
var _units: Array[Dictionary] = []
var _selected_unit: Dictionary = {}
var _turn_num: int = 1
var _player_phase: bool = true
var _resolving_clash: bool = false
var _battle_over: bool = false
var _player_won: bool = false


func _ready() -> void:
	_discard_bin = Node.new()
	_discard_bin.name = "DiscardBin"
	add_child(_discard_bin)

	if SceneRouter.pending_war_id != "":
		war_id = SceneRouter.pending_war_id
	war_data = DataRegistry.get_war_battle(war_id)
	if war_data.is_empty():
		push_error("WarRoomScene: unknown war_id %s" % war_id)
		return

	_build_ui()
	_load_scenario()
	get_viewport().size_changed.connect(_redraw_board)
	_redraw_board()
	AudioManager.play_music("warroom_table", true)


func _build_ui() -> void:
	# 1. Full-Bleed Painted Vellum & Carved Cedar War-Room Campaign Map
	_map_tex = TextureRect.new()
	_map_tex.name = "WarRoomCampaignMap"
	_map_tex.texture = ThemeHelper.load_tex("res://assets/art/warroom/warroom_coastal_map.png")
	_map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_map_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_map_tex)

	# 2. Interactive Tabletop Token & Route Layer
	_board_layer = Control.new()
	_board_layer.name = "TabletopBoardLayer"
	_board_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_board_layer)

	# 3. Top Cedar War-Room Header Banner
	var top_p := PanelContainer.new()
	top_p.name = "WarHeaderBar"
	top_p.anchor_left = 0.02
	top_p.anchor_right = 0.98
	top_p.offset_top = 12
	top_p.offset_bottom = 66
	top_p.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(10))
	add_child(top_p)

	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 18)
	var tm := MarginContainer.new()
	tm.add_theme_constant_override("margin_left", 10)
	tm.add_theme_constant_override("margin_right", 14)
	top_p.add_child(tm)
	tm.add_child(thb)

	_header_title = Label.new()
	_header_title.text = str(war_data.get("title", "War Table")).to_upper()
	ThemeHelper.style_label(_header_title, 21, ThemeHelper.CREAM_TEXT, "display")
	thb.add_child(_header_title)

	_objective_lbl = Label.new()
	_objective_lbl.text = str(war_data.get("objective", ""))
	_objective_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objective_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_objective_lbl, 16, ThemeHelper.CREAM_MUTED, "italic")
	thb.add_child(_objective_lbl)

	_turn_lbl = Label.new()
	_turn_lbl.text = "TURN 1 · BELLWATER PHASE"
	ThemeHelper.style_label(_turn_lbl, 16, ThemeHelper.BRASS_GOLD, "display")
	thb.add_child(_turn_lbl)

	# 4. Right Parchment Tactical Command Folio
	var side_p := PanelContainer.new()
	side_p.name = "WarCommandFolio"
	side_p.anchor_left = 1.0
	side_p.anchor_right = 1.0
	side_p.anchor_top = 0.0
	side_p.anchor_bottom = 1.0
	side_p.offset_left = -318
	side_p.offset_right = -16
	side_p.offset_top = 78
	side_p.offset_bottom = -18
	side_p.clip_contents = true
	side_p.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(14, 18))
	add_child(side_p)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 10)
	side_p.add_child(svb)

	var sh := Label.new()
	sh.text = "COMMAND FOLIO"
	ThemeHelper.style_label(sh, 19, ThemeHelper.TERRACOTTA, "display")
	svb.add_child(sh)

	_selected_card_lbl = Label.new()
	_selected_card_lbl.text = "Select a carved teal Bellwater regiment on the map to issue orders."
	_selected_card_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(_selected_card_lbl, 16, ThemeHelper.INK_DARK, "semibold")
	svb.add_child(_selected_card_lbl)

	_terrain_info_lbl = Label.new()
	_terrain_info_lbl.text = ""
	_terrain_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(_terrain_info_lbl, 15, ThemeHelper.AEGEAN_TEAL, "italic")
	svb.add_child(_terrain_info_lbl)

	_action_box = VBoxContainer.new()
	_action_box.name = "WarActions"
	_action_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_action_box.add_theme_constant_override("separation", 8)
	svb.add_child(_action_box)

	var rules_lbl := Label.new()
	rules_lbl.text = "Terrain bonuses apply live in every clash. Skiffs rule Water; Infantry hold Bridges & Forts."
	rules_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(rules_lbl, 13, ThemeHelper.INK_MUTED, "italic")
	svb.add_child(rules_lbl)

	_enemy_intent_lbl = Label.new()
	_enemy_intent_lbl.name = "EnemyIntentPreview"
	_enemy_intent_lbl.text = ""
	_enemy_intent_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(_enemy_intent_lbl, 13, ThemeHelper.TERRACOTTA, "semibold")
	svb.add_child(_enemy_intent_lbl)

	_end_btn = Button.new()
	_end_btn.name = "BtnEndPhase"
	_end_btn.text = "End Bellwater Phase"
	_end_btn.custom_minimum_size = Vector2(0, 42)
	ThemeHelper.style_button(_end_btn, 18, true)
	_end_btn.pressed.connect(_end_player_phase)
	svb.add_child(_end_btn)

	# 5. Bold Illustrated Clash Banner Overlay
	_clash_overlay = Control.new()
	_clash_overlay.name = "WarClashBanner"
	_clash_overlay.visible = false
	_clash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_clash_overlay)
	var cdim := ColorRect.new()
	cdim.color = Color(0.10, 0.07, 0.05, 0.48)
	cdim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_clash_overlay.add_child(cdim)
	var cband := PanelContainer.new()
	cband.anchor_left = 0.08
	cband.anchor_right = 0.92
	cband.anchor_top = 0.28
	cband.anchor_bottom = 0.64
	cband.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(16, 20))
	_clash_overlay.add_child(cband)
	var chb := HBoxContainer.new()
	chb.add_theme_constant_override("separation", 18)
	cband.add_child(chb)
	_clash_left_p = TextureRect.new()
	_clash_left_p.custom_minimum_size = Vector2(180, 180)
	_clash_left_p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_clash_left_p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chb.add_child(_clash_left_p)
	_clash_text = Label.new()
	_clash_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clash_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clash_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_clash_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(_clash_text, 22, ThemeHelper.INK_DARK, "display")
	chb.add_child(_clash_text)
	_clash_right_p = TextureRect.new()
	_clash_right_p.custom_minimum_size = Vector2(180, 180)
	_clash_right_p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_clash_right_p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_clash_right_p.flip_h = true
	chb.add_child(_clash_right_p)

	# 6. Victory / Defeat Overlay
	_result_overlay = Control.new()
	_result_overlay.visible = false
	_result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_result_overlay)
	var rdim := ColorRect.new()
	rdim.color = Color(0.10, 0.07, 0.05, 0.58)
	rdim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(rdim)
	var rcc := CenterContainer.new()
	rcc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(rcc)
	var rpan := PanelContainer.new()
	rpan.custom_minimum_size = Vector2(540, 270)
	rpan.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(20, 24))
	rcc.add_child(rpan)
	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 16)
	rpan.add_child(rvb)
	_result_title = Label.new()
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_result_title, 34, ThemeHelper.INK_DARK, "display")
	rvb.add_child(_result_title)
	_result_body = Label.new()
	_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(_result_body, 19, ThemeHelper.INK_DARK, "body")
	rvb.add_child(_result_body)
	_result_btn = Button.new()
	_result_btn.text = "Continue Campaign"
	_result_btn.custom_minimum_size = Vector2(220, 44)
	_result_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ThemeHelper.style_button(_result_btn, 19, true)
	_result_btn.pressed.connect(_on_finish_war)
	rvb.add_child(_result_btn)


func _load_scenario() -> void:
	_nodes.clear()
	_units.clear()
	_turn_num = 1
	_player_phase = true
	_resolving_clash = false
	_battle_over = false
	_player_won = false
	for nd in war_data.get("nodes", []):
		_nodes[str(nd["id"])] = nd
	for u in war_data.get("units", []):
		var copy: Dictionary = u.duplicate(true)
		# Respect recruitment state so unrecruited allies never appear out of thin air!
		var req_rec := str(copy.get("require_recruited", ""))
		if req_rec != "" and not GameState.is_recruited(req_rec):
			copy["leader"] = str(copy.get("fallback_leader", "Bellwater Captain"))
			copy["portrait"] = str(copy.get("fallback_portrait", "bram_determined"))
		copy["acted"] = false
		copy["fortified"] = false
		_units.append(copy)
	for u in _units:
		if str(u["faction"]) == "ally":
			_selected_unit = u
			break


func _node_screen_pos(nd: Dictionary) -> Vector2:
	var vp := get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(1280, 720)
	var map_w := vp.x - 336.0
	var map_h := vp.y - 84.0
	var uv: Array = nd.get("uv", [0.5, 0.5])
	return Vector2(26.0 + float(uv[0]) * map_w, 74.0 + float(uv[1]) * map_h)


func _unit_at(node_id: String) -> Dictionary:
	for u in _units:
		if int(u["hp"]) > 0 and str(u["node"]) == node_id:
			return u
	return {}


func _can_unit_enter_node(u: Dictionary, node_id: String) -> bool:
	var nd: Dictionary = _nodes.get(node_id, {})
	if nd.is_empty():
		return false
	var utype := str(u.get("unit_type", "infantry"))
	var is_water := GameState.is_truthy(nd.get("is_water", false))
	if utype == "infantry" and is_water:
		return false
	if utype == "skiff" and not is_water:
		# Skiffs can land on piers/flats/bridges touching water, not inland Highbridge Road or Olive Ridge
		var nid := str(nd.get("id", ""))
		if nid == "olive_ridge" or nid == "veren_camp" or nid == "north_road" or nid == "lock_bastion":
			return false
	return true


func get_effective_atk(u: Dictionary) -> int:
	var base := int(u.get("atk", 4))
	var nd: Dictionary = _nodes.get(str(u.get("node", "")), {})
	var bonus := GameState.safe_int(nd.get("atk_bonus", 0), 0)
	if str(u.get("unit_type", "")) == "skiff" and GameState.is_truthy(nd.get("is_water", false)):
		bonus += GameState.safe_int(nd.get("skiff_atk", 0), 0)
	return base + bonus


func get_effective_def(u: Dictionary) -> int:
	var base := int(u.get("def", 2))
	var nd: Dictionary = _nodes.get(str(u.get("node", "")), {})
	var bonus := GameState.safe_int(nd.get("def_bonus", 0), 0)
	if str(u.get("unit_type", "")) == "skiff" and GameState.is_truthy(nd.get("is_water", false)):
		bonus += GameState.safe_int(nd.get("skiff_def", 0), 0)
	if bool(u.get("fortified", false)):
		var ord := str(u.get("order_name", ""))
		bonus += 3 if (ord == "Brace the Line" or ord == "Shield Wall") else 2
	return base + bonus


func _redraw_board() -> void:
	ThemeHelper.safe_clear_children(_board_layer, _discard_bin)
	_turn_lbl.text = "TURN %d · %s" % [_turn_num, "BELLWATER PHASE" if _player_phase else "VEREN ADVANCE"]
	_end_btn.disabled = (not _player_phase) or _resolving_clash or _battle_over

	if not _selected_unit.is_empty() and int(_selected_unit.get("hp", 0)) <= 0:
		_selected_unit = {}

	var reachable: Array[String] = []
	if not _selected_unit.is_empty() and int(_selected_unit["hp"]) > 0 and not bool(_selected_unit["acted"]) and _player_phase and not _resolving_clash:
		var cur_nd: Dictionary = _nodes.get(str(_selected_unit["node"]), {})
		for nb in cur_nd.get("neighbors", []):
			var nbs := str(nb)
			var occ := _unit_at(nbs)
			if not occ.is_empty() and str(occ["faction"]) == "enemy":
				reachable.append(nbs)
			elif occ.is_empty() and _can_unit_enter_node(_selected_unit, nbs):
				reachable.append(nbs)

	# Draw carved tactical route links between neighboring regions (+ golden arrow ticks on reachable routes)
	var drawn_pairs := {}
	for nid in _nodes.keys():
		var nd: Dictionary = _nodes[nid]
		var p1 := _node_screen_pos(nd)
		for nb in nd.get("neighbors", []):
			var nbs := str(nb)
			var key := "%s|%s" % [nid, nbs] if nid < nbs else "%s|%s" % [nbs, nid]
			if drawn_pairs.has(key) or not _nodes.has(nbs):
				continue
			drawn_pairs[key] = true
			var p2 := _node_screen_pos(_nodes[nbs])
			var line := Line2D.new()
			line.add_point(p1)
			line.add_point(p2)
			var is_hl: bool = (not _selected_unit.is_empty()) and (
				(str(_selected_unit["node"]) == nid and reachable.has(nbs)) or
				(str(_selected_unit["node"]) == nbs and reachable.has(nid))
			)
			line.width = 5.0 if is_hl else 3.0
			line.default_color = Color(0.86, 0.62, 0.20, 0.94) if is_hl else Color(0.30, 0.20, 0.12, 0.58)
			_board_layer.add_child(line)

	# Draw Compact Region Medallions + Carved Wooden Crest Tokens (lets painted map breathe!)
	var defeat_nd := str(war_data.get("defeat_node", ""))
	var capture_nd := str(war_data.get("capture_node", ""))
	for nid in _nodes.keys():
		var nd: Dictionary = _nodes[nid]
		var pos := _node_screen_pos(nd)
		var is_reach := reachable.has(nid)
		var occ := _unit_at(nid)

		var reg_p := PanelContainer.new()
		reg_p.name = "Region_" + nid
		reg_p.position = pos - Vector2(64, 20)
		reg_p.custom_minimum_size = Vector2(128, 40)
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(0.96, 0.90, 0.72, 0.90) if is_reach else Color(0.93, 0.88, 0.78, 0.82)
		if nid == defeat_nd:
			rsb.border_color = ThemeHelper.AEGEAN_TEAL
		elif nid == capture_nd:
			rsb.border_color = ThemeHelper.TERRACOTTA
		else:
			rsb.border_color = Color(0.82, 0.56, 0.16, 1.0) if is_reach else ThemeHelper.BORDER_WOOD
		rsb.set_border_width_all(3 if (is_reach or nid == defeat_nd or nid == capture_nd) else 2)
		rsb.set_corner_radius_all(8)
		rsb.set_content_margin_all(4)
		reg_p.add_theme_stylebox_override("panel", rsb)
		_board_layer.add_child(reg_p)

		var rvb := VBoxContainer.new()
		rvb.add_theme_constant_override("separation", 0)
		reg_p.add_child(rvb)
		var rlbl := Label.new()
		var tag := " [DEFEND]" if nid == defeat_nd else (" [GOAL]" if nid == capture_nd else "")
		rlbl.text = str(nd["name"]) + tag
		rlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ThemeHelper.style_label(rlbl, 13, ThemeHelper.INK_DARK, "bold")
		rvb.add_child(rlbl)
		var tlbl := Label.new()
		tlbl.text = str(nd.get("terrain", ""))
		tlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ThemeHelper.style_label(tlbl, 11, ThemeHelper.INK_MUTED, "italic")
		rvb.add_child(tlbl)

		if not occ.is_empty():
			var is_ally := str(occ["faction"]) == "ally"
			var is_sel := (not _selected_unit.is_empty()) and str(_selected_unit["id"]) == str(occ["id"])
			var tok := Button.new()
			tok.name = "Token_" + str(occ["id"])
			tok.position = pos - Vector2(68, 76)
			tok.custom_minimum_size = Vector2(136, 52)
			var tsb := StyleBoxFlat.new()
			if is_ally:
				tsb.bg_color = Color(0.14, 0.42, 0.46, 0.95) if not bool(occ["acted"]) else Color(0.24, 0.34, 0.36, 0.88)
			else:
				tsb.bg_color = Color(0.56, 0.22, 0.18, 0.95)
			tsb.border_color = Color(0.95, 0.78, 0.36, 1.0) if is_sel else Color(0.24, 0.16, 0.10, 1.0)
			tsb.set_border_width_all(4 if is_sel else 2)
			tsb.set_corner_radius_all(10)
			tsb.set_content_margin_all(5)
			tok.add_theme_stylebox_override("normal", tsb)
			tok.add_theme_stylebox_override("hover", tsb)
			tok.add_theme_stylebox_override("focus", tsb)
			tok.add_theme_stylebox_override("pressed", tsb)
			tok.add_theme_color_override("font_color", ThemeHelper.CREAM_TEXT)
			tok.add_theme_font_override("font", ThemeHelper.font_body_bold)
			tok.add_theme_font_size_override("font_size", 13)
			tok.text = "%s\n%s · %d/%d" % [str(occ["name"]), str(occ["leader"]), int(occ["hp"]), int(occ["max_hp"])]
			tok.pressed.connect(func():
				if _resolving_clash or not _player_phase or _battle_over:
					return
				AudioManager.play_sfx("wood_token")
				if is_ally and int(occ["hp"]) > 0:
					_selected_unit = occ
					_redraw_board()
				elif (not is_ally) and is_reach and not _selected_unit.is_empty() and int(_selected_unit["hp"]) > 0 and not bool(_selected_unit["acted"]):
					var tok_volley := str(_selected_unit.get("order_name", "")) == "Ranged Volley"
					_execute_clash(_selected_unit, occ, tok_volley)
			)
			_board_layer.add_child(tok)

	_refresh_folio()
	_update_enemy_intent_preview()


func _bfs_next_step_and_dist(start_id: String, goal_id: String, u: Dictionary) -> Dictionary:
	if start_id == goal_id or not _nodes.has(goal_id):
		return {"step": "", "dist": 999}
	var queue: Array = [[start_id, "", 0]]
	var visited := {start_id: true}
	while not queue.is_empty():
		var cur: Array = queue.pop_front()
		var cid: String = str(cur[0])
		var first_step: String = str(cur[1])
		var dist: int = int(cur[2])
		var nd: Dictionary = _nodes.get(cid, {})
		for nb in nd.get("neighbors", []):
			var nbs := str(nb)
			if visited.has(nbs) or not _nodes.has(nbs):
				continue
			if not _can_unit_enter_node(u, nbs):
				continue
			if nbs != goal_id and not _unit_at(nbs).is_empty():
				continue
			var step_id := nbs if first_step == "" else first_step
			if nbs == goal_id:
				return {"step": step_id, "dist": dist + 1}
			visited[nbs] = true
			queue.append([nbs, step_id, dist + 1])
	return {"step": "", "dist": 999}


func _compute_enemy_intent(u: Dictionary) -> Dictionary:
	## Shared AI planner used by BOTH the live Enemy Intent Preview and _end_player_phase().
	var goal_node := str(war_data.get("defeat_node", ""))
	var nd: Dictionary = _nodes.get(str(u["node"]), {})
	# 1. Seize empty defeat_node immediately if adjacent
	if goal_node != "" and (nd.get("neighbors", []) as Array).has(goal_node) and _unit_at(goal_node).is_empty() and _can_unit_enter_node(u, goal_node):
		return {"action": "seize", "node": goal_node, "desc": "Seize %s!" % str(_nodes[goal_node]["name"])}
	# 2. Attack adjacent ally: prioritize goal defender, then weakest HP ally!
	var best_target: Dictionary = {}
	for nb in nd.get("neighbors", []):
		var occ := _unit_at(str(nb))
		if not occ.is_empty() and str(occ["faction"]) == "ally" and int(occ["hp"]) > 0:
			if best_target.is_empty():
				best_target = occ
			else:
				var cur_on_goal := str(nb) == goal_node
				var best_on_goal := str(best_target["node"]) == goal_node
				if cur_on_goal and not best_on_goal:
					best_target = occ
				elif cur_on_goal == best_on_goal and int(occ["hp"]) < int(best_target["hp"]):
					best_target = occ
	if not best_target.is_empty():
		return {"action": "attack", "target": best_target, "desc": "Strike %s (HP %d)" % [str(best_target["name"]), int(best_target["hp"])]}
	# 3. March along unblocked BFS toward goal_node
	if goal_node != "":
		var nxt := _bfs_next_step(str(u["node"]), goal_node, u)
		if nxt != "" and _unit_at(nxt).is_empty():
			return {"action": "move", "node": nxt, "desc": "Advance -> %s" % str(_nodes[nxt]["name"])}
	# 4. Fallback when goal route is blocked: advance toward the genuinely NEAREST reachable ally, else Fortify!
	var best_step := ""
	var best_dist := 999
	for ally in _units:
		if str(ally["faction"]) == "ally" and int(ally["hp"]) > 0:
			var res := _bfs_next_step_and_dist(str(u["node"]), str(ally["node"]), u)
			var st := str(res["step"])
			var d := int(res["dist"])
			if st != "" and _unit_at(st).is_empty() and d < best_dist:
				best_dist = d
				best_step = st
	if best_step != "":
		return {"action": "move", "node": best_step, "desc": "Flank -> %s" % str(_nodes[best_step]["name"])}
	return {"action": "fortify", "desc": "Fortify (+2 DEF)"}


func _update_enemy_intent_preview() -> void:
	if _enemy_intent_lbl == null:
		return
	var lines: Array[String] = []
	for u in _units:
		if str(u["faction"]) != "enemy" or int(u["hp"]) <= 0:
			continue
		var plan := _compute_enemy_intent(u)
		lines.append("• %s: %s" % [str(u["name"]), str(plan["desc"])])
	if lines.is_empty():
		_enemy_intent_lbl.text = ""
	else:
		_enemy_intent_lbl.text = "ENEMY INTENT:\n" + "\n".join(lines)


func _refresh_folio() -> void:
	ThemeHelper.safe_clear_children(_action_box, _discard_bin)
	if _selected_unit.is_empty() or int(_selected_unit["hp"]) <= 0:
		_selected_card_lbl.text = "Select a carved Bellwater token on the map to issue orders."
		_terrain_info_lbl.text = ""
		return

	var nd: Dictionary = _nodes.get(str(_selected_unit["node"]), {})
	var eff_atk := get_effective_atk(_selected_unit)
	var eff_def := get_effective_def(_selected_unit)
	_selected_card_lbl.text = "%s (%s)\nPosition: %s\nStrength: %d/%d  |  ATK %d  DEF %d%s" % [
		str(_selected_unit["name"]),
		str(_selected_unit["leader"]),
		str(nd.get("name", "")),
		int(_selected_unit["hp"]),
		int(_selected_unit["max_hp"]),
		eff_atk,
		eff_def,
		"\n(Orders Completed)" if bool(_selected_unit["acted"]) else ""
	]
	var ord_n := str(_selected_unit.get("order_name", ""))
	var ord_d := str(_selected_unit.get("order_desc", ""))
	_terrain_info_lbl.text = "Terrain: %s\nUnit Trait — %s: %s" % [
		str(nd.get("terrain", "Open")), ord_n, ord_d
	] if ord_n != "" else "Terrain: %s" % str(nd.get("terrain", "Open"))

	if bool(_selected_unit["acted"]) or not _player_phase or _resolving_clash or _battle_over:
		return

	var is_volley := str(_selected_unit.get("order_name", "")) == "Ranged Volley"
	for nb in nd.get("neighbors", []):
		var nbs := str(nb)
		if not _nodes.has(nbs):
			continue
		var occ := _unit_at(nbs)
		if not occ.is_empty() and str(occ["faction"]) != "enemy":
			continue
		var nb_name := str(_nodes[nbs]["name"])
		if occ.is_empty():
			if not _can_unit_enter_node(_selected_unit, nbs):
				continue
			var b := Button.new()
			b.custom_minimum_size = Vector2(246, 36)
			b.clip_text = true
			b.text = "Move -> %s" % nb_name
			ThemeHelper.style_button(b, 15, false)
			b.pressed.connect(func():
				if _resolving_clash or not _player_phase or _battle_over or bool(_selected_unit["acted"]):
					return
				AudioManager.play_sfx("wood_token")
				_selected_unit["node"] = nbs
				_selected_unit["acted"] = true
				_redraw_board()
				_check_war_end()
			)
			_action_box.add_child(b)
		elif str(occ["faction"]) == "enemy":
			var b := Button.new()
			b.custom_minimum_size = Vector2(246, 36)
			b.clip_text = true
			b.text = ("Volley -> %s" if is_volley else "Attack %s") % nb_name
			ThemeHelper.style_button(b, 15, true)
			b.pressed.connect(func():
				if _resolving_clash or not _player_phase or _battle_over or bool(_selected_unit["acted"]):
					return
				_execute_clash(_selected_unit, occ, is_volley)
			)
			_action_box.add_child(b)

	var fort_b := Button.new()
	var is_brace := str(_selected_unit.get("order_name", "")) == "Brace the Line" or str(_selected_unit.get("order_name", "")) == "Shield Wall"
	fort_b.text = "Brace Line (+3 DEF)" if is_brace else "Fortify (+2 DEF)"
	fort_b.custom_minimum_size = Vector2(246, 36)
	fort_b.clip_text = true
	ThemeHelper.style_button(fort_b, 15, false)
	fort_b.pressed.connect(func():
		if _resolving_clash or not _player_phase or _battle_over or bool(_selected_unit["acted"]):
			return
		AudioManager.play_sfx("wood_token")
		_selected_unit["fortified"] = true
		_selected_unit["acted"] = true
		_redraw_board()
	)
	_action_box.add_child(fort_b)


func _execute_clash(attacker: Dictionary, defender: Dictionary, ranged_volley: bool = false) -> void:
	if _resolving_clash or _battle_over:
		return
	if int(attacker.get("hp", 0)) <= 0 or int(defender.get("hp", 0)) <= 0:
		return
	if bool(attacker.get("acted", false)) and str(attacker.get("faction", "")) == "ally":
		return
	_resolving_clash = true
	attacker["acted"] = true
	_end_btn.disabled = true
	for ch in _action_box.get_children():
		if ch is Button:
			(ch as Button).disabled = true

	var atk_eff := get_effective_atk(attacker) + (1 if ranged_volley else 0)
	var def_eff := get_effective_def(defender)
	var atk_def_eff := get_effective_def(attacker)
	var def_atk_eff := get_effective_atk(defender)

	var dmg_to_def := maxi(2, atk_eff + randi_range(1, 2) - def_eff + 2)
	var dmg_to_atk := 0 if ranged_volley else maxi(1, def_atk_eff - atk_def_eff + 1)

	defender["hp"] = maxi(0, int(defender["hp"]) - dmg_to_def)
	attacker["hp"] = maxi(0, int(attacker["hp"]) - dmg_to_atk)
	if int(defender["hp"]) <= 0 and not ranged_volley and _can_unit_enter_node(attacker, str(defender["node"])):
		attacker["node"] = str(defender["node"])

	AudioManager.play_sfx("hit_heavy")
	_clash_left_p.texture = ThemeHelper.load_tex("res://assets/art/portraits/%s.png" % str(attacker.get("portrait", "tomas_determined")))
	_clash_right_p.texture = ThemeHelper.load_tex("res://assets/art/portraits/%s.png" % str(defender.get("portrait", "henrik_stern")))
	var counter_str := "No counter (Volley)" if ranged_volley else "-%d counter" % dmg_to_atk
	_clash_text.text = "%s (ATK %d) vs %s (DEF %d)\n-%d to %s   |   %s" % [
		str(attacker["name"]), atk_eff, str(defender["name"]), def_eff,
		dmg_to_def, str(defender["name"]), counter_str
	]
	_clash_overlay.visible = true
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(1.10).timeout
	_clash_overlay.visible = false
	_resolving_clash = false
	_redraw_board()
	_check_war_end()


func _bfs_next_step(start_id: String, goal_id: String, u: Dictionary) -> String:
	if start_id == goal_id or not _nodes.has(goal_id):
		return ""
	var queue: Array = [[start_id, ""]]
	var visited := {start_id: true}
	while not queue.is_empty():
		var cur: Array = queue.pop_front()
		var cid: String = str(cur[0])
		var first_step: String = str(cur[1])
		var nd: Dictionary = _nodes.get(cid, {})
		for nb in nd.get("neighbors", []):
			var nbs := str(nb)
			if visited.has(nbs) or not _nodes.has(nbs):
				continue
			if not _can_unit_enter_node(u, nbs):
				continue
			# Avoid routing through nodes already blocked by another unit (except the final goal)
			if nbs != goal_id and not _unit_at(nbs).is_empty():
				continue
			var step_id := nbs if first_step == "" else first_step
			if nbs == goal_id:
				return step_id
			visited[nbs] = true
			queue.append([nbs, step_id])
	return ""


func _end_player_phase() -> void:
	if not _player_phase or _resolving_clash or _battle_over:
		return
	_player_phase = false
	# Clear prior enemy fortifications at the START of the enemy phase (so Fortify persists through the player's turn!)
	for u in _units:
		if str(u["faction"]) == "enemy":
			u["fortified"] = false
	_redraw_board()

	for u in _units:
		if str(u["faction"]) != "enemy" or int(u["hp"]) <= 0:
			continue
		var plan := _compute_enemy_intent(u)
		var act := str(plan.get("action", ""))
		if act == "seize" or act == "move":
			var dest := str(plan.get("node", ""))
			if dest != "" and _unit_at(dest).is_empty():
				u["node"] = dest
				AudioManager.play_sfx("wood_token")
				_redraw_board()
				if DisplayServer.get_name() != "headless":
					await get_tree().create_timer(0.26).timeout
		elif act == "attack":
			var tgt: Dictionary = plan.get("target", {})
			if not tgt.is_empty() and int(tgt.get("hp", 0)) > 0:
				await _execute_clash(u, tgt, false)
		elif act == "fortify":
			u["fortified"] = true
			AudioManager.play_sfx("wood_token")
			_redraw_board()
			if DisplayServer.get_name() != "headless":
				await get_tree().create_timer(0.24).timeout
		if _check_war_end():
			return

	_turn_num += 1
	_player_phase = true
	for u in _units:
		if int(u["hp"]) > 0 and str(u["faction"]) == "ally":
			u["acted"] = false
			u["fortified"] = false
	_redraw_board()


func _check_war_end() -> bool:
	if _battle_over:
		return true
	var defeat_nd := str(war_data.get("defeat_node", ""))
	if defeat_nd != "":
		var occ_d := _unit_at(defeat_nd)
		if not occ_d.is_empty() and str(occ_d["faction"]) == "enemy":
			_show_war_result(false, "LINE BREACHED", "%s broke through %s! Rally the harbor regiments and hold the gate." % [str(occ_d["name"]), str(_nodes[defeat_nd]["name"])])
			return true

	var capture_nd := str(war_data.get("capture_node", ""))
	if capture_nd != "":
		var occ_c := _unit_at(capture_nd)
		if not occ_c.is_empty() and str(occ_c["faction"]) == "ally":
			_show_war_result(true, "BLOCKADE BROKEN", str(war_data.get("victory_text", "Bellwater seized the objective and opened the harbor!")))
			return true

	var any_enemy := false
	var any_ally := false
	for u in _units:
		if int(u["hp"]) > 0:
			if str(u["faction"]) == "enemy":
				any_enemy = true
			else:
				any_ally = true
	if not any_enemy:
		_show_war_result(true, "COASTAL LINE HELD", str(war_data.get("victory_text", "Veren's regiments broke formation and withdrew along the canal.")))
		return true
	if not any_ally:
		_show_war_result(false, "LINE OVERRUN", "Bellwater's regiments were forced back to the abbey. Re-plan the campaign.")
		return true
	return false


func _show_war_result(won: bool, title_txt: String, body_txt: String) -> void:
	_battle_over = true
	_player_won = won
	if won:
		var vflag := str(war_data.get("victory_flag", ""))
		if vflag != "":
			GameState.set_flag(vflag, true)
		AudioManager.play_sfx("victory_chime")
		_result_btn.text = "Continue Campaign"
	else:
		AudioManager.play_sfx("ui_cancel")
		_result_btn.text = "Retry Battle"
	_result_title.text = title_txt
	_result_body.text = body_txt
	_result_overlay.visible = true
	_result_btn.grab_focus()


func _on_finish_war() -> void:
	AudioManager.play_sfx("ui_confirm")
	if _player_won:
		SceneRouter.go_to_overworld(str(war_data.get("return_map", "bellwater_keep")), "default", str(war_data.get("post_dialogue", "")))
	else:
		SceneRouter.go_to_warroom(war_id)
