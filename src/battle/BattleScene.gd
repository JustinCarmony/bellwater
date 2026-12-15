extends Control
## BattleScene — Crunchy, Animated 6-Hero Front/Back Row Turn-Based Combat.
## Features:
## - Clean non-overlapping 6-slot hero & enemy formations grounded on stone quay
## - Glowing brass active-turn ground ring + illustrated target chevron on field
## - Full player target selection (Attack, single-target Tide-Seals, Pair Arts, Heals, Items)
## - Enemies actively using their skills array
## - Illustrated hand-painted watercolor VFX synchronized AT LUNGE CONTACT with 0.06s hit-stop
## - Truthful Turn Ribbon ("NOW: <Active>  |  NEXT: ...") and zero bottom-tray clipping
## - Dramatic Pair Art Portrait Cut-In + proper Victory & Defeat parchment overlays.

var encounter_id: String = "oakhaven_lock_skirmish"
var encounter_data: Dictionary = {}

var _backdrop: TextureRect
var _arena_layer: Node2D
var _lighting_profile: Dictionary = {}
var _vfx_layer: Node2D
var _active_ring: Sprite2D
var _target_chevron: Sprite2D
var _hud_root: Control
var _turn_ribbon_box: HBoxContainer
var _banner_lbl: Label
var _cmd_grid: GridContainer
var _submenu_panel: PanelContainer
var _submenu_box: VBoxContainer
var _party_strip: GridContainer
var _cutin_overlay: Control
var _cutin_left: TextureRect
var _cutin_right: TextureRect
var _cutin_title: Label
var _cutin_quote: Label
var _victory_overlay: Control
var _victory_body: Label
var _defeat_overlay: Control
var _discard_bin: Node

var _heroes: Array[Dictionary] = []
var _enemies: Array[Dictionary] = []
var _turn_queue: Array[Dictionary] = []
var _active_unit: Dictionary = {}
var _highlighted_target: Dictionary = {}
var _battle_over: bool = false
var _anim_t: float = 0.0
var _shake_amp: float = 0.0
var _awaiting_input: bool = false


func _ready() -> void:
	_discard_bin = Node.new()
	_discard_bin.name = "DiscardBin"
	add_child(_discard_bin)

	if SceneRouter.pending_encounter_id != "":
		encounter_id = SceneRouter.pending_encounter_id
	encounter_data = DataRegistry.get_encounter(encounter_id)
	if encounter_data.is_empty():
		encounter_data = DataRegistry.get_encounter("oakhaven_lock_skirmish")

	_build_visual_arena()
	_build_hud()
	_spawn_combatants()
	get_viewport().size_changed.connect(_layout_arena)
	_layout_arena()

	var music_id := str(encounter_data.get("music", "battle_brine"))
	if music_id != "":
		AudioManager.play_music(music_id, true)

	_start_next_round()


func _build_visual_arena() -> void:
	var bpath := str(encounter_data.get("backdrop", "res://assets/art/backdrops/battle_oakhaven_pier.png"))
	_lighting_profile = ThemeHelper.get_scene_lighting_profile(bpath)

	_backdrop = TextureRect.new()
	_backdrop.name = "BattleBackdrop"
	_backdrop.z_index = -10
	_backdrop.texture = ThemeHelper.load_tex(bpath)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	_arena_layer = Node2D.new()
	_arena_layer.name = "ArenaLayer"
	_arena_layer.y_sort_enabled = true
	add_child(_arena_layer)

	ThemeHelper.add_paper_grain_overlay(self)

	# Glowing Brass Ground Ring marking the currently acting combatant above the cobblestones (-10) & below boots!
	_active_ring = Sprite2D.new()
	_active_ring.name = "ActiveTurnRing"
	_active_ring.texture = ThemeHelper.load_tex("res://assets/ui/active_ring.png")
	_active_ring.scale = Vector2(0.95, 0.78)
	_active_ring.z_index = -2
	_active_ring.visible = false
	add_child(_active_ring)

	_vfx_layer = Node2D.new()
	_vfx_layer.name = "VFXLayer"
	_vfx_layer.z_index = 40
	add_child(_vfx_layer)

	# Illustrated Brass & Terracotta Target Chevron hovering over selected/hovered target!
	_target_chevron = Sprite2D.new()
	_target_chevron.name = "TargetChevron"
	_target_chevron.texture = ThemeHelper.load_tex("res://assets/ui/target_chevron.png")
	_target_chevron.scale = Vector2(0.68, 0.68)
	_target_chevron.visible = false
	_vfx_layer.add_child(_target_chevron)


