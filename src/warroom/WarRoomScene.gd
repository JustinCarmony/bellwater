extends Control
## WarRoomScene — Illustrated Tabletop War-Room Battle on a Hand-Painted Parchment & Wood Map.
## Carved wooden crest tokens, glowing movement zones, directional flanking arrows, terrain bonuses,
## commander Pair-Orders, and bold portrait clash banners — ZERO ASCII/Unicode grid slop!

var war_id: String = "war_causeway_defense"
var war_data: Dictionary = {}

var _map_tex: TextureRect
var _board_layer: Control
var _header_title: Label
var _turn_lbl: Label
var _objective_lbl: Label
var _selected_card_lbl: Label
var _action_box: VBoxContainer
var _clash_overlay: Control
var _clash_left_p: TextureRect
var _clash_right_p: TextureRect
var _clash_text: Label
var _result_overlay: Control
var _result_title: Label
var _result_body: Label
var _discard_bin: Node

var _nodes: Dictionary = {}     # node_id -> {id, name, pos_uv, terrain, neighbors}
var _units: Array[Dictionary] = []
var _selected_unit: Dictionary = {}
var _turn_num: int = 1
var _player_phase: bool = true
var _battle_over: bool = false


func _ready() -> void:
	_discard_bin = Node.new()
	_discard_bin.name = "DiscardBin"
	add_child(_discard_bin)

	if SceneRouter.pending_war_id != "":
		war_id = SceneRouter.pending_war_id
	war_data = DataRegistry.get_war_battle(war_id)
	if war_data.is_empty():
		war_data = _fallback_war()

	_build_ui()
	_load_scenario()
	get_viewport().size_changed.connect(_redraw_board)
	_redraw_board()

	AudioManager.play_music("warroom_table", true)


