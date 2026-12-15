extends Control
## PauseMenu — Storybook Parchment & Cedar-Wood Ledger.
## Displays ALL 6 party slots simultaneously in a breathing 2x3 layout with 4 clean tabs:
## Party | Gear & Seals | Journal | System.

signal closed

var _active_tab: String = "party"
var _tab_buttons: Dictionary = {}
var _content_host: Control
var _status_lbl: Label
var _footer_lbl: Label
var _selected_hero_id: String = "tomas"
var _discard_bin: Node


func _ready() -> void:
	_discard_bin = Node.new()
	_discard_bin.name = "DiscardBin"
	add_child(_discard_bin)
	_build_frame()
	_select_tab("party")


func _build_frame() -> void:
	# Warm sepia backdrop dimmer
	var dim := ColorRect.new()
	dim.name = "BackdropDimmer"
	dim.color = Color(0.11, 0.08, 0.05, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var margin := MarginContainer.new()
	margin.name = "LedgerMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 38)
	margin.add_theme_constant_override("margin_right", 38)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var outer := PanelContainer.new()
	outer.name = "LedgerPanel"
	outer.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(18, 22))
	margin.add_child(outer)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	outer.add_child(root_vb)

	# Top Header Bar: Cedar wood banner with Title + 4 Tabs + Close
	var top_bar := PanelContainer.new()
	top_bar.name = "HeaderBar"
	top_bar.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(10))
	root_vb.add_child(top_bar)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	top_bar.add_child(hb)

	var title_lbl := Label.new()
	title_lbl.text = "BELLWATER LEDGER"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeHelper.style_label(title_lbl, 24, ThemeHelper.CREAM_TEXT, "display")
	hb.add_child(title_lbl)

	for tab_spec in [
		["party", "Party"],
		["gear", "Gear & Seals"],
		["journal", "Journal"],
		["system", "System"]
	]:
		var tid: String = tab_spec[0]
		var tlabel: String = tab_spec[1]
		var tb := Button.new()
		tb.name = "Tab_" + tid
		tb.text = tlabel
		tb.custom_minimum_size = Vector2(138, 40)
		ThemeHelper.style_button(tb, 18, true)
		tb.pressed.connect(func():
			AudioManager.play_sfx("ui_move")
			_select_tab(tid)
		)
		hb.add_child(tb)
		_tab_buttons[tid] = tb

	var btn_close := Button.new()
	btn_close.name = "BtnClose"
	btn_close.text = "Close"
	btn_close.custom_minimum_size = Vector2(96, 40)
	ThemeHelper.style_button(btn_close, 18, false)
	btn_close.pressed.connect(_close_menu)
	hb.add_child(btn_close)

	# Content Host
	_content_host = Control.new()
	_content_host.name = "TabContentHost"
	_content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.add_child(_content_host)

	# Feedback notice line (collapsed when empty so 6-hero cards + 2-row Reserve bench breathe cleanly!)
	_status_lbl = Label.new()
	_status_lbl.name = "StatusNotice"
	_status_lbl.text = ""
	_status_lbl.visible = false
	ThemeHelper.style_label(_status_lbl, 17, ThemeHelper.AEGEAN_TEAL, "semibold")
	root_vb.add_child(_status_lbl)

	# Clean bottom ledger strip (Location | Crowns | Recruits | Time)
	var footer_panel := PanelContainer.new()
	footer_panel.name = "FooterStrip"
	footer_panel.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(8))
	root_vb.add_child(footer_panel)

	_footer_lbl = Label.new()
	_footer_lbl.name = "FooterText"
	ThemeHelper.style_label(_footer_lbl, 18, ThemeHelper.CREAM_TEXT, "semibold")
	footer_panel.add_child(_footer_lbl)
	_refresh_footer()


func _refresh_footer() -> void:
	var map_name := str(DataRegistry.get_map(GameState.current_map_id).get("name", GameState.current_map_id))
	_footer_lbl.text = "%s    |    %d Crowns    |    Companions: %d / 18    |    Time: %s" % [
		map_name, GameState.crowns, GameState.recruited_roster.size(), GameState.format_playtime()
	]