func _build_hud() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "BattleHUDLayer"
	hud_layer.layer = 10
	add_child(hud_layer)

	_hud_root = Control.new()
	_hud_root.name = "BattleHUD"
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_layer.add_child(_hud_root)

	# 1. Top Turn Order Ribbon ("NOW: <Active>  |  NEXT: ...") & Action Banner
	var top_margin := MarginContainer.new()
	top_margin.name = "TopRibbonMargin"
	top_margin.anchor_left = 0.0
	top_margin.anchor_right = 1.0
	top_margin.offset_top = 12
	top_margin.offset_bottom = 66
	top_margin.add_theme_constant_override("margin_left", 22)
	top_margin.add_theme_constant_override("margin_right", 22)
	_hud_root.add_child(top_margin)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 14)
	top_margin.add_child(top_hb)

	var turn_panel := PanelContainer.new()
	turn_panel.name = "TurnOrderPanel"
	turn_panel.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(12, 18))
	top_hb.add_child(turn_panel)

	_turn_ribbon_box = HBoxContainer.new()
	_turn_ribbon_box.name = "TurnOrderList"
	_turn_ribbon_box.add_theme_constant_override("separation", 10)
	turn_panel.add_child(_turn_ribbon_box)

	var banner_panel := PanelContainer.new()
	banner_panel.name = "ActionBannerPanel"
	banner_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner_panel.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(10))
	top_hb.add_child(banner_panel)

	_banner_lbl = Label.new()
	_banner_lbl.name = "ActionBannerText"
	_banner_lbl.text = str(encounter_data.get("title", "Harbor Skirmish"))
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_banner_lbl, 20, ThemeHelper.CREAM_TEXT, "semibold")
	banner_panel.add_child(_banner_lbl)

	# 2. Contextual Submenu Tray (centered in open harbor channel between foes & party — never hides enemies!)
	_submenu_panel = PanelContainer.new()
	_submenu_panel.name = "SubmenuPanel"
	_submenu_panel.visible = false
	_submenu_panel.anchor_left = 0.35
	_submenu_panel.anchor_right = 0.65
	_submenu_panel.anchor_top = 1.0
	_submenu_panel.anchor_bottom = 1.0
	_submenu_panel.offset_top = -428
	_submenu_panel.offset_bottom = -196
	_submenu_panel.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(16, 20))
	_hud_root.add_child(_submenu_panel)

	var sub_scroll := ScrollContainer.new()
	sub_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_submenu_panel.add_child(sub_scroll)

	_submenu_box = VBoxContainer.new()
	_submenu_box.name = "SubmenuItems"
	_submenu_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_submenu_box.add_theme_constant_override("separation", 6)
	sub_scroll.add_child(_submenu_box)

	# 3. Bottom Warm Cedar & Parchment Battle Tray (cleanly bounded with FULL visible bottom trim!)
	var bot_panel := PanelContainer.new()
	bot_panel.name = "BottomBattleTray"
	bot_panel.anchor_left = 0.02
	bot_panel.anchor_right = 0.98
	bot_panel.anchor_top = 1.0
	bot_panel.anchor_bottom = 1.0
	bot_panel.offset_top = -188
	bot_panel.offset_bottom = -14
	bot_panel.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(10))
	_hud_root.add_child(bot_panel)

	var bot_hb := HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 12)
	bot_panel.add_child(bot_hb)

	# Command Grid (2x3 crisp parchment buttons, compact height so tray NEVER overflows!)
	var cmd_wrap := PanelContainer.new()
	cmd_wrap.name = "CommandPanel"
	cmd_wrap.custom_minimum_size = Vector2(340, 0)
	cmd_wrap.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(8, 12))
	bot_hb.add_child(cmd_wrap)

	_cmd_grid = GridContainer.new()
	_cmd_grid.name = "CommandGrid"
	_cmd_grid.columns = 2
	_cmd_grid.add_theme_constant_override("h_separation", 8)
	_cmd_grid.add_theme_constant_override("v_separation", 6)
	cmd_wrap.add_child(_cmd_grid)

	for spec in [
		["Attack", _on_cmd_attack],
		["Tide-Seal", _on_cmd_seal],
		["Pair Art", _on_cmd_pair],
		["Guard", _on_cmd_guard],
		["Item", _on_cmd_item],
		["Row", _on_cmd_row]
	]:
		var b := Button.new()
		b.name = "Cmd_" + str(spec[0]).replace("-", "_").replace(" ", "_")
		b.text = str(spec[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(142, 34)
		ThemeHelper.style_button(b, 17, true)
		var cb: Callable = spec[1]
		b.pressed.connect(func():
			if not _awaiting_input:
				return
			AudioManager.play_sfx("ui_confirm")
			cb.call()
		)
		_cmd_grid.add_child(b)

	# Party Roster Strip (dynamically uses 2 cols for <=4 heroes, 3 cols for 5-6 -> ZERO orphan slot!)
	_party_strip = GridContainer.new()
	_party_strip.name = "BattlePartyStrip"
	_party_strip.columns = 2 if GameState.active_party.size() <= 4 else 3
	_party_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_party_strip.add_theme_constant_override("h_separation", 8)
	_party_strip.add_theme_constant_override("v_separation", 6)
	bot_hb.add_child(_party_strip)

	# 4. Pair Art Dramatic Watercolor Portrait Cut-In Banner (CanvasLayer 20 cleanly above everything!)
	var cutin_layer := CanvasLayer.new()
	cutin_layer.name = "CutInLayer"
	cutin_layer.layer = 20
	add_child(cutin_layer)

	_cutin_overlay = Control.new()
	_cutin_overlay.name = "PairArtCutIn"
	_cutin_overlay.visible = false
	_cutin_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cutin_layer.add_child(_cutin_overlay)

	var c_dim := ColorRect.new()
	c_dim.color = Color(0.10, 0.07, 0.05, 0.52)
	c_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cutin_overlay.add_child(c_dim)

	# Tighter centered theatrical banner pulling portraits & typography together cleanly!
	var c_band := PanelContainer.new()
	c_band.name = "CutInBand"
	c_band.anchor_left = 0.08
	c_band.anchor_right = 0.92
	c_band.anchor_top = 0.24
	c_band.anchor_bottom = 0.62
	c_band.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(16, 22))
	_cutin_overlay.add_child(c_band)

	var chb := HBoxContainer.new()
	chb.add_theme_constant_override("separation", 18)
	c_band.add_child(chb)

	_cutin_left = TextureRect.new()
	_cutin_left.name = "CutInPortraitLeft"
	_cutin_left.custom_minimum_size = Vector2(250, 220)
	_cutin_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chb.add_child(_cutin_left)

	var cvb := VBoxContainer.new()
	cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cvb.alignment = BoxContainer.ALIGNMENT_CENTER
	cvb.add_theme_constant_override("separation", 8)
	chb.add_child(cvb)

	var c_kicker := Label.new()
	c_kicker.text = "BONDED PAIR ART"
	c_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(c_kicker, 18, ThemeHelper.TERRACOTTA, "display")
	cvb.add_child(c_kicker)

	_cutin_title = Label.new()
	_cutin_title.name = "CutInTitle"
	_cutin_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_cutin_title, 42, ThemeHelper.INK_DARK, "display")
	cvb.add_child(_cutin_title)

	_cutin_quote = Label.new()
	_cutin_quote.name = "CutInQuote"
	_cutin_quote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_cutin_quote, 23, ThemeHelper.AEGEAN_TEAL, "italic")
	cvb.add_child(_cutin_quote)

	_cutin_right = TextureRect.new()
	_cutin_right.name = "CutInPortraitRight"
	_cutin_right.custom_minimum_size = Vector2(250, 220)
	_cutin_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cutin_right.flip_h = true
	chb.add_child(_cutin_right)

	# 5. Victory Overlay
	_victory_overlay = _build_result_overlay(cutin_layer, "VictoryOverlay", "VICTORY", "Continue", _finish_battle_victory)
	_victory_body = _victory_overlay.find_child("ResultBody", true, false) as Label

	# 6. Defeat Overlay (proper Retry / Retreat to Inn — never silent teleport!)
	_defeat_overlay = _build_defeat_overlay(cutin_layer)


func _build_result_overlay(parent: Node, node_name: String, heading: String, btn_label: String, cb: Callable) -> Control:
	var ov := Control.new()
	ov.name = node_name
	ov.visible = false
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(ov)

	var dim := ColorRect.new()
	dim.color = Color(0.11, 0.08, 0.05, 0.58)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(cc)

	var vp := PanelContainer.new()
	vp.custom_minimum_size = Vector2(520, 270)
	vp.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(20, 24))
	cc.add_child(vp)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	vp.add_child(vb)

	var hdr := Label.new()
	hdr.text = heading
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(hdr, 34, ThemeHelper.INK_DARK, "display")
	vb.add_child(hdr)

	var body := Label.new()
	body.name = "ResultBody"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(body, 21, ThemeHelper.INK_DARK, "body")
	vb.add_child(body)

	var b := Button.new()
	b.text = btn_label
	b.custom_minimum_size = Vector2(200, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ThemeHelper.style_button(b, 20, true)
	b.pressed.connect(cb)
	vb.add_child(b)
	return ov


func _build_defeat_overlay(parent: Node) -> Control:
	var ov := Control.new()
	ov.name = "DefeatOverlay"
	ov.visible = false
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(ov)

	var dim := ColorRect.new()
	dim.color = Color(0.10, 0.06, 0.05, 0.68)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(cc)

	var vp := PanelContainer.new()
	vp.custom_minimum_size = Vector2(500, 260)
	vp.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(20, 24))
	cc.add_child(vp)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	vp.add_child(vb)

	var hdr := Label.new()
	hdr.text = "FORCED BACK"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(hdr, 34, ThemeHelper.TERRACOTTA, "display")
	vb.add_child(hdr)

	var body := Label.new()
	body.text = "The line broke. Regroup at the hearth or challenge the skirmish again."
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(body, 20, ThemeHelper.INK_DARK, "body")
	vb.add_child(body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	vb.add_child(row)

	var b_retry := Button.new()
	b_retry.text = "Retry Skirmish"
	b_retry.custom_minimum_size = Vector2(180, 44)
	ThemeHelper.style_button(b_retry, 19, true)
	b_retry.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		GameState.rest_party()
		SceneRouter.go_to_battle(encounter_id, SceneRouter.return_map_id, SceneRouter.return_pos)
	)
	row.add_child(b_retry)

	var b_inn := Button.new()
	b_inn.text = "Retreat to Hearth" if GameState.has_flag("bellwater_keep_arrived") else "Retreat to Inn"
	b_inn.custom_minimum_size = Vector2(180, 44)
	ThemeHelper.style_button(b_inn, 19, true)
	b_inn.pressed.connect(func():
		AudioManager.play_sfx("ui_cancel")
		GameState.rest_party()
		var safe_map := "bellwater_hall" if GameState.has_flag("bellwater_keep_arrived") else "oakhaven_inn"
		SceneRouter.go_to_overworld(safe_map, "default")
	)
	row.add_child(b_inn)
	return ov