func _fallback_war() -> Dictionary:
	return {
		"id": "war_causeway_defense",
		"title": "Defense of the Bellwater Causeway",
		"objective": "Hold Bellwater Causeway or rout Veren's Vanguard.",
		"victory_flag": "war_causeway_won",
		"return_map": "bellwater_keep",
		"post_dialogue": "after_war_causeway",
		"nodes": [
			{"id": "abbey_gate", "name": "Abbey Gate", "uv": [0.22, 0.62], "terrain": "Fortress (+2 DEF)", "neighbors": ["causeway", "harbor_cove"]},
			{"id": "causeway", "name": "Stone Causeway", "uv": [0.43, 0.56], "terrain": "Bridge (+1 DEF)", "neighbors": ["abbey_gate", "olive_ridge", "salt_flats"]},
			{"id": "harbor_cove", "name": "South Shallows", "uv": [0.36, 0.78], "terrain": "Water (Skiffs +2)", "neighbors": ["abbey_gate", "salt_flats"]},
			{"id": "olive_ridge", "name": "Olive Ridge", "uv": [0.58, 0.34], "terrain": "High Ground (+2 ATK)", "neighbors": ["causeway", "veren_camp"]},
			{"id": "salt_flats", "name": "Tidal Flats", "uv": [0.64, 0.68], "terrain": "Open Brine", "neighbors": ["causeway", "harbor_cove", "veren_camp"]},
			{"id": "veren_camp", "name": "Sluice Outpost", "uv": [0.80, 0.48], "terrain": "Palisade (+1 DEF)", "neighbors": ["olive_ridge", "salt_flats"]}
		],
		"units": [
			{"id": "u_tomas", "name": "Oakhaven Levy", "leader": "Tomas", "portrait": "tomas_determined", "faction": "ally", "node": "causeway", "hp": 10, "max_hp": 10, "atk": 4, "def": 3, "order": "Hold Fast (+2 DEF)"},
			{"id": "u_clara", "name": "Bellwater Crossbows", "leader": "Clara", "portrait": "clara_determined", "faction": "ally", "node": "abbey_gate", "hp": 8, "max_hp": 8, "atk": 5, "def": 2, "order": "Volley Fire"},
			{"id": "u_bram", "name": "Harbor Skiffs", "leader": "Bram", "portrait": "bram_stern", "faction": "ally", "node": "harbor_cove", "hp": 9, "max_hp": 9, "atk": 4, "def": 2, "order": "Flank Tide"},
			{"id": "e_henrik", "name": "Veren Toll-Guard", "leader": "Henrik", "portrait": "henrik_stern", "faction": "enemy", "node": "olive_ridge", "hp": 10, "max_hp": 10, "atk": 4, "def": 3},
			{"id": "e_levy", "name": "Veren Halberds", "leader": "Sluice Warden", "portrait": "henrik_neutral", "faction": "enemy", "node": "salt_flats", "hp": 9, "max_hp": 9, "atk": 3, "def": 2},
			{"id": "e_arbalest", "name": "Canal Arbalests", "leader": "Captain", "portrait": "henrik_neutral", "faction": "enemy", "node": "veren_camp", "hp": 8, "max_hp": 8, "atk": 4, "def": 2}
		]
	}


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
	top_p.add_child(thb)

	_header_title = Label.new()
	_header_title.text = str(war_data.get("title", "War Table")).to_upper()
	ThemeHelper.style_label(_header_title, 22, ThemeHelper.CREAM_TEXT, "display")
	thb.add_child(_header_title)

	_objective_lbl = Label.new()
	_objective_lbl.text = str(war_data.get("objective", ""))
	_objective_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_objective_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_objective_lbl, 17, ThemeHelper.CREAM_MUTED, "italic")
	thb.add_child(_objective_lbl)

	_turn_lbl = Label.new()
	_turn_lbl.text = "TURN 1 · BELLWATER PHASE"
	ThemeHelper.style_label(_turn_lbl, 17, ThemeHelper.BRASS_GOLD, "display")
	thb.add_child(_turn_lbl)

	# 4. Right Parchment Tactical Command Folio (fixed clean width, zero right-edge overflow!)
	var side_p := PanelContainer.new()
	side_p.name = "WarCommandFolio"
	side_p.anchor_left = 1.0
	side_p.anchor_right = 1.0
	side_p.anchor_top = 0.0
	side_p.anchor_bottom = 1.0
	side_p.offset_left = -314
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
	ThemeHelper.style_label(_selected_card_lbl, 17, ThemeHelper.INK_DARK, "body")
	svb.add_child(_selected_card_lbl)

	_action_box = VBoxContainer.new()
	_action_box.name = "WarActions"
	_action_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_action_box.add_theme_constant_override("separation", 8)
	svb.add_child(_action_box)

	var end_btn := Button.new()
	end_btn.name = "BtnEndPhase"
	end_btn.text = "End Bellwater Phase"
	end_btn.custom_minimum_size = Vector2(0, 42)
	ThemeHelper.style_button(end_btn, 18, true)
	end_btn.pressed.connect(_end_player_phase)
	svb.add_child(end_btn)

	# 5. Bold Illustrated Clash Banner Overlay
	_clash_overlay = Control.new()
	_clash_overlay.name = "WarClashBanner"
	_clash_overlay.visible = false
	_clash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_clash_overlay)
	var cdim := ColorRect.new()
	cdim.color = Color(0.10, 0.07, 0.05, 0.45)
	cdim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_clash_overlay.add_child(cdim)
	var cband := PanelContainer.new()
	cband.anchor_left = 0.10
	cband.anchor_right = 0.90
	cband.anchor_top = 0.30
	cband.anchor_bottom = 0.62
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
	ThemeHelper.style_label(_clash_text, 24, ThemeHelper.INK_DARK, "display")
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
	rpan.custom_minimum_size = Vector2(520, 260)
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
	ThemeHelper.style_label(_result_body, 20, ThemeHelper.INK_DARK, "body")
	rvb.add_child(_result_body)
	var rbtn := Button.new()
	rbtn.text = "Continue Campaign"
	rbtn.custom_minimum_size = Vector2(220, 44)
	rbtn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ThemeHelper.style_button(rbtn, 19, true)
	rbtn.pressed.connect(_on_finish_war)
	rvb.add_child(rbtn)