func select_tab_public(tab_id: String) -> void:
	_select_tab(tab_id)


func _select_tab(tab_id: String) -> void:
	_active_tab = tab_id
	_set_status("")
	for tid in _tab_buttons.keys():
		var b: Button = _tab_buttons[tid]
		b.modulate = Color(1.06, 1.02, 0.92, 1.0) if tid == tab_id else Color(0.84, 0.80, 0.74, 1.0)
	ThemeHelper.safe_clear_children(_content_host, _discard_bin)
	_refresh_footer()

	match tab_id:
		"party":
			_build_party_tab()
		"gear":
			_build_gear_tab()
		"journal":
			_build_journal_tab()
		"system":
			_build_system_tab()


func _set_status(msg: String) -> void:
	_status_lbl.text = msg
	_status_lbl.visible = (msg != "")


func _build_party_tab() -> void:
	## Displays ALL 6 party slots simultaneously (3x2 grid — every hero readable at a glance!)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 10)
	_content_host.add_child(vb)

	var hint := Label.new()
	hint.text = "Active Formation (6 Slots) — Front Row protects Back Row. Short-reach weapons strike from Front; Medium & Long strike from either row."
	ThemeHelper.style_label(hint, 17, ThemeHelper.INK_MUTED, "italic")
	vb.add_child(hint)

	var grid := GridContainer.new()
	grid.name = "PartySixGrid"
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)

	for slot_idx in range(6):
		var card := PanelContainer.new()
		card.name = "PartySlot_%d" % slot_idx
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL

		if slot_idx < GameState.active_party.size():
			var cid := GameState.active_party[slot_idx]
			var cdef := DataRegistry.get_character(cid)
			var hs := GameState.get_hero(cid)
			card.add_theme_stylebox_override("panel", ThemeHelper.make_card_box(cid == _selected_hero_id))
			grid.add_child(card)

			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			card.add_child(hb)

			# Framed portrait sized cleanly so 6 cards + 2-row 12-hero Reserve bench fit comfortably at 720p!
			var port_bg := PanelContainer.new()
			port_bg.custom_minimum_size = Vector2(96, 114)
			port_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			port_bg.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(4))
			hb.add_child(port_bg)

			var port := TextureRect.new()
			port.name = "Portrait_" + cid
			port.texture = ThemeHelper.load_tex("%s_neutral.png" % str(cdef.get("portrait_prefix", "")))
			port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			port.custom_minimum_size = Vector2(88, 106)
			port_bg.add_child(port)

			# Details Column
			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_theme_constant_override("separation", 2)
			hb.add_child(info)

			var top_row := HBoxContainer.new()
			info.add_child(top_row)
			var name_lbl := Label.new()
			name_lbl.text = "%s  Lv.%d" % [str(cdef.get("name", cid)), GameState.safe_int(hs.get("level", 1), 1)]
			name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeHelper.style_label(name_lbl, 21, ThemeHelper.INK_DARK, "bold")
			top_row.add_child(name_lbl)

			var row_tag := Label.new()
			var is_front := str(hs.get("row", "front")) == "front"
			var r_word := "Short" if str(cdef.get("reach", "S")) == "S" else ("Med" if str(cdef.get("reach", "S")) == "M" else "Long")
			row_tag.text = "%s · %s" % ["FRONT" if is_front else "BACK", r_word]
			ThemeHelper.style_label(row_tag, 14, ThemeHelper.TERRACOTTA if is_front else ThemeHelper.AEGEAN_TEAL, "bold")
			top_row.add_child(row_tag)

			var role_lbl := Label.new()
			role_lbl.text = str(cdef.get("weapon_name", ""))
			ThemeHelper.style_label(role_lbl, 16, ThemeHelper.INK_MUTED, "italic")
			info.add_child(role_lbl)

			# HP Bar
			var hp := GameState.safe_int(hs.get("hp", 100), 100)
			var mhp := GameState.safe_int(hs.get("max_hp", 100), 100)
			info.add_child(_make_stat_bar("HP %d/%d" % [hp, mhp], hp, mhp, ThemeHelper.OLIVE_HP))

			# SP Bar
			var sp := GameState.safe_int(hs.get("sp", 30), 30)
			var msp := GameState.safe_int(hs.get("max_sp", 30), 30)
			info.add_child(_make_stat_bar("SP %d/%d" % [sp, msp], sp, msp, ThemeHelper.AEGEAN_TEAL))

			var seal_name := str(DataRegistry.get_seal(str(hs.get("seal_id", ""))).get("name", "None"))
			var seal_lbl := Label.new()
			seal_lbl.text = "Seal: %s" % seal_name
			ThemeHelper.style_label(seal_lbl, 15, ThemeHelper.INK_DARK, "semibold")
			info.add_child(seal_lbl)

			var act_hb := HBoxContainer.new()
			act_hb.add_theme_constant_override("separation", 6)
			info.add_child(act_hb)

			var btn_row := Button.new()
			btn_row.text = "To %s" % ("Back" if is_front else "Front")
			btn_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn_row.custom_minimum_size = Vector2(0, 26)
			ThemeHelper.style_button(btn_row, 14, false)
			btn_row.pressed.connect(func():
				AudioManager.play_sfx("ui_confirm")
				_selected_hero_id = cid
				GameState.toggle_hero_row(cid)
				_select_tab("party")
			)
			act_hb.add_child(btn_row)

			if cid != "tomas" and GameState.active_party.size() > 1:
				var btn_bench := Button.new()
				btn_bench.text = "Reserve"
				btn_bench.custom_minimum_size = Vector2(78, 26)
				ThemeHelper.style_button(btn_bench, 13, false)
				btn_bench.pressed.connect(func():
					AudioManager.play_sfx("ui_cancel")
					var msg := GameState.toggle_active_member(cid)
					if _selected_hero_id == cid:
						_selected_hero_id = "tomas"
					_select_tab("party")
					_set_status(msg)
				)
				act_hb.add_child(btn_bench)
		else:
			card.add_theme_stylebox_override("panel", ThemeHelper.make_card_box(false))
			card.modulate = Color(0.92, 0.89, 0.84, 0.78)
			grid.add_child(card)
			var empty_c := CenterContainer.new()
			card.add_child(empty_c)
			var elbl := Label.new()
			elbl.text = "Open Party Slot %d\n(Recruit companions along the coast)" % (slot_idx + 1)
			elbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ThemeHelper.style_label(elbl, 16, ThemeHelper.INK_MUTED, "italic")
			empty_c.add_child(elbl)

	# Bellwater Reserve Bench Bar (wrapping HFlowContainer inside ScrollContainer — ZERO 1280px overflow at 18/18 recruits!)
	var reserves: Array[String] = []
	for cid in GameState.recruited_roster:
		if not GameState.active_party.has(cid) and not GameState.is_story_locked(cid):
			reserves.append(cid)
	if not reserves.is_empty():
		var res_wrap := HBoxContainer.new()
		res_wrap.add_theme_constant_override("separation", 10)
		vb.add_child(res_wrap)
		var rlbl := Label.new()
		rlbl.text = "Keep Reserve (%d):" % reserves.size()
		rlbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ThemeHelper.style_label(rlbl, 15, ThemeHelper.TERRACOTTA, "bold")
		res_wrap.add_child(rlbl)

		var r_scroll := ScrollContainer.new()
		r_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_scroll.custom_minimum_size = Vector2(0, 58 if reserves.size() > 9 else 28)
		r_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		res_wrap.add_child(r_scroll)

		var r_flow := HFlowContainer.new()
		r_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_flow.add_theme_constant_override("h_separation", 6)
		r_flow.add_theme_constant_override("v_separation", 4)
		r_scroll.add_child(r_flow)

		for rid in reserves:
			var rname := str(DataRegistry.get_character(rid).get("name", rid)).split(" ")[-1]
			var rb := Button.new()
			rb.text = "+ " + rname
			rb.custom_minimum_size = Vector2(80, 24)
			ThemeHelper.style_button(rb, 13, false)
			rb.pressed.connect(func():
				AudioManager.play_sfx("ui_confirm")
				var msg := GameState.toggle_active_member(rid)
				_select_tab("party")
				_set_status(msg)
			)
			r_flow.add_child(rb)