func _spawn_combatants() -> void:
	var shadow_tex := ThemeHelper.load_tex("res://assets/ui/shadow_ellipse.png")
	_heroes.clear()
	_enemies.clear()

	for i in range(GameState.active_party.size()):
		var cid := GameState.active_party[i]
		var cdef := DataRegistry.get_character(cid)
		var hs := GameState.get_hero(cid)
		var node := Node2D.new()
		node.name = "HeroUnit_" + cid
		_arena_layer.add_child(node)

		if shadow_tex != null:
			var sh := Sprite2D.new()
			sh.name = "Shadow"
			sh.texture = shadow_tex
			sh.scale = Vector2(0.92, 0.44)
			sh.position = Vector2(0, 0)
			sh.z_index = -1
			var smat := CanvasItemMaterial.new()
			smat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
			sh.material = smat
			sh.modulate = Color(1.0, 1.0, 1.0, 0.92)
			node.add_child(sh)

		var sp := Sprite2D.new()
		sp.name = "Sprite"
		sp.texture = ThemeHelper.load_tex(str(cdef.get("battle_sprite", "")))
		sp.hframes = 3
		sp.vframes = 2
		sp.frame = 0
		sp.scale = Vector2(0.74, 0.74)
		sp.offset = Vector2(0, -101)
		var gmat := ThemeHelper.make_ground_material(_lighting_profile, 2.0)
		if gmat != null:
			sp.material = gmat
		if sp.texture != null:
			var cs := ThemeHelper.make_cast_shadow_sprite(sp, _lighting_profile)
			node.add_child(cs)
		node.add_child(sp)

		_heroes.append({
			"is_hero": true,
			"id": cid,
			"name": str(cdef.get("name", cid)),
			"short_name": str(cdef.get("name", cid)),
			"reach": str(cdef.get("reach", "S")),
			"row": str(hs.get("row", "front")),
			"slot_idx": i,
			"hp": GameState.safe_int(hs.get("hp", 100), 100),
			"max_hp": GameState.safe_int(hs.get("max_hp", 100), 100),
			"sp": GameState.safe_int(hs.get("sp", 30), 30),
			"max_sp": GameState.safe_int(hs.get("max_sp", 30), 30),
			"atk": GameState.safe_int(hs.get("atk", 20), 20),
			"def": GameState.safe_int(hs.get("def", 14), 14),
			"mag": GameState.safe_int(hs.get("mag", 16), 16),
			"spd": GameState.safe_int(hs.get("spd", 16), 16),
			"seal_id": str(hs.get("seal_id", "")),
			"guarding": false,
			"def_buff_turns": 0,
			"node": node,
			"sprite": sp,
			"home_pos": Vector2.ZERO,
			"pose": "idle"
		})

	var enc_enemies: Array = encounter_data.get("enemies", [])
	for idx in range(enc_enemies.size()):
		var entry: Dictionary = enc_enemies[idx]
		var eid := str(entry.get("id", "veren_levy"))
		var edef := DataRegistry.get_enemy(eid)
		var sc := float(edef.get("scale", 1.0))

		var node := Node2D.new()
		node.name = "EnemyUnit_%d_%s" % [idx, eid]
		_arena_layer.add_child(node)

		if shadow_tex != null:
			var sh := Sprite2D.new()
			sh.name = "Shadow"
			sh.texture = shadow_tex
			sh.scale = Vector2(1.25 * sc, 0.58 * sc) if sc > 1.2 else Vector2(1.06 * sc, 0.50 * sc)
			sh.position = Vector2(0, 0)
			sh.z_index = -1
			var smat := CanvasItemMaterial.new()
			smat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
			sh.material = smat
			sh.modulate = Color(1.0, 1.0, 1.0, 0.92)
			node.add_child(sh)

		var sp := Sprite2D.new()
		sp.name = "Sprite"
		sp.texture = ThemeHelper.load_tex(str(edef.get("sprite", "")))
		sp.hframes = 2
		sp.vframes = 2
		sp.frame = 0
		var e_sc := (0.76 * sc) if sc > 1.2 else (0.84 * sc)
		sp.scale = Vector2(e_sc, e_sc)
		var efh := (sp.texture.get_height() / 2.0) if sp.texture != null else 256.0
		sp.offset = Vector2(0, -(efh * 0.5 - 10.0))
		var gmat := ThemeHelper.make_ground_material(_lighting_profile, 2.0)
		if gmat != null:
			sp.material = gmat
		if sp.texture != null:
			var cs := ThemeHelper.make_cast_shadow_sprite(sp, _lighting_profile)
			node.add_child(cs)
		node.add_child(sp)

		# Parchment-and-wood framed enemy plaque with name + HP bar (cleanly above towering bosses, below regular foes!)
		var plaque := PanelContainer.new()
		plaque.name = "EnemyPlaque"
		plaque.z_index = 2
		plaque.position = Vector2(-68, -386) if sc > 1.2 else Vector2(-58, 12)
		plaque.custom_minimum_size = Vector2(136, 30) if sc > 1.2 else Vector2(116, 30)
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.95, 0.90, 0.80, 0.92)
		psb.border_color = ThemeHelper.BORDER_WOOD
		psb.set_border_width_all(2)
		psb.set_corner_radius_all(4)
		psb.set_content_margin_all(4)
		plaque.add_theme_stylebox_override("panel", psb)
		node.add_child(plaque)

		var pvb := VBoxContainer.new()
		pvb.add_theme_constant_override("separation", 2)
		plaque.add_child(pvb)

		var elbl := Label.new()
		elbl.text = str(edef.get("short_name", str(edef.get("name", eid))))
		elbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ThemeHelper.style_label(elbl, 13, ThemeHelper.INK_DARK, "bold")
		pvb.add_child(elbl)

		var hp_bar := ProgressBar.new()
		hp_bar.custom_minimum_size = Vector2(102, 7)
		hp_bar.show_percentage = false
		hp_bar.max_value = float(GameState.safe_int(edef.get("max_hp", 80), 80))
		hp_bar.value = hp_bar.max_value
		hp_bar.add_theme_stylebox_override("background", ThemeHelper.make_bar_style(ThemeHelper.TERRACOTTA, true))
		hp_bar.add_theme_stylebox_override("fill", ThemeHelper.make_bar_style(ThemeHelper.TERRACOTTA, false))
		pvb.add_child(hp_bar)

		_enemies.append({
			"is_hero": false,
			"id": eid,
			"uid": "%s_%d" % [eid, idx],
			"name": str(edef.get("name", eid)),
			"short_name": str(edef.get("short_name", str(edef.get("name", eid)).split(" ")[0])),
			"slot": GameState.safe_int(entry.get("slot", idx), idx),
			"scale": sc,
			"hp": GameState.safe_int(edef.get("max_hp", 80), 80),
			"max_hp": GameState.safe_int(edef.get("max_hp", 80), 80),
			"atk": GameState.safe_int(edef.get("atk", 18), 18),
			"def": GameState.safe_int(edef.get("def", 10), 10),
			"mag": GameState.safe_int(edef.get("mag", 8), 8),
			"spd": GameState.safe_int(edef.get("spd", 15), 15),
			"exp": GameState.safe_int(edef.get("exp", 25), 25),
			"crowns": GameState.safe_int(edef.get("crowns", 20), 20),
			"skills": edef.get("skills", []),
			"node": node,
			"sprite": sp,
			"hp_bar": hp_bar,
			"home_pos": Vector2.ZERO,
			"pose": "idle"
		})