func _load_scenario() -> void:
	_nodes.clear()
	_units.clear()
	for nd in war_data.get("nodes", []):
		_nodes[str(nd["id"])] = nd
	for u in war_data.get("units", []):
		var copy: Dictionary = u.duplicate(true)
		copy["acted"] = false
		copy["fortified"] = false
		_units.append(copy)
	# Auto-select Tomas's vanguard regiment cleanly so the board is immediately tactical!
	for u in _units:
		if str(u["faction"]) == "ally":
			_selected_unit = u
			break


func _node_screen_pos(nd: Dictionary) -> Vector2:
	var vp := get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(1280, 720)
	var map_w := vp.x - 330.0  # Keep tokens cleanly left of Command Folio!
	var map_h := vp.y - 84.0
	var uv: Array = nd.get("uv", [0.5, 0.5])
	return Vector2(28.0 + float(uv[0]) * map_w, 74.0 + float(uv[1]) * map_h)


func _unit_at(node_id: String) -> Dictionary:
	for u in _units:
		if int(u["hp"]) > 0 and str(u["node"]) == node_id:
			return u
	return {}


func _redraw_board() -> void:
	ThemeHelper.safe_clear_children(_board_layer, _discard_bin)
	_turn_lbl.text = "TURN %d · %s" % [_turn_num, "BELLWATER PHASE" if _player_phase else "VEREN ADVANCE"]

	var reachable: Array[String] = []
	if not _selected_unit.is_empty() and not bool(_selected_unit["acted"]):
		var cur_nd: Dictionary = _nodes.get(str(_selected_unit["node"]), {})
		for nb in cur_nd.get("neighbors", []):
			reachable.append(str(nb))

	# Draw carved tactical route links between neighboring regions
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
			line.default_color = Color(0.84, 0.62, 0.22, 0.92) if is_hl else Color(0.32, 0.22, 0.14, 0.62)
			_board_layer.add_child(line)

	# Draw Region Medallions + Carved Wooden Crest Tokens!
	for nid in _nodes.keys():
		var nd: Dictionary = _nodes[nid]
		var pos := _node_screen_pos(nd)
		var is_reach := reachable.has(nid)
		var occ := _unit_at(nid)

		# Glowing parchment region medallion
		var reg_p := PanelContainer.new()
		reg_p.name = "Region_" + nid
		reg_p.position = pos - Vector2(68, 22)
		reg_p.custom_minimum_size = Vector2(136, 44)
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(0.96, 0.90, 0.72, 0.92) if is_reach else Color(0.92, 0.87, 0.76, 0.84)
		rsb.border_color = Color(0.82, 0.56, 0.16, 1.0) if is_reach else ThemeHelper.BORDER_WOOD
		rsb.set_border_width_all(3 if is_reach else 2)
		rsb.set_corner_radius_all(8)
		rsb.set_content_margin_all(4)
		reg_p.add_theme_stylebox_override("panel", rsb)
		_board_layer.add_child(reg_p)

		var rvb := VBoxContainer.new()
		rvb.add_theme_constant_override("separation", 0)
		reg_p.add_child(rvb)
		var rlbl := Label.new()
		rlbl.text = str(nd["name"])
		rlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ThemeHelper.style_label(rlbl, 14, ThemeHelper.INK_DARK, "bold")
		rvb.add_child(rlbl)
		var tlbl := Label.new()
		tlbl.text = str(nd.get("terrain", ""))
		tlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ThemeHelper.style_label(tlbl, 12, ThemeHelper.INK_MUTED, "italic")
		rvb.add_child(tlbl)

		if not occ.is_empty():
			var is_ally := str(occ["faction"]) == "ally"
			var is_sel := (not _selected_unit.is_empty()) and str(_selected_unit["id"]) == str(occ["id"])
			# Carved Wooden Crest Token!
			var tok := Button.new()
			tok.name = "Token_" + str(occ["id"])
			tok.position = pos - Vector2(76, 86)
			tok.custom_minimum_size = Vector2(152, 58)
			var tsb := StyleBoxFlat.new()
			if is_ally:
				tsb.bg_color = Color(0.14, 0.42, 0.46, 0.96) if not bool(occ["acted"]) else Color(0.24, 0.34, 0.36, 0.88)
			else:
				tsb.bg_color = Color(0.54, 0.22, 0.18, 0.96)
			tsb.border_color = Color(0.95, 0.78, 0.36, 1.0) if is_sel else Color(0.24, 0.16, 0.10, 1.0)
			tsb.set_border_width_all(4 if is_sel else 2)
			tsb.set_corner_radius_all(8)
			tsb.set_content_margin_all(6)
			tok.add_theme_stylebox_override("normal", tsb)
			tok.add_theme_stylebox_override("hover", tsb)
			tok.add_theme_stylebox_override("focus", tsb)
			tok.add_theme_stylebox_override("pressed", tsb)
			tok.add_theme_color_override("font_color", ThemeHelper.CREAM_TEXT)
			tok.add_theme_font_override("font", ThemeHelper.font_body_bold)
			tok.add_theme_font_size_override("font_size", 14)
			tok.text = "%s\n%s · %d/%d" % [str(occ["name"]), str(occ["leader"]), int(occ["hp"]), int(occ["max_hp"])]
			tok.pressed.connect(func():
				AudioManager.play_sfx("wood_token")
				if is_ally and _player_phase:
					_selected_unit = occ
					_redraw_board()
				elif not is_ally and is_reach and not _selected_unit.is_empty() and not bool(_selected_unit["acted"]):
					_execute_clash(_selected_unit, occ)
			)
			_board_layer.add_child(tok)

	_refresh_folio()