func _make_stat_bar(caption: String, val: int, max_val: int, col: Color) -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	var lbl := Label.new()
	lbl.text = caption
	ThemeHelper.style_label(lbl, 15, ThemeHelper.INK_DARK, "semibold")
	vb.add_child(lbl)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 10)
	bar.show_percentage = false
	bar.max_value = maxf(1.0, float(max_val))
	bar.value = clampf(float(val), 0.0, float(max_val))
	bar.add_theme_stylebox_override("background", ThemeHelper.make_bar_style(col, true))
	bar.add_theme_stylebox_override("fill", ThemeHelper.make_bar_style(col, false))
	vb.add_child(bar)
	return vb


func _build_gear_tab() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 18)
	_content_host.add_child(hb)

	# Left: Provision Satchel (use items on selected companion)
	var left_p := PanelContainer.new()
	left_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_p.add_theme_stylebox_override("panel", ThemeHelper.make_card_box(false))
	hb.add_child(left_p)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 10)
	left_p.add_child(lvb)

	var lh := Label.new()
	lh.text = "PROVISIONS & TONICS"
	ThemeHelper.style_label(lh, 20, ThemeHelper.INK_DARK, "display")
	lvb.add_child(lh)

	if GameState.inventory.is_empty():
		var none_l := Label.new()
		none_l.text = "Your satchel is empty."
		ThemeHelper.style_label(none_l, 18, ThemeHelper.INK_MUTED, "italic")
		lvb.add_child(none_l)
	else:
		for iid in GameState.inventory.keys():
			var qty := GameState.safe_int(GameState.inventory[iid], 0)
			var idef := DataRegistry.get_item(iid)
			if qty <= 0 or idef.is_empty():
				continue
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			lvb.add_child(row)

			var ilbl := Label.new()
			ilbl.text = "%s (x%d) — %s" % [str(idef.get("name", iid)), qty, str(idef.get("desc", ""))]
			ilbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ilbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeHelper.style_label(ilbl, 17, ThemeHelper.INK_DARK, "body")
			row.add_child(ilbl)

			var ubtn := Button.new()
			var tname := str(DataRegistry.get_character(_selected_hero_id).get("name", "Tomas"))
			ubtn.text = "Use (%s)" % tname
			ubtn.custom_minimum_size = Vector2(128, 36)
			ThemeHelper.style_button(ubtn, 15, false)
			ubtn.pressed.connect(func():
				var msg := GameState.use_item_on_hero(iid, _selected_hero_id)
				if msg != "":
					AudioManager.play_sfx("heal_chime")
					_select_tab("gear")
					_set_status(msg)
				else:
					AudioManager.play_sfx("ui_cancel")
					_set_status("%s does not need that right now." % tname)
			)
			row.add_child(ubtn)

	# Right: Bonded Pair Arts & Companion Selector
	var right_p := PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.add_theme_stylebox_override("panel", ThemeHelper.make_card_box(false))
	hb.add_child(right_p)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 10)
	right_p.add_child(rvb)

	var rh := Label.new()
	rh.text = "BONDED PAIR ARTS & TIDE-SEALS"
	ThemeHelper.style_label(rh, 20, ThemeHelper.INK_DARK, "display")
	rvb.add_child(rh)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 8)
	rvb.add_child(hrow)
	for cid in GameState.active_party:
		var cname := str(DataRegistry.get_character(cid).get("name", cid))
		var hb_btn := Button.new()
		hb_btn.text = cname
		hb_btn.custom_minimum_size = Vector2(90, 34)
		ThemeHelper.style_button(hb_btn, 16, false)
		hb_btn.pressed.connect(func():
			_selected_hero_id = cid
			_select_tab("gear")
		)
		hrow.add_child(hb_btn)

	var sel_hs := GameState.get_hero(_selected_hero_id)
	var sel_def := DataRegistry.get_character(_selected_hero_id)
	var seal_def := DataRegistry.get_seal(str(sel_hs.get("seal_id", "")))
	var sl := Label.new()
	sl.text = "%s — Equipped %s: %s" % [
		str(sel_def.get("name", "")),
		str(seal_def.get("name", "None")),
		str(seal_def.get("description", ""))
	]
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(sl, 17, ThemeHelper.INK_DARK, "semibold")
	rvb.add_child(sl)

	var seal_grid := GridContainer.new()
	seal_grid.columns = 4
	seal_grid.add_theme_constant_override("h_separation", 6)
	seal_grid.add_theme_constant_override("v_separation", 6)
	rvb.add_child(seal_grid)
	for sid in GameState.unlocked_seals:
		var sid_s := str(sid)
		var sinfo: Dictionary = DataRegistry.get_seal(sid_s)
		if sinfo.is_empty():
			continue
		var sb := Button.new()
		sb.text = str(sinfo.get("name", sid_s)).replace(" Seal", "")
		sb.custom_minimum_size = Vector2(0, 30)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var is_eq: bool = str(sel_hs.get("seal_id", "")) == sid_s
		ThemeHelper.style_button(sb, 14, is_eq)
		sb.pressed.connect(func():
			AudioManager.play_sfx("seal_cast")
			var smsg := GameState.equip_seal(_selected_hero_id, sid_s)
			_select_tab("gear")
			_set_status(smsg)
		)
		seal_grid.add_child(sb)

	var pa_hdr := Label.new()
	pa_hdr.text = "Active Pair Arts:"
	ThemeHelper.style_label(pa_hdr, 18, ThemeHelper.TERRACOTTA, "bold")
	rvb.add_child(pa_hdr)

	for pa in GameState.get_available_pair_arts(_selected_hero_id):
		var pl := Label.new()
		pl.text = "%s (%d SP) — %s" % [str(pa.get("name", "")), GameState.safe_int(pa.get("sp_cost", 10), 10), str(pa.get("desc", ""))]
		pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ThemeHelper.style_label(pl, 16, ThemeHelper.INK_DARK, "body")
		rvb.add_child(pl)