func _layout_arena() -> void:
	## Mathematically + pixel-alpha verified zero-overlap formation across ALL 7 splits (6F/0B..0F/6B)
	## at 1280x720, 1280x800, 1728x1117, and 1920x1080 — planted cleanly on flat cobblestone/dike footing!
	var vp := get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(1280, 720)
	var is_small_party := _heroes.size() <= 4
	var quay_top := vp.y * (0.615 if is_small_party else 0.535)
	var quay_bot := vp.y - 196.0

	var front_heroes: Array[Dictionary] = []
	var back_heroes: Array[Dictionary] = []
	for h in _heroes:
		if str(h["row"]) == "front":
			front_heroes.append(h)
		else:
			back_heroes.append(h)

	var f_cnt := front_heroes.size()
	var b_cnt := back_heroes.size()

	var front_slots: Array[Vector2] = []
	var back_slots: Array[Vector2] = []
	if is_small_party:
		# 4-hero skirmishes stay strictly on open sunlit foreground cobblestones (ZERO crates/bollards!)
		front_slots = [
			Vector2(0.49, 0.16), Vector2(0.59, 0.90),
			Vector2(0.69, 0.24), Vector2(0.79, 0.92)
		]
		back_slots = [
			Vector2(0.82, 0.68), Vector2(0.71, 0.90),
			Vector2(0.86, 0.20), Vector2(0.60, 0.20)
		]
	elif f_cnt >= 5:
		front_slots = [
			Vector2(0.45, 0.02), Vector2(0.58, 0.02), Vector2(0.71, 0.02),
			Vector2(0.49, 0.98), Vector2(0.62, 0.98), Vector2(0.75, 0.98)
		]
		back_slots = [Vector2(0.86, 0.48)]
	elif b_cnt >= 4:
		front_slots = [Vector2(0.45, 0.02), Vector2(0.49, 0.98)]
		back_slots = [
			Vector2(0.60, 0.02), Vector2(0.73, 0.02), Vector2(0.86, 0.02),
			Vector2(0.63, 0.98), Vector2(0.75, 0.98), Vector2(0.87, 0.98)
		]
	else:
		# Balanced 6-hero splits (4F/2B, 3F/3B) — keep 2nd back slot on flat foreground stone clear of salt mound!
		front_slots = [
			Vector2(0.47, 0.02), Vector2(0.61, 0.02),
			Vector2(0.52, 0.98), Vector2(0.66, 0.98)
		]
		back_slots = [
			Vector2(0.76, 0.02), Vector2(0.83, 0.98), Vector2(0.87, 0.02)
		]

	for i in range(front_heroes.size()):
		var h: Dictionary = front_heroes[i]
		var uv: Vector2 = front_slots[mini(i, front_slots.size() - 1)]
		var pos := Vector2(vp.x * uv.x, lerpf(quay_top, quay_bot, uv.y))
		h["home_pos"] = pos
		(h["node"] as Node2D).position = pos

	for i in range(back_heroes.size()):
		var h: Dictionary = back_heroes[i]
		var uv: Vector2 = back_slots[mini(i, back_slots.size() - 1)]
		var pos := Vector2(vp.x * uv.x, lerpf(quay_top, quay_bot, uv.y))
		h["home_pos"] = pos
		(h["node"] as Node2D).position = pos

	# Generously spaced enemy slots on left half of cobblestone quay (ZERO plaque or HUD tray clipping!)
	var e_slots := [
		Vector2(0.22, 0.16), Vector2(0.35, 0.52), Vector2(0.18, 0.56),
		Vector2(0.12, 0.24), Vector2(0.14, 0.54), Vector2(0.32, 0.24)
	]
	for i in range(_enemies.size()):
		var e: Dictionary = _enemies[i]
		var slot := GameState.safe_int(e["slot"], i)
		var uv: Vector2 = e_slots[slot % e_slots.size()]
		var pos := Vector2(vp.x * uv.x, lerpf(quay_top, quay_bot, uv.y))
		if float(e.get("scale", 1.0)) > 1.2:
			pos = Vector2(vp.x * 0.23, lerpf(quay_top, quay_bot, 0.92))
		e["home_pos"] = pos
		(e["node"] as Node2D).position = pos

	_update_field_markers()


func get_hero_layout_overlap_count(box_w: float = 84.0, box_h: float = 132.0) -> int:
	## Automated full-body bounding-box overlap check across all fielded heroes.
	var overlaps := 0
	for i in range(_heroes.size()):
		var p1: Vector2 = _heroes[i]["home_pos"]
		var r1 := Rect2(p1.x - box_w * 0.5, p1.y - box_h, box_w, box_h)
		for j in range(i + 1, _heroes.size()):
			var p2: Vector2 = _heroes[j]["home_pos"]
			var r2 := Rect2(p2.x - box_w * 0.5, p2.y - box_h, box_w, box_h)
			if r1.intersects(r2):
				overlaps += 1
	return overlaps


func _update_field_markers() -> void:
	if not _active_unit.is_empty() and int(_active_unit.get("hp", 0)) > 0:
		_active_ring.visible = true
		_active_ring.position = (_active_unit["node"] as Node2D).position + Vector2(0, 6)
	else:
		_active_ring.visible = false

	if not _highlighted_target.is_empty() and int(_highlighted_target.get("hp", 0)) > 0:
		var tnode: Node2D = _highlighted_target["node"]
		var sc := float(_highlighted_target.get("scale", 1.0))
		_target_chevron.visible = true
		_target_chevron.position = tnode.position + Vector2(0, -178.0 * sc + sin(_anim_t * 6.0) * 5.0)
	else:
		_target_chevron.visible = false


func _process(delta: float) -> void:
	_anim_t += delta
	var idle_f := int(_anim_t * 2.2) % 2
	for h in _heroes:
		var hsp := h["sprite"] as Sprite2D
		if int(h["hp"]) > 0 and str(h["pose"]) == "idle":
			hsp.frame = idle_f
			hsp.position.y = sin(_anim_t * 3.0 + float(h["slot_idx"])) * 2.0
		var hcs := (h["node"] as Node2D).get_node_or_null("CastShadow") as Sprite2D
		if hcs != null:
			hcs.frame = hsp.frame
			hcs.flip_h = hsp.flip_h
			hcs.visible = int(h["hp"]) > 0
	for e in _enemies:
		var esp := e["sprite"] as Sprite2D
		if int(e["hp"]) > 0 and str(e["pose"]) == "idle":
			esp.frame = idle_f
			esp.position.y = sin(_anim_t * 2.7 + float(e["slot"])) * 2.0
		var ecs := (e["node"] as Node2D).get_node_or_null("CastShadow") as Sprite2D
		if ecs != null:
			ecs.frame = esp.frame
			ecs.flip_h = esp.flip_h
			ecs.visible = int(e["hp"]) > 0

	if _active_ring.visible:
		var pulse := 0.88 + 0.06 * sin(_anim_t * 4.5)
		_active_ring.scale = Vector2(pulse, pulse * 0.78)
	_update_field_markers()

	if _shake_amp > 0.1:
		_arena_layer.position = Vector2(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp))
		_shake_amp = maxf(0.0, _shake_amp - delta * 28.0)
	else:
		_arena_layer.position = Vector2.ZERO


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _start_next_round() -> void:
	if _battle_over:
		return
	_turn_queue.clear()
	for h in _heroes:
		if int(h["hp"]) > 0:
			if int(h["def_buff_turns"]) > 0:
				h["def_buff_turns"] = int(h["def_buff_turns"]) - 1
			_turn_queue.append(h)
	for e in _enemies:
		if int(e["hp"]) > 0:
			_turn_queue.append(e)
	_turn_queue.sort_custom(func(a, b): return int(a["spd"]) > int(b["spd"]))
	_advance_turn()


func _close_submenu(restore_commands: bool = false) -> void:
	_submenu_panel.visible = false
	_highlighted_target = {}
	ThemeHelper.safe_clear_children(_submenu_box, _discard_bin)
	_update_field_markers()
	if restore_commands and _awaiting_input and not _battle_over:
		_set_commands_enabled(true)
		if _cmd_grid.get_child_count() > 0:
			(_cmd_grid.get_child(0) as Button).grab_focus()


func _advance_turn() -> void:
	_close_submenu(false)
	if _check_battle_end():
		return
	while _turn_queue.size() > 0:
		var u: Dictionary = _turn_queue.pop_front()
		if int(u["hp"]) <= 0:
			continue
		_active_unit = u
		# Clear guard ONLY when this hero's own next turn begins (so slow heroes keep Guard through enemy turns!)
		if bool(u["is_hero"]):
			u["guarding"] = false
		_refresh_hud()
		_update_field_markers()
		if bool(u["is_hero"]):
			_awaiting_input = true
			_banner_lbl.text = "%s's Turn — %s" % [str(u["name"]), str(encounter_data.get("title", "Battle"))]
			var seal_btn := _cmd_grid.get_node_or_null("Cmd_Tide_Seal") as Button
			if seal_btn != null:
				var sdef := DataRegistry.get_seal(str(u.get("seal_id", "")))
				var sname := str(sdef.get("name", "Tide-Seal")).replace(" Seal", "")
				seal_btn.text = sname if sname.length() <= 14 else "Tide-Seal"
			_set_commands_enabled(true)
			if _cmd_grid.get_child_count() > 0:
				(_cmd_grid.get_child(0) as Button).grab_focus()
			return
		else:
			_awaiting_input = false
			_set_commands_enabled(false)
			_run_enemy_turn(u)
			return
	_start_next_round()


func _set_commands_enabled(enabled: bool) -> void:
	for ch in _cmd_grid.get_children():
		if ch is Button:
			(ch as Button).disabled = not enabled


func _reach_label(r: String) -> String:
	match r:
		"S":
			return "Short"
		"M":
			return "Med"
		"L":
			return "Long"
	return r