func _refresh_folio() -> void:
	ThemeHelper.safe_clear_children(_action_box, _discard_bin)
	if _selected_unit.is_empty() or int(_selected_unit["hp"]) <= 0:
		_selected_card_lbl.text = "Select a carved Bellwater token on the map to issue orders."
		return

	var nd: Dictionary = _nodes.get(str(_selected_unit["node"]), {})
	_selected_card_lbl.text = "%s (%s)\nPosition: %s\nStrength: %d/%d  |  ATK %d  DEF %d%s" % [
		str(_selected_unit["name"]),
		str(_selected_unit["leader"]),
		str(nd.get("name", "")),
		int(_selected_unit["hp"]),
		int(_selected_unit["max_hp"]),
		int(_selected_unit["atk"]),
		int(_selected_unit["def"]),
		"\n(Orders Completed)" if bool(_selected_unit["acted"]) else ""
	]

	if bool(_selected_unit["acted"]) or not _player_phase:
		return

	for nb in nd.get("neighbors", []):
		var nbs := str(nb)
		if not _nodes.has(nbs):
			continue
		var occ := _unit_at(nbs)
		if not occ.is_empty() and str(occ["faction"]) != "enemy":
			continue
		var nb_name := str(_nodes[nbs]["name"])
		var b := Button.new()
		b.custom_minimum_size = Vector2(246, 38)
		b.clip_text = true
		if occ.is_empty():
			b.text = "Move -> %s" % nb_name
			ThemeHelper.style_button(b, 15, false)
			b.pressed.connect(func():
				AudioManager.play_sfx("wood_token")
				_selected_unit["node"] = nbs
				_selected_unit["acted"] = true
				_redraw_board()
				_check_war_end()
			)
			_action_box.add_child(b)
		elif str(occ["faction"]) == "enemy":
			b.text = "Attack %s" % nb_name
			ThemeHelper.style_button(b, 15, true)
			b.pressed.connect(func(): _execute_clash(_selected_unit, occ))
			_action_box.add_child(b)

	var fort_b := Button.new()
	fort_b.text = "Fortify (+2 DEF)"
	fort_b.custom_minimum_size = Vector2(246, 38)
	fort_b.clip_text = true
	ThemeHelper.style_button(fort_b, 15, false)
	fort_b.pressed.connect(func():
		AudioManager.play_sfx("wood_token")
		_selected_unit["fortified"] = true
		_selected_unit["acted"] = true
		_redraw_board()
	)
	_action_box.add_child(fort_b)