func _build_journal_tab() -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 14)
	_content_host.add_child(vb)

	var obj_panel := PanelContainer.new()
	obj_panel.add_theme_stylebox_override("panel", ThemeHelper.make_card_box(true))
	vb.add_child(obj_panel)

	var ovb := VBoxContainer.new()
	ovb.add_theme_constant_override("separation", 4)
	obj_panel.add_child(ovb)
	var oh := Label.new()
	oh.text = "CURRENT OBJECTIVE"
	ThemeHelper.style_label(oh, 18, ThemeHelper.TERRACOTTA, "display")
	ovb.add_child(oh)
	var ot := Label.new()
	ot.text = GameState.objective_text
	ot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(ot, 21, ThemeHelper.INK_DARK, "semibold")
	ovb.add_child(ot)

	var ch_panel := PanelContainer.new()
	ch_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ch_panel.add_theme_stylebox_override("panel", ThemeHelper.make_card_box(false))
	vb.add_child(ch_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 8)
	ch_panel.add_child(cvb)
	var ch := Label.new()
	ch.text = "HARBOR CHRONICLE"
	ThemeHelper.style_label(ch, 19, ThemeHelper.INK_DARK, "display")
	cvb.add_child(ch)

	var j_scroll := ScrollContainer.new()
	j_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	j_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cvb.add_child(j_scroll)

	var j_list := VBoxContainer.new()
	j_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	j_list.add_theme_constant_override("separation", 8)
	j_scroll.add_child(j_list)

	for entry in GameState.journal_entries:
		var el := Label.new()
		el.text = "- " + entry
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ThemeHelper.style_label(el, 18, ThemeHelper.INK_DARK, "body")
		j_list.add_child(el)