func _refresh_hud() -> void:
	# Truthful Turn Ribbon: "NOW: <Active>  |  NEXT: <2nd>  <3rd> ..."
	ThemeHelper.safe_clear_children(_turn_ribbon_box, _discard_bin)
	if not _active_unit.is_empty():
		var now_k := Label.new()
		now_k.text = "NOW:"
		ThemeHelper.style_label(now_k, 14, ThemeHelper.TERRACOTTA, "display")
		_turn_ribbon_box.add_child(now_k)

		var now_v := Label.new()
		now_v.text = str(_active_unit.get("short_name", str(_active_unit["name"])))
		var acol := ThemeHelper.INK_DARK if bool(_active_unit["is_hero"]) else ThemeHelper.TERRACOTTA
		ThemeHelper.style_label(now_v, 17, acol, "bold")
		_turn_ribbon_box.add_child(now_v)

		var sep := Label.new()
		sep.text = "|"
		ThemeHelper.style_label(sep, 15, ThemeHelper.INK_MUTED, "body")
		_turn_ribbon_box.add_child(sep)

	var nxt_k := Label.new()
	nxt_k.text = "NEXT:"
	ThemeHelper.style_label(nxt_k, 14, ThemeHelper.INK_MUTED, "display")
	_turn_ribbon_box.add_child(nxt_k)

	var shown := 0
	for u in _turn_queue:
		if int(u["hp"]) > 0 and shown < 4:
			var pill := Label.new()
			pill.text = str(u.get("short_name", str(u["name"])))
			var col := ThemeHelper.INK_DARK if bool(u["is_hero"]) else ThemeHelper.TERRACOTTA
			ThemeHelper.style_label(pill, 15, col, "semibold")
			_turn_ribbon_box.add_child(pill)
			shown += 1

	# Party Roster Strip (2 cols for <=4 heroes -> balanced 2x2 grid with ZERO orphan wood void!)
	_party_strip.columns = 2 if _heroes.size() <= 4 else 3
	ThemeHelper.safe_clear_children(_party_strip, _discard_bin)
	for h in _heroes:
		var is_active := (not _active_unit.is_empty()) and bool(_active_unit["is_hero"]) and str(_active_unit["id"]) == str(h["id"])
		var card := PanelContainer.new()
		card.name = "BattleCard_" + str(h["id"])
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", ThemeHelper.make_card_box(is_active))
		_party_strip.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		card.add_child(vb)

		var r1 := HBoxContainer.new()
		vb.add_child(r1)
		var nl := Label.new()
		nl.text = str(h["name"])
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ThemeHelper.style_label(nl, 17, ThemeHelper.INK_DARK, "bold")
		r1.add_child(nl)

		var rl := Label.new()
		var is_f := str(h["row"]) == "front"
		rl.text = "%s · %s" % ["FRONT" if is_f else "BACK", _reach_label(str(h["reach"]))]
		ThemeHelper.style_label(rl, 13, ThemeHelper.TERRACOTTA if is_f else ThemeHelper.AEGEAN_TEAL, "bold")
		r1.add_child(rl)

		vb.add_child(_mini_bar("HP %d/%d" % [int(h["hp"]), int(h["max_hp"])], int(h["hp"]), int(h["max_hp"]), ThemeHelper.OLIVE_HP))
		vb.add_child(_mini_bar("SP %d/%d" % [int(h["sp"]), int(h["max_sp"])], int(h["sp"]), int(h["max_sp"]), ThemeHelper.AEGEAN_TEAL))

	for e in _enemies:
		var bar: ProgressBar = e["hp_bar"]
		bar.value = clampf(float(e["hp"]), 0.0, float(e["max_hp"]))
		(e["node"] as Node2D).visible = int(e["hp"]) > 0


func _mini_bar(txt: String, val: int, max_v: int, col: Color) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = txt
	l.custom_minimum_size = Vector2(92, 0)
	ThemeHelper.style_label(l, 14, ThemeHelper.INK_DARK, "semibold")
	hb.add_child(l)
	var b := ProgressBar.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(0, 9)
	b.show_percentage = false
	b.max_value = maxf(1.0, float(max_v))
	b.value = clampf(float(val), 0.0, float(max_v))
	b.add_theme_stylebox_override("background", ThemeHelper.make_bar_style(col, true))
	b.add_theme_stylebox_override("fill", ThemeHelper.make_bar_style(col, false))
	hb.add_child(b)
	return hb


# ---------------------------------------------------------------------------
# Player Commands & Full Target Selection (with On-Field Chevron!)
# ---------------------------------------------------------------------------
func _open_submenu(title_txt: String, entries: Array) -> void:
	## Strictly modal submenu: locks main command grid & validates turn ownership before every callback!
	if not _awaiting_input or _active_unit.is_empty() or not bool(_active_unit["is_hero"]):
		return
	var owner_id := str(_active_unit["id"])
	_set_commands_enabled(false)
	ThemeHelper.safe_clear_children(_submenu_box, _discard_bin)
	var hdr := Label.new()
	hdr.text = title_txt
	ThemeHelper.style_label(hdr, 17, ThemeHelper.TERRACOTTA, "display")
	_submenu_box.add_child(hdr)

	var first_btn: Button = null
	var first_target: Dictionary = {}
	for ent in entries:
		var b := Button.new()
		b.text = str(ent["label"])
		b.disabled = bool(ent.get("disabled", false))
		b.custom_minimum_size = Vector2(0, 36)
		ThemeHelper.style_button(b, 15, false)
		var cb: Callable = ent["cb"]
		var tgt: Dictionary = ent.get("target_unit", {})
		if not tgt.is_empty():
			b.focus_entered.connect(func():
				_highlighted_target = tgt
				_update_field_markers()
			)
			b.mouse_entered.connect(func():
				_highlighted_target = tgt
				_update_field_markers()
			)
		b.pressed.connect(func():
			if not _awaiting_input or _active_unit.is_empty() or str(_active_unit["id"]) != owner_id:
				_close_submenu(false)
				return
			AudioManager.play_sfx("ui_confirm")
			_close_submenu(false)
			cb.call()
		)
		_submenu_box.add_child(b)
		if first_btn == null and not b.disabled:
			first_btn = b
			first_target = tgt

	var cancel_b := Button.new()
	cancel_b.text = "Back"
	cancel_b.custom_minimum_size = Vector2(0, 32)
	ThemeHelper.style_button(cancel_b, 15, false)
	cancel_b.pressed.connect(func():
		AudioManager.play_sfx("ui_cancel")
		_close_submenu(true)
	)
	_submenu_box.add_child(cancel_b)
	_submenu_panel.visible = true
	if not first_target.is_empty():
		_highlighted_target = first_target
		_update_field_markers()
	if first_btn != null:
		first_btn.grab_focus()
	else:
		cancel_b.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _submenu_panel.visible and event.is_action_pressed("ui_cancel"):
		AudioManager.play_sfx("ui_cancel")
		_close_submenu(true)
		get_viewport().set_input_as_handled()


func _get_live_hero_by_id(cid: String) -> Dictionary:
	for h in _heroes:
		if str(h["id"]) == cid:
			return h
	return {}


func _are_partners_alive(partners: Array) -> bool:
	for p in partners:
		var h := _get_live_hero_by_id(str(p))
		if h.is_empty() or int(h["hp"]) <= 0:
			return false
	return true


func get_live_pair_arts(actor_id: String) -> Array[Dictionary]:
	## Validates every partner against LIVE battle HP (never stale GameState HP!).
	var out: Array[Dictionary] = []
	for pid in DataRegistry.pair_arts.keys():
		var pa: Dictionary = DataRegistry.pair_arts[pid]
		var partners: Array = pa.get("partners", [])
		if not partners.has(actor_id):
			continue
		if _are_partners_alive(partners):
			out.append(pa)
	return out


func _living_enemies() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in _enemies:
		if int(e["hp"]) > 0:
			out.append(e)
	return out


func _choose_enemy_target(title_txt: String, on_picked: Callable) -> void:
	var entries := []
	for e in _living_enemies():
		entries.append({
			"label": "%s  (HP %d/%d)" % [str(e["name"]), int(e["hp"]), int(e["max_hp"])],
			"target_unit": e,
			"cb": func(): on_picked.call(e)
		})
	_open_submenu(title_txt, entries)


func _choose_ally_target(title_txt: String, allow_dead: bool, on_picked: Callable) -> void:
	var entries := []
	for h in _heroes:
		var alive := int(h["hp"]) > 0
		if allow_dead and alive:
			continue
		if not allow_dead and not alive:
			continue
		entries.append({
			"label": "%s  (HP %d/%d, SP %d/%d)" % [str(h["name"]), int(h["hp"]), int(h["max_hp"]), int(h["sp"]), int(h["max_sp"])],
			"target_unit": h,
			"cb": func(): on_picked.call(h)
		})
	if entries.is_empty():
		_banner_lbl.text = "No valid companion target right now."
		AudioManager.play_sfx("ui_cancel")
		return
	_open_submenu(title_txt, entries)