func _execute_clash(attacker: Dictionary, defender: Dictionary) -> void:
	attacker["acted"] = true
	var atk_pow := int(attacker["atk"]) + randi_range(1, 3)
	var def_bonus := 2 if bool(defender.get("fortified", false)) else 0
	var dmg_to_def := maxi(2, atk_pow - int(defender["def"]) - def_bonus + 2)
	var dmg_to_atk := maxi(1, int(defender["atk"]) - int(attacker["def"]) + 1)

	defender["hp"] = maxi(0, int(defender["hp"]) - dmg_to_def)
	attacker["hp"] = maxi(0, int(attacker["hp"]) - dmg_to_atk)
	if int(defender["hp"]) <= 0:
		attacker["node"] = str(defender["node"])

	AudioManager.play_sfx("hit_heavy")
	_clash_left_p.texture = ThemeHelper.load_tex("res://assets/art/portraits/%s.png" % str(attacker.get("portrait", "tomas_determined")))
	_clash_right_p.texture = ThemeHelper.load_tex("res://assets/art/portraits/%s.png" % str(defender.get("portrait", "henrik_stern")))
	_clash_text.text = "%s clashes with %s!\n-%d to %s   |   -%d counter" % [
		str(attacker["name"]), str(defender["name"]), dmg_to_def, str(defender["name"]), dmg_to_atk
	]
	_clash_overlay.visible = true
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(1.15).timeout
	_clash_overlay.visible = false
	_redraw_board()
	_check_war_end()


func _end_player_phase() -> void:
	if not _player_phase or _battle_over:
		return
	_player_phase = false
	_redraw_board()
	# Veren AI moves & clashes
	for u in _units:
		if str(u["faction"]) != "enemy" or int(u["hp"]) <= 0:
			continue
		var nd: Dictionary = _nodes.get(str(u["node"]), {})
		var acted := false
		for nb in nd.get("neighbors", []):
			var occ := _unit_at(str(nb))
			if not occ.is_empty() and str(occ["faction"]) == "ally":
				await _execute_clash(u, occ)
				acted = true
				break
		if not acted:
			for nb in nd.get("neighbors", []):
				if _unit_at(str(nb)).is_empty():
					u["node"] = str(nb)
					AudioManager.play_sfx("wood_token")
					break
		if _check_war_end():
			return

	_turn_num += 1
	_player_phase = true
	for u in _units:
		u["acted"] = false
		u["fortified"] = false
	_redraw_board()


func _check_war_end() -> bool:
	var any_enemy := false
	var any_ally := false
	for u in _units:
		if int(u["hp"]) > 0:
			if str(u["faction"]) == "enemy":
				any_enemy = true
			else:
				any_ally = true
	if not any_enemy:
		_battle_over = true
		var vflag := str(war_data.get("victory_flag", ""))
		if vflag != "":
			GameState.set_flag(vflag, true)
		AudioManager.play_sfx("victory_chime")
		_result_title.text = "COASTAL LINE HELD"
		_result_body.text = str(war_data.get("victory_text", "Veren's regiments broke formation and withdrew along the canal."))
		_result_overlay.visible = true
		return true
	if not any_ally:
		_battle_over = true
		_result_title.text = "LINE OVERRUN"
		_result_body.text = "Bellwater's regiments were forced back to the keep. Re-plan the campaign."
		_result_overlay.visible = true
		return true
	return false


func _on_finish_war() -> void:
	AudioManager.play_sfx("ui_confirm")
	var any_enemy := false
	for u in _units:
		if str(u["faction"]) == "enemy" and int(u["hp"]) > 0:
			any_enemy = true
	if not any_enemy:
		SceneRouter.go_to_overworld(str(war_data.get("return_map", "bellwater_keep")), "default", str(war_data.get("post_dialogue", "")))
	else:
		SceneRouter.go_to_warroom(war_id)