func _build_system_tab() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 20)
	_content_host.add_child(hb)

	# Left: Save / Load Ledger (3 Atomic Slots)
	var sp := PanelContainer.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.add_theme_stylebox_override("panel", ThemeHelper.make_card_box(false))
	hb.add_child(sp)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 12)
	sp.add_child(svb)
	var sh := Label.new()
	sh.text = "SAVE & LOAD LEDGER"
	ThemeHelper.style_label(sh, 20, ThemeHelper.INK_DARK, "display")
	svb.add_child(sh)

	for s in [1, 2, 3]:
		var sum := SaveManager.get_slot_summary(s)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		svb.add_child(row)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if sum.is_empty():
			lbl.text = "Slot %d — Empty" % s
		else:
			lbl.text = "Slot %d — %s (%d Crowns)" % [s, str(sum.get("map_name", "")), GameState.safe_int(sum.get("crowns", 0), 0)]
		ThemeHelper.style_label(lbl, 18, ThemeHelper.INK_DARK, "semibold")
		row.add_child(lbl)

		var b_save := Button.new()
		b_save.text = "Save"
		b_save.custom_minimum_size = Vector2(88, 36)
		ThemeHelper.style_button(b_save, 16, false)
		b_save.pressed.connect(func():
			if SaveManager.save_slot(s):
				AudioManager.play_sfx("ui_confirm")
				_select_tab("system")
				_set_status("Saved to Slot %d." % s)
		)
		row.add_child(b_save)

		var b_load := Button.new()
		b_load.text = "Load"
		b_load.custom_minimum_size = Vector2(88, 36)
		b_load.disabled = sum.is_empty()
		ThemeHelper.style_button(b_load, 16, false)
		b_load.pressed.connect(func():
			if SaveManager.load_slot(s):
				AudioManager.play_sfx("ui_confirm")
				_close_menu()
				SceneRouter.go_to_overworld(GameState.current_map_id, "__saved__")
		)
		row.add_child(b_load)

	# Right: Display & Audio Settings + Title Screen
	var op := PanelContainer.new()
	op.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	op.add_theme_stylebox_override("panel", ThemeHelper.make_card_box(false))
	hb.add_child(op)

	var ovb := VBoxContainer.new()
	ovb.add_theme_constant_override("separation", 14)
	op.add_child(ovb)

	var oh := Label.new()
	oh.text = "DISPLAY & AUDIO"
	ThemeHelper.style_label(oh, 20, ThemeHelper.INK_DARK, "display")
	ovb.add_child(oh)

	var b_fs := Button.new()
	var is_fs := GameState.is_truthy(GameState.settings.get("fullscreen", false))
	b_fs.text = "Display: %s (Toggle)" % ("Fullscreen" if is_fs else "Windowed")
	b_fs.custom_minimum_size = Vector2(0, 42)
	ThemeHelper.style_button(b_fs, 18, false)
	b_fs.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		GameState.settings["fullscreen"] = not GameState.is_truthy(GameState.settings.get("fullscreen", false))
		GameState.apply_window_mode()
		_select_tab("system")
	)
	ovb.add_child(b_fs)

	var b_title := Button.new()
	b_title.text = "Return to Title Screen"
	b_title.custom_minimum_size = Vector2(0, 42)
	ThemeHelper.style_button(b_title, 18, true)
	b_title.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		_close_menu()
		SceneRouter.go_to_title()
	)
	ovb.add_child(b_title)


func _close_menu() -> void:
	AudioManager.play_sfx("ui_cancel")
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu") or event.is_action_pressed("ui_cancel"):
		_close_menu()
		get_viewport().set_input_as_handled()