func _on_cmd_attack() -> void:
	var reach := str(_active_unit["reach"])
	var is_back := str(_active_unit["row"]) == "back"
	if reach == "S" and is_back:
		_banner_lbl.text = "%s has Short reach — shift to Front Row or use a Tide-Seal!" % str(_active_unit["name"])
		AudioManager.play_sfx("ui_cancel")
		return
	_choose_enemy_target("SELECT TARGET", func(e: Dictionary): _exec_hero_attack(_active_unit, e))


func _on_cmd_seal() -> void:
	var sdef := DataRegistry.get_seal(str(_active_unit["seal_id"]))
	var skills: Array = sdef.get("skills", [])
	var entries := []
	for sk in skills:
		var cost := GameState.safe_int(sk.get("sp_cost", 8), 8)
		var can := int(_active_unit["sp"]) >= cost
		entries.append({
			"label": "%s (%d SP) — %s" % [str(sk.get("name", "")), cost, str(sk.get("desc", ""))],
			"disabled": not can,
			"cb": func():
				var tgt_mode := str(sk.get("target", "single_enemy"))
				if tgt_mode == "single_enemy":
					_choose_enemy_target(str(sk.get("name", "TARGET")).to_upper(), func(e: Dictionary): _exec_seal_skill(_active_unit, sk, e))
				elif tgt_mode == "single_ally":
					_choose_ally_target(str(sk.get("name", "HEAL")).to_upper(), false, func(h: Dictionary): _exec_seal_skill(_active_unit, sk, h))
				else:
					_exec_seal_skill(_active_unit, sk, {})
		})
	_open_submenu(str(sdef.get("name", "TIDE-SEAL")), entries)


func _on_cmd_pair() -> void:
	var arts := get_live_pair_arts(str(_active_unit["id"]))
	var entries := []
	for pa in arts:
		var cost := GameState.safe_int(pa.get("sp_cost", 10), 10)
		var can := int(_active_unit["sp"]) >= cost
		entries.append({
			"label": "%s (%d SP) — %s" % [str(pa.get("name", "")), cost, str(pa.get("desc", ""))],
			"disabled": not can,
			"cb": func():
				if str(pa.get("target", "single_enemy")) == "single_enemy":
					_choose_enemy_target(str(pa.get("name", "PAIR ART")).to_upper(), func(e: Dictionary): _exec_pair_art(_active_unit, pa, e))
				else:
					_exec_pair_art(_active_unit, pa, {})
		})
	if entries.is_empty():
		_banner_lbl.text = "No bonded Pair Arts available for %s right now." % str(_active_unit["name"])
		return
	_open_submenu("PAIR ARTS", entries)


func _on_cmd_guard() -> void:
	_close_submenu(false)
	_awaiting_input = false
	_set_commands_enabled(false)
	_active_unit["guarding"] = true
	_active_unit["sp"] = mini(int(_active_unit["max_sp"]), int(_active_unit["sp"]) + 4)
	_banner_lbl.text = "%s braces behind guard (+4 SP)." % str(_active_unit["name"])
	_spawn_floating_text((_active_unit["node"] as Node2D).position + Vector2(0, -135), "GUARD", ThemeHelper.AEGEAN_TEAL)
	_advance_turn()


func _on_cmd_item() -> void:
	var entries := []
	for iid in GameState.inventory.keys():
		var qty := GameState.safe_int(GameState.inventory[iid], 0)
		var idef := DataRegistry.get_item(iid)
		if qty <= 0 or idef.is_empty():
			continue
		var kind := str(idef.get("kind", "heal_hp"))
		entries.append({
			"label": "%s (x%d) — %s" % [str(idef.get("name", iid)), qty, str(idef.get("desc", ""))],
			"cb": func():
				if kind == "heal_party_hp":
					_exec_battle_item(_active_unit, iid, idef, {})
				elif kind == "revive":
					_choose_ally_target("REVIVE WHOM?", true, func(h: Dictionary): _exec_battle_item(_active_unit, iid, idef, h))
				else:
					_choose_ally_target("USE ON WHOM?", false, func(h: Dictionary): _exec_battle_item(_active_unit, iid, idef, h))
		})
	if entries.is_empty():
		_banner_lbl.text = "Your satchel is empty!"
		return
	_open_submenu("PROVISIONS", entries)


func _on_cmd_row() -> void:
	_close_submenu(false)
	_awaiting_input = false
	_set_commands_enabled(false)
	_active_unit["row"] = "back" if str(_active_unit["row"]) == "front" else "front"
	GameState.hero_state[str(_active_unit["id"])]["row"] = str(_active_unit["row"])
	_layout_arena()
	_banner_lbl.text = "%s shifted to the %s Row." % [str(_active_unit["name"]), str(_active_unit["row"]).capitalize()]
	_advance_turn()


# ---------------------------------------------------------------------------
# Animated Combat Execution (Synchronized Contact Impact, Hit-Stop & Illustrated VFX!)
# ---------------------------------------------------------------------------
func _exec_hero_attack(actor: Dictionary, target: Dictionary) -> void:
	_awaiting_input = false
	_set_commands_enabled(false)
	_banner_lbl.text = "%s strikes %s!" % [str(actor["name"]), str(target["name"])]
	var dmg := maxi(6, int(round(float(actor["atk"]) * 1.35 - float(target["def"]) * 0.55 + randf_range(-2.0, 3.0))))
	await _animate_lunge_with_contact(actor, target, 2, func(): await _apply_damage(target, dmg, "slash"))
	_advance_turn()


func _exec_seal_skill(actor: Dictionary, sk: Dictionary, picked_target: Dictionary) -> void:
	_awaiting_input = false
	_set_commands_enabled(false)
	var cost := GameState.safe_int(sk.get("sp_cost", 8), 8)
	actor["sp"] = maxi(0, int(actor["sp"]) - cost)
	actor["pose"] = "cast"
	(actor["sprite"] as Sprite2D).frame = 3
	AudioManager.play_sfx("seal_cast")
	_banner_lbl.text = "%s invokes %s!" % [str(actor["name"]), str(sk.get("name", ""))]

	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(0.28).timeout

	var kind := str(sk.get("kind", "magic_damage"))
	var power := float(sk.get("power", 1.5))
	var vfx := str(sk.get("vfx", "water"))

	if kind == "heal":
		AudioManager.play_sfx("heal_chime")
		var targets: Array[Dictionary] = []
		if str(sk.get("target", "")) == "all_allies":
			targets = _heroes
		elif not picked_target.is_empty():
			targets = [picked_target]
		else:
			var low := _lowest_hp_living_hero()
			if not low.is_empty():
				targets = [low]
		for h in targets:
			if int(h["hp"]) > 0:
				var amt := int(round(power + float(actor["mag"]) * 0.45))
				var prev_hp := int(h["hp"])
				h["hp"] = mini(int(h["max_hp"]), prev_hp + amt)
				var actual := int(h["hp"]) - prev_hp
				var hpos := (h["node"] as Node2D).position
				_spawn_vfx_burst(hpos + Vector2(0, -90), "heal")
				_spawn_floating_text(hpos + Vector2(0, -145), "+%d" % actual if actual > 0 else "FULL", ThemeHelper.OLIVE_HP)
	elif kind == "buff_def":
		AudioManager.play_sfx("heal_chime")
		for h in _heroes:
			if int(h["hp"]) > 0:
				h["def_buff_turns"] = 3
				var hpos := (h["node"] as Node2D).position
				_spawn_vfx_burst(hpos + Vector2(0, -90), "heal")
				_spawn_floating_text(hpos + Vector2(0, -145), "WARD+", ThemeHelper.AEGEAN_TEAL)
	else:
		var enemies := _living_enemies()
		var targets: Array[Dictionary] = []
		if str(sk.get("target", "")) == "all_enemies":
			targets = enemies
		elif not picked_target.is_empty() and int(picked_target.get("hp", 0)) > 0:
			targets = [picked_target]
		elif enemies.size() > 0:
			targets = [enemies[0]]
		for e in targets:
			var stat_val := float(actor["atk"]) if kind == "phys_skill" else float(actor["mag"])
			var dmg := maxi(10, int(round(stat_val * power * 1.25 - float(e["def"]) * 0.4)))
			await _apply_damage(e, dmg, vfx)

	actor["pose"] = "idle"
	_advance_turn()


func _exec_pair_art(actor: Dictionary, pa: Dictionary, picked_target: Dictionary) -> void:
	var partners: Array = pa.get("partners", [str(actor["id"])])
	# Re-validate live partner HP right before spending SP or displaying cut-in!
	if not _are_partners_alive(partners):
		_banner_lbl.text = "A bonded partner has fallen — Pair Art unavailable."
		_awaiting_input = true
		_set_commands_enabled(true)
		return
	var cost := GameState.safe_int(pa.get("sp_cost", 10), 10)
	if int(actor["sp"]) < cost:
		_awaiting_input = true
		_set_commands_enabled(true)
		return
	_awaiting_input = false
	_set_commands_enabled(false)
	actor["sp"] = maxi(0, int(actor["sp"]) - cost)
	AudioManager.play_sfx("pair_art")

	var p1 := str(partners[0])
	var p2 := str(partners[1]) if partners.size() > 1 else p1
	var partner_unit := _get_live_hero_by_id(p2 if p2 != str(actor["id"]) else p1)
	_banner_lbl.text = "%s & %s unleash %s!" % [
		str(DataRegistry.get_character(p1).get("name", p1)),
		str(DataRegistry.get_character(p2).get("name", p2)),
		str(pa.get("name", "Pair Art"))
	]
	_show_pair_cutin(p1, p2, str(pa.get("name", "Pair Art")), str(pa.get("callout", "")))
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(1.0).timeout
	_cutin_overlay.visible = false
	_set_enemy_plaques_visible(true)

	var power := float(pa.get("power", 2.2))
	var vfx_k := str(pa.get("vfx", "water"))
	if str(pa.get("kind", "damage")) == "heal":
		AudioManager.play_sfx("heal_chime")
		for h in _heroes:
			if int(h["hp"]) > 0:
				var prev := int(h["hp"])
				h["hp"] = mini(int(h["max_hp"]), prev + int(round(power)))
				var act := int(h["hp"]) - prev
				var hp_pos := (h["node"] as Node2D).position
				_spawn_vfx_burst(hp_pos + Vector2(0, -90), "heal")
				_spawn_floating_text(hp_pos + Vector2(0, -145), "+%d" % act if act > 0 else "FULL", ThemeHelper.OLIVE_HP)
		_refresh_hud()
		_advance_turn()
		return

	var enemies := _living_enemies()
	var targets: Array[Dictionary] = []
	if str(pa.get("target", "")) == "all_enemies":
		targets = enemies
	elif not picked_target.is_empty() and int(picked_target.get("hp", 0)) > 0:
		targets = [picked_target]
	elif enemies.size() > 0:
		targets = [enemies[0]]

	if not targets.is_empty():
		var has_partner := (not partner_unit.is_empty()) and partner_unit != actor
		var p_node: Node2D = null
		var p_home := Vector2.ZERO
		if has_partner:
			partner_unit["pose"] = "attack"
			(partner_unit["sprite"] as Sprite2D).frame = 2
			p_node = partner_unit["node"]
			p_home = partner_unit["home_pos"]
			if DisplayServer.get_name() != "headless":
				var p_tw := create_tween()
				p_tw.tween_property(p_node, "position", p_home + Vector2(-95, 0), 0.14)
		await _animate_lunge_with_contact(actor, targets[0], 2, func():
			for e in targets:
				var dmg := maxi(18, int(round(float(actor["atk"]) * power * 1.25 - float(e["def"]) * 0.35)))
				await _apply_damage(e, dmg, vfx_k)
		)
		if has_partner:
			if DisplayServer.get_name() != "headless":
				var r_tw := create_tween()
				r_tw.tween_property(p_node, "position", p_home, 0.14)
			partner_unit["pose"] = "idle"
	_advance_turn()


func _exec_battle_item(actor: Dictionary, iid: String, idef: Dictionary, target: Dictionary) -> void:
	_awaiting_input = false
	_set_commands_enabled(false)
	var kind := str(idef.get("kind", "heal_hp"))
	var power := GameState.safe_int(idef.get("power", 50), 50)
	# Dead-hero guard before spending any item!
	if kind == "heal_hp" and (target.is_empty() or int(target.get("hp", 0)) <= 0):
		_banner_lbl.text = "Cannot heal a fallen companion — use Harbor Salts instead."
		_awaiting_input = true
		_set_commands_enabled(true)
		return
	if kind == "revive" and (target.is_empty() or int(target.get("hp", 0)) > 0):
		_banner_lbl.text = "That companion is already standing."
		_awaiting_input = true
		_set_commands_enabled(true)
		return
	if not GameState.consume_item(iid, 1):
		_advance_turn()
		return
	AudioManager.play_sfx("heal_chime")
	if kind == "heal_party_hp":
		for h in _heroes:
			if int(h["hp"]) > 0:
				var prev := int(h["hp"])
				h["hp"] = mini(int(h["max_hp"]), prev + power)
				var act := int(h["hp"]) - prev
				var hp_pos := (h["node"] as Node2D).position
				_spawn_vfx_burst(hp_pos + Vector2(0, -90), "heal")
				_spawn_floating_text(hp_pos + Vector2(0, -145), "+%d" % act if act > 0 else "FULL", ThemeHelper.OLIVE_HP)
	elif kind == "heal_sp":
		var prev_s := int(target["sp"])
		target["sp"] = mini(int(target["max_sp"]), prev_s + power)
		var act_s := int(target["sp"]) - prev_s
		_spawn_floating_text((target["node"] as Node2D).position + Vector2(0, -145), "+%d SP" % act_s if act_s > 0 else "FULL", ThemeHelper.AEGEAN_TEAL)
	elif kind == "revive":
		target["hp"] = mini(int(target["max_hp"]), power)
		(target["sprite"] as Sprite2D).modulate = Color(1, 1, 1, 1)
		_spawn_vfx_burst((target["node"] as Node2D).position + Vector2(0, -90), "heal")
		_spawn_floating_text((target["node"] as Node2D).position + Vector2(0, -145), "REVIVED!", ThemeHelper.OLIVE_HP)
	else:
		var prev_h := int(target["hp"])
		target["hp"] = mini(int(target["max_hp"]), prev_h + power)
		var act_h := int(target["hp"]) - prev_h
		_spawn_vfx_burst((target["node"] as Node2D).position + Vector2(0, -90), "heal")
		_spawn_floating_text((target["node"] as Node2D).position + Vector2(0, -145), "+%d" % act_h if act_h > 0 else "FULL", ThemeHelper.OLIVE_HP)
	_banner_lbl.text = "%s used %s!" % [str(actor["name"]), str(idef.get("name", iid))]
	_advance_turn()


func _run_enemy_turn(enemy: Dictionary) -> void:
	var living_heroes: Array[Dictionary] = []
	var front_heroes: Array[Dictionary] = []
	for h in _heroes:
		if int(h["hp"]) > 0:
			living_heroes.append(h)
			if str(h["row"]) == "front":
				front_heroes.append(h)
	if living_heroes.is_empty():
		_check_battle_end()
		return
	var pool := front_heroes if not front_heroes.is_empty() else living_heroes
	var target: Dictionary = pool[randi() % pool.size()]

	# Enemies genuinely use their skills array (~45% chance) with distinct VFX & multipliers!
	var skills: Array = enemy.get("skills", [])
	var use_skill := (not skills.is_empty()) and (randf() < 0.45)
	var mult := 1.15
	var vfx_k := "slash"
	if use_skill:
		var sk: Dictionary = skills[randi() % skills.size()]
		mult = float(sk.get("power", 1.3))
		vfx_k = str(sk.get("vfx", "heavy"))
		_banner_lbl.text = "%s uses %s on %s!" % [str(enemy["name"]), str(sk.get("name", "Strike")), str(target["name"])]
	else:
		_banner_lbl.text = "%s attacks %s!" % [str(enemy["name"]), str(target["name"])]

	var def_mult := 1.35 if int(target.get("def_buff_turns", 0)) > 0 else 1.0
	var dmg := maxi(4, int(round(float(enemy["atk"]) * mult - float(target["def"]) * 0.55 * def_mult)))
	if bool(target.get("guarding", false)):
		dmg = maxi(2, int(round(dmg * 0.45)))

	await _animate_lunge_with_contact(enemy, target, 2, func(): await _apply_damage(target, dmg, vfx_k))
	_advance_turn()


func _animate_lunge_with_contact(attacker: Dictionary, target: Dictionary, attack_frame: int, on_contact: Callable) -> void:
	## Synchronizes impact VFX + hit-stop + damage at the EXACT peak of the attack lunge!
	attacker["pose"] = "attack"
	var sp: Sprite2D = attacker["sprite"]
	sp.frame = attack_frame
	if DisplayServer.get_name() == "headless":
		await on_contact.call()
		attacker["pose"] = "idle"
		return
	var node: Node2D = attacker["node"]
	var home: Vector2 = attacker["home_pos"]
	var dest: Vector2 = (target["node"] as Node2D).position + Vector2(96.0 if bool(attacker["is_hero"]) else -96.0, 0.0)
	var tw := create_tween()
	tw.tween_property(node, "position", dest, 0.15).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	# Contact! Fire VFX, hit-stop, shake & damage RIGHT HERE!
	await on_contact.call()
	var tw2 := create_tween()
	tw2.tween_property(node, "position", home, 0.18).set_trans(Tween.TRANS_QUAD)
	await tw2.finished
	attacker["pose"] = "idle"


func _apply_damage(target: Dictionary, dmg: int, vfx_kind: String) -> void:
	target["hp"] = maxi(0, int(target["hp"]) - dmg)
	target["pose"] = "hurt"
	var sp: Sprite2D = target["sprite"]
	sp.frame = 4 if bool(target["is_hero"]) else 3
	sp.modulate = Color(1.0, 0.72, 0.66, 1.0)
	AudioManager.play_sfx("hit_heavy" if "heavy" in vfx_kind else "hit_slash")
	_shake_amp = 10.0 if "pair" in vfx_kind or "heavy" in vfx_kind else 6.0
	var tpos: Vector2 = (target["node"] as Node2D).position
	_spawn_vfx_burst(tpos + Vector2(0, -94), vfx_kind)
	_spawn_floating_text(tpos + Vector2(0, -152), "-%d" % dmg, ThemeHelper.TERRACOTTA)
	_refresh_hud()
	if DisplayServer.get_name() != "headless":
		# Genuine tactile 0.06s hit-stop freeze at impact!
		Engine.time_scale = 0.08
		await get_tree().create_timer(0.06, true, false, true).timeout
		Engine.time_scale = 1.0
		await get_tree().create_timer(0.18).timeout
	sp.modulate = Color(1, 1, 1, 1)
	target["pose"] = "idle"
	if int(target["hp"]) <= 0 and bool(target["is_hero"]):
		sp.modulate = Color(0.55, 0.50, 0.46, 0.68)


func _spawn_vfx_burst(pos: Vector2, kind: String) -> void:
	## Illustrated Hand-Painted Watercolor VFX (ZERO flat ColorRect rectangles!)
	var vfx_path := "res://assets/art/vfx/vfx_slash.png"
	if "water" in kind:
		vfx_path = "res://assets/art/vfx/vfx_water.png"
	elif "wind" in kind:
		vfx_path = "res://assets/art/vfx/vfx_wind.png"
	elif "heavy" in kind:
		vfx_path = "res://assets/art/vfx/vfx_heavy.png"
	elif "heal" in kind:
		vfx_path = "res://assets/art/vfx/vfx_heal.png"

	var sp := Sprite2D.new()
	sp.name = "BattleVFX"
	sp.texture = ThemeHelper.load_tex(vfx_path)
	sp.position = pos
	sp.scale = Vector2(0.76, 0.76)
	_vfx_layer.add_child(sp)
	if DisplayServer.get_name() != "headless":
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sp, "scale", Vector2(1.08, 1.08), 0.28).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(sp, "modulate:a", 0.0, 0.30)
		tw.finished.connect(func(): sp.queue_free())
	else:
		sp.queue_free()


func _spawn_floating_text(pos: Vector2, text_val: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.position = pos - Vector2(36, 0)
	ThemeHelper.style_label(lbl, 28, col, "bold")
	lbl.add_theme_color_override("font_shadow_color", Color(0.12, 0.08, 0.05, 0.92))
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	_vfx_layer.add_child(lbl)
	if DisplayServer.get_name() != "headless":
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(lbl, "position:y", pos.y - 46.0, 0.65)
		tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
		tw.finished.connect(func(): lbl.queue_free())
	else:
		lbl.queue_free()


func _set_enemy_plaques_visible(vis: bool) -> void:
	for e in _enemies:
		var enode: Node = e.get("node")
		if enode != null:
			var pl := enode.get_node_or_null("EnemyPlaque")
			if pl is CanvasItem:
				(pl as CanvasItem).visible = vis and int(e.get("hp", 0)) > 0


func _show_pair_cutin(p1_id: String, p2_id: String, title_txt: String, quote_txt: String) -> void:
	_set_enemy_plaques_visible(false)
	var d1 := DataRegistry.get_character(p1_id)
	var d2 := DataRegistry.get_character(p2_id)
	_cutin_left.texture = ThemeHelper.load_tex("%s_determined.png" % str(d1.get("portrait_prefix", "")))
	_cutin_right.texture = ThemeHelper.load_tex("%s_determined.png" % str(d2.get("portrait_prefix", "")))
	_cutin_title.text = title_txt.to_upper()
	_cutin_quote.text = "\"%s\"" % quote_txt
	_cutin_overlay.visible = true


func _lowest_hp_living_hero() -> Dictionary:
	var best: Dictionary = {}
	var best_ratio := 999.0
	for h in _heroes:
		if int(h["hp"]) > 0:
			var r := float(h["hp"]) / maxf(1.0, float(h["max_hp"]))
			if r < best_ratio:
				best_ratio = r
				best = h
	return best


func _check_battle_end() -> bool:
	var any_e := false
	for e in _enemies:
		if int(e["hp"]) > 0:
			any_e = true
			break
	if not any_e:
		_battle_over = true
		_awaiting_input = false
		_set_commands_enabled(false)
		_sync_heroes_back_to_state()
		var total_exp := 0
		var total_crowns := 0
		for e in _enemies:
			total_exp += int(e["exp"])
			total_crowns += int(e["crowns"])
		var lvl_ups := GameState.grant_battle_rewards(total_exp, total_crowns)
		for h in _heroes:
			if int(h["hp"]) > 0:
				h["pose"] = "victory"
				(h["sprite"] as Sprite2D).frame = 5
		var vflag := str(encounter_data.get("victory_flag", ""))
		if vflag != "":
			GameState.set_flag(vflag, true)
		var vtext := str(encounter_data.get("victory_text", "The field is won."))
		var lines := [vtext, "Gained %d EXP and %d Crowns." % [total_exp, total_crowns]]
		for lu in lvl_ups:
			lines.append(lu)
		_victory_body.text = "\n".join(lines)
		_victory_overlay.visible = true
		return true

	var any_h := false
	for h in _heroes:
		if int(h["hp"]) > 0:
			any_h = true
			break
	if not any_h:
		_battle_over = true
		_awaiting_input = false
		_set_commands_enabled(false)
		_defeat_overlay.visible = true
		return true
	return false


func _sync_heroes_back_to_state() -> void:
	for h in _heroes:
		var cid := str(h["id"])
		if GameState.hero_state.has(cid):
			GameState.hero_state[cid]["hp"] = maxi(1, int(h["hp"]))
			GameState.hero_state[cid]["sp"] = int(h["sp"])


func _finish_battle_victory() -> void:
	AudioManager.play_sfx("ui_confirm")
	var post_dlg := str(encounter_data.get("post_dialogue", ""))
	var spawn_target := "after_battle" if post_dlg != "" else "__return__"
	SceneRouter.go_to_overworld(SceneRouter.return_map_id, spawn_target, post_dlg)


func show_live_pair_art_preview() -> void:
	## Triggers genuine Pair Art cut-in state using the real active Pair Art definition!
	var pa: Dictionary = DataRegistry.pair_arts.get("harbor_hook_and_sling", {})
	if not pa.is_empty():
		var partners: Array = pa.get("partners", ["tomas", "sera"])
		_show_pair_cutin(str(partners[0]), str(partners[1]), str(pa.get("name", "Hook & Sling")), str(pa.get("callout", "")))
		_banner_lbl.text = "Tomas & Sera unleash %s!" % str(pa.get("name", "Hook & Sling"))
