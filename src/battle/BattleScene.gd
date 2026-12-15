extends Control
## BattleScene — Crunchy, Animated 6-Hero Front/Back Row Turn-Based Combat.
## Features multi-frame sprites (idle/lunge/cast/hurt/victory), soft elliptical contact shadows,
## Pair Art diagonal watercolor portrait cut-ins, hit-stop, screen shake, floating numbers,
## and warm storybook parchment & cedar-wood HUD (ZERO dark-mode SaaS boxes!).

var encounter_id: String = "oakhaven_lock_skirmish"
var encounter_data: Dictionary = {}

var _backdrop: TextureRect
var _arena_layer: Node2D
var _vfx_layer: Node2D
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
var _discard_bin: Node

var _heroes: Array[Dictionary] = []
var _enemies: Array[Dictionary] = []
var _turn_queue: Array[Dictionary] = []
var _active_unit: Dictionary = {}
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
	_backdrop = TextureRect.new()
	_backdrop.name = "BattleBackdrop"
	_backdrop.texture = ThemeHelper.load_tex(str(encounter_data.get("backdrop", "res://assets/art/backdrops/battle_oakhaven_pier.png")))
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	_arena_layer = Node2D.new()
	_arena_layer.name = "ArenaLayer"
	_arena_layer.y_sort_enabled = true
	add_child(_arena_layer)

	_vfx_layer = Node2D.new()
	_vfx_layer.name = "VFXLayer"
	_vfx_layer.z_index = 40
	add_child(_vfx_layer)


func _build_hud() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "BattleHUDLayer"
	hud_layer.layer = 10
	add_child(hud_layer)

	_hud_root = Control.new()
	_hud_root.name = "BattleHUD"
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_layer.add_child(_hud_root)

	# 1. Top Turn Order Ribbon & Compact Action Chronicle
	var top_margin := MarginContainer.new()
	top_margin.name = "TopRibbonMargin"
	top_margin.anchor_left = 0.0
	top_margin.anchor_right = 1.0
	top_margin.offset_top = 12
	top_margin.offset_bottom = 66
	top_margin.add_theme_constant_override("margin_left", 24)
	top_margin.add_theme_constant_override("margin_right", 24)
	_hud_root.add_child(top_margin)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 16)
	top_margin.add_child(top_hb)

	var turn_panel := PanelContainer.new()
	turn_panel.name = "TurnOrderPanel"
	turn_panel.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(8, 10))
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

	# 2. Contextual Submenu Tray (Tide-Seals / Pair Arts / Items / Targets)
	_submenu_panel = PanelContainer.new()
	_submenu_panel.name = "SubmenuPanel"
	_submenu_panel.visible = false
	_submenu_panel.anchor_left = 0.02
	_submenu_panel.anchor_right = 0.36
	_submenu_panel.anchor_top = 1.0
	_submenu_panel.anchor_bottom = 1.0
	_submenu_panel.offset_top = -410
	_submenu_panel.offset_bottom = -204
	_submenu_panel.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(12, 14))
	_hud_root.add_child(_submenu_panel)

	var sub_scroll := ScrollContainer.new()
	sub_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_submenu_panel.add_child(sub_scroll)

	_submenu_box = VBoxContainer.new()
	_submenu_box.name = "SubmenuItems"
	_submenu_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_submenu_box.add_theme_constant_override("separation", 8)
	sub_scroll.add_child(_submenu_box)

	# 3. Bottom Warm Cedar & Parchment Battle Tray (Commands Left | 6-Slot Party Strip Right)
	var bot_panel := PanelContainer.new()
	bot_panel.name = "BottomBattleTray"
	bot_panel.anchor_left = 0.02
	bot_panel.anchor_right = 0.98
	bot_panel.anchor_top = 1.0
	bot_panel.anchor_bottom = 1.0
	bot_panel.offset_top = -194
	bot_panel.offset_bottom = -14
	bot_panel.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(12))
	_hud_root.add_child(bot_panel)

	var bot_hb := HBoxContainer.new()
	bot_hb.add_theme_constant_override("separation", 14)
	bot_panel.add_child(bot_hb)

	# Command Grid (2x3 crisp parchment buttons)
	var cmd_wrap := PanelContainer.new()
	cmd_wrap.name = "CommandPanel"
	cmd_wrap.custom_minimum_size = Vector2(360, 0)
	cmd_wrap.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(10, 12))
	bot_hb.add_child(cmd_wrap)

	_cmd_grid = GridContainer.new()
	_cmd_grid.name = "CommandGrid"
	_cmd_grid.columns = 2
	_cmd_grid.add_theme_constant_override("h_separation", 8)
	_cmd_grid.add_theme_constant_override("v_separation", 8)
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
		b.custom_minimum_size = Vector2(150, 42)
		ThemeHelper.style_button(b, 18, true)
		var cb: Callable = spec[1]
		b.pressed.connect(func():
			if not _awaiting_input:
				return
			AudioManager.play_sfx("ui_confirm")
			cb.call()
		)
		_cmd_grid.add_child(b)

	# Party Roster Strip (supports up to 6 heroes cleanly side-by-side!)
	_party_strip = GridContainer.new()
	_party_strip.name = "BattlePartyStrip"
	_party_strip.columns = 3
	_party_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_party_strip.add_theme_constant_override("h_separation", 8)
	_party_strip.add_theme_constant_override("v_separation", 8)
	bot_hb.add_child(_party_strip)

	# 4. Pair Art Dramatic Watercolor Portrait Cut-In Banner (top CanvasLayer 20 above all arena sprites!)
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
	c_dim.color = Color(0.10, 0.07, 0.05, 0.45)
	c_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cutin_overlay.add_child(c_dim)

	var c_band := PanelContainer.new()
	c_band.name = "CutInBand"
	c_band.anchor_left = 0.0
	c_band.anchor_right = 1.0
	c_band.anchor_top = 0.24
	c_band.anchor_bottom = 0.64
	c_band.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(16, 20))
	_cutin_overlay.add_child(c_band)

	var chb := HBoxContainer.new()
	chb.add_theme_constant_override("separation", 20)
	c_band.add_child(chb)

	_cutin_left = TextureRect.new()
	_cutin_left.name = "CutInPortraitLeft"
	_cutin_left.custom_minimum_size = Vector2(240, 220)
	_cutin_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chb.add_child(_cutin_left)

	var cvb := VBoxContainer.new()
	cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cvb.alignment = BoxContainer.ALIGNMENT_CENTER
	cvb.add_theme_constant_override("separation", 8)
	chb.add_child(cvb)

	var c_kicker := Label.new()
	c_kicker.text = "PAIR ART"
	c_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(c_kicker, 18, ThemeHelper.TERRACOTTA, "display")
	cvb.add_child(c_kicker)

	_cutin_title = Label.new()
	_cutin_title.name = "CutInTitle"
	_cutin_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_cutin_title, 40, ThemeHelper.INK_DARK, "title")
	cvb.add_child(_cutin_title)

	_cutin_quote = Label.new()
	_cutin_quote.name = "CutInQuote"
	_cutin_quote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_cutin_quote, 22, ThemeHelper.AEGEAN_TEAL, "italic")
	cvb.add_child(_cutin_quote)

	_cutin_right = TextureRect.new()
	_cutin_right.name = "CutInPortraitRight"
	_cutin_right.custom_minimum_size = Vector2(240, 220)
	_cutin_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cutin_right.flip_h = true
	chb.add_child(_cutin_right)

	# 5. Victory / Defeat Parchment Summary
	_victory_overlay = Control.new()
	_victory_overlay.name = "VictoryOverlay"
	_victory_overlay.visible = false
	_victory_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.add_child(_victory_overlay)

	var vdim := ColorRect.new()
	vdim.color = Color(0.11, 0.08, 0.05, 0.56)
	vdim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.add_child(vdim)

	var vc := CenterContainer.new()
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.add_child(vc)

	var vpanel := PanelContainer.new()
	vpanel.custom_minimum_size = Vector2(520, 280)
	vpanel.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(20, 24))
	vc.add_child(vpanel)

	var vvb := VBoxContainer.new()
	vvb.add_theme_constant_override("separation", 16)
	vpanel.add_child(vvb)

	var vhdr := Label.new()
	vhdr.text = "HARBOR HELD"
	vhdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(vhdr, 34, ThemeHelper.INK_DARK, "title")
	vvb.add_child(vhdr)

	_victory_body = Label.new()
	_victory_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(_victory_body, 21, ThemeHelper.INK_DARK, "body")
	vvb.add_child(_victory_body)

	var vbtn := Button.new()
	vbtn.text = "Continue"
	vbtn.custom_minimum_size = Vector2(200, 44)
	vbtn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ThemeHelper.style_button(vbtn, 20, true)
	vbtn.pressed.connect(_finish_battle_victory)
	vvb.add_child(vbtn)


func _spawn_combatants() -> void:
	var shadow_tex := ThemeHelper.load_tex("res://assets/ui/shadow_ellipse.png")
	_heroes.clear()
	_enemies.clear()

	# Heroes (up to 6, arranged into Front / Back rows on the right)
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
			sh.scale = Vector2(1.05, 0.56)
			sh.position = Vector2(0, 6)
			sh.z_index = -1
			node.add_child(sh)

		var sp := Sprite2D.new()
		sp.name = "Sprite"
		sp.texture = ThemeHelper.load_tex(str(cdef.get("battle_sprite", "")))
		sp.hframes = 3
		sp.vframes = 2
		sp.frame = 0
		sp.scale = Vector2(0.84, 0.84)
		sp.offset = Vector2(0, -96)
		node.add_child(sp)

		_heroes.append({
			"is_hero": true,
			"id": cid,
			"name": str(cdef.get("name", cid)),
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

	# Enemies (left side of causeway, supporting 1.0x human to 3.0x towering bosses!)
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
			sh.scale = Vector2(1.15 * sc, 0.58 * sc)
			sh.position = Vector2(0, 6)
			sh.z_index = -1
			node.add_child(sh)

		var sp := Sprite2D.new()
		sp.name = "Sprite"
		sp.texture = ThemeHelper.load_tex(str(edef.get("sprite", "")))
		sp.hframes = 2
		sp.vframes = 2
		sp.frame = 0
		sp.scale = Vector2(0.84 * sc, 0.84 * sc)
		sp.offset = Vector2(0, -104)
		node.add_child(sp)

		# Clean compact enemy HP strip tucked subtly beneath their feet
		var hp_bg := ColorRect.new()
		hp_bg.name = "EnemyHPBg"
		hp_bg.size = Vector2(88.0 * clampf(sc, 0.9, 1.8), 7.0)
		hp_bg.position = Vector2(-hp_bg.size.x * 0.5, 16)
		hp_bg.color = Color(0.20, 0.14, 0.10, 0.85)
		node.add_child(hp_bg)

		var hp_fill := ColorRect.new()
		hp_fill.name = "EnemyHPFill"
		hp_fill.size = Vector2(hp_bg.size.x - 2.0, 5.0)
		hp_fill.position = Vector2(1.0, 1.0)
		hp_fill.color = ThemeHelper.TERRACOTTA
		hp_bg.add_child(hp_fill)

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
			"hp_fill": hp_fill,
			"hp_bar_w": hp_bg.size.x - 2.0,
			"home_pos": Vector2.ZERO,
			"pose": "idle"
		})


func _layout_arena() -> void:
	## Responsive positioning for 1280x720, 1280x800 (MacBook Pro 16:10), and 1920x1080!
	## Grounds EVERY combatant solidly onto the cobblestone quay (lower arena band, NEVER on water!).
	var vp := get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(1280, 720)
	var quay_top := vp.y * 0.565
	var quay_bot := vp.y - 208.0  # Just above the bottom cedar battle tray

	# Hero formation on right half of the stone quay
	var front_x := [0.64, 0.70, 0.67]
	var front_t := [0.16, 0.52, 0.88]
	var back_x := [0.82, 0.88, 0.84]
	var back_t := [0.22, 0.58, 0.90]
	var front_idx := 0
	var back_idx := 0
	for h in _heroes:
		var is_front := str(h["row"]) == "front"
		var lane := front_idx if is_front else back_idx
		if is_front:
			front_idx += 1
		else:
			back_idx += 1
		var fx: float = vp.x * (float(front_x[lane % 3]) if is_front else float(back_x[lane % 3]))
		var fy: float = lerpf(quay_top, quay_bot, float(front_t[lane % 3]) if is_front else float(back_t[lane % 3]))
		var pos := Vector2(fx, fy)
		h["home_pos"] = pos
		(h["node"] as Node2D).position = pos

	# Enemy formation grounded on left half of the stone quay
	var e_front_x := [0.30, 0.36, 0.28]
	var e_front_t := [0.18, 0.58, 0.88]
	var e_back_x := [0.15, 0.19, 0.14]
	var e_back_t := [0.24, 0.62, 0.90]
	var ef_idx := 0
	var eb_idx := 0
	for i in range(_enemies.size()):
		var e: Dictionary = _enemies[i]
		var slot := GameState.safe_int(e["slot"], i)
		var is_back := slot >= 3
		var lane := eb_idx if is_back else ef_idx
		if is_back:
			eb_idx += 1
		else:
			ef_idx += 1
		var fx: float = vp.x * (float(e_back_x[lane % 3]) if is_back else float(e_front_x[lane % 3]))
		var fy: float = lerpf(quay_top, quay_bot, float(e_back_t[lane % 3]) if is_back else float(e_front_t[lane % 3]))
		var pos := Vector2(fx, fy)
		e["home_pos"] = pos
		(e["node"] as Node2D).position = pos


func _process(delta: float) -> void:
	_anim_t += delta
	# Multi-frame idle breathing animation (alternates idle_1 / idle_2 smoothly)
	var idle_f := int(_anim_t * 2.2) % 2
	for h in _heroes:
		if int(h["hp"]) > 0 and str(h["pose"]) == "idle":
			(h["sprite"] as Sprite2D).frame = idle_f
			(h["sprite"] as Sprite2D).position.y = sin(_anim_t * 3.0 + float(h["slot_idx"])) * 2.0
	for e in _enemies:
		if int(e["hp"]) > 0 and str(e["pose"]) == "idle":
			(e["sprite"] as Sprite2D).frame = idle_f
			(e["sprite"] as Sprite2D).position.y = sin(_anim_t * 2.7 + float(e["slot"])) * 2.0

	if _shake_amp > 0.1:
		_arena_layer.position = Vector2(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp))
		_shake_amp = maxf(0.0, _shake_amp - delta * 28.0)
	else:
		_arena_layer.position = Vector2.ZERO


func _start_next_round() -> void:
	if _battle_over:
		return
	_turn_queue.clear()
	for h in _heroes:
		if int(h["hp"]) > 0:
			h["guarding"] = false
			if int(h["def_buff_turns"]) > 0:
				h["def_buff_turns"] = int(h["def_buff_turns"]) - 1
			_turn_queue.append(h)
	for e in _enemies:
		if int(e["hp"]) > 0:
			_turn_queue.append(e)
	_turn_queue.sort_custom(func(a, b): return int(a["spd"]) > int(b["spd"]))
	_advance_turn()


func _advance_turn() -> void:
	if _check_battle_end():
		return
	while _turn_queue.size() > 0:
		var u: Dictionary = _turn_queue.pop_front()
		if int(u["hp"]) <= 0:
			continue
		_active_unit = u
		_refresh_hud()
		if bool(u["is_hero"]):
			_awaiting_input = true
			_banner_lbl.text = "%s's Turn — Choose an action" % str(u["name"])
			_submenu_panel.visible = false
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


func _refresh_hud() -> void:
	# Turn Order Ribbon
	ThemeHelper.safe_clear_children(_turn_ribbon_box, _discard_bin)
	var tag := Label.new()
	tag.text = "NEXT:"
	ThemeHelper.style_label(tag, 15, ThemeHelper.TERRACOTTA, "display")
	_turn_ribbon_box.add_child(tag)

	var preview: Array[Dictionary] = []
	if not _active_unit.is_empty():
		preview.append(_active_unit)
	for u in _turn_queue:
		if int(u["hp"]) > 0 and preview.size() < 6:
			preview.append(u)
	for idx in range(preview.size()):
		var u := preview[idx]
		var pill := Label.new()
		pill.text = str(u.get("short_name", str(u["name"]).split(" ")[0]))
		var col := ThemeHelper.INK_DARK if bool(u["is_hero"]) else ThemeHelper.TERRACOTTA
		ThemeHelper.style_label(pill, 17 if idx == 0 else 15, col, "bold" if idx == 0 else "semibold")
		_turn_ribbon_box.add_child(pill)

	# Party Roster Strip (compact warm parchment cards for every active hero)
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
		vb.add_theme_constant_override("separation", 3)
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
		rl.text = ("F" if is_f else "B") + "/" + str(h["reach"])
		ThemeHelper.style_label(rl, 14, ThemeHelper.TERRACOTTA if is_f else ThemeHelper.AEGEAN_TEAL, "bold")
		r1.add_child(rl)

		# HP & SP compact meters
		vb.add_child(_mini_bar("HP %d/%d" % [int(h["hp"]), int(h["max_hp"])], int(h["hp"]), int(h["max_hp"]), ThemeHelper.OLIVE_HP))
		vb.add_child(_mini_bar("SP %d/%d" % [int(h["sp"]), int(h["max_sp"])], int(h["sp"]), int(h["max_sp"]), ThemeHelper.AEGEAN_TEAL))

	# Update enemy HP strips
	for e in _enemies:
		var fill: ColorRect = e["hp_fill"]
		var ratio := clampf(float(e["hp"]) / maxf(1.0, float(e["max_hp"])), 0.0, 1.0)
		fill.size.x = float(e["hp_bar_w"]) * ratio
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
# Player Commands & Submenus
# ---------------------------------------------------------------------------
func _open_submenu(title_txt: String, entries: Array) -> void:
	ThemeHelper.safe_clear_children(_submenu_box, _discard_bin)
	var hdr := Label.new()
	hdr.text = title_txt
	ThemeHelper.style_label(hdr, 18, ThemeHelper.TERRACOTTA, "display")
	_submenu_box.add_child(hdr)

	var first_btn: Button = null
	for ent in entries:
		var b := Button.new()
		b.text = str(ent["label"])
		b.disabled = bool(ent.get("disabled", false))
		b.custom_minimum_size = Vector2(0, 38)
		ThemeHelper.style_button(b, 16, false)
		var cb: Callable = ent["cb"]
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_confirm")
			_submenu_panel.visible = false
			cb.call()
		)
		_submenu_box.add_child(b)
		if first_btn == null and not b.disabled:
			first_btn = b

	var cancel_b := Button.new()
	cancel_b.text = "Back"
	cancel_b.custom_minimum_size = Vector2(0, 34)
	ThemeHelper.style_button(cancel_b, 15, false)
	cancel_b.pressed.connect(func():
		AudioManager.play_sfx("ui_cancel")
		_submenu_panel.visible = false
	)
	_submenu_box.add_child(cancel_b)
	_submenu_panel.visible = true
	if first_btn != null:
		first_btn.grab_focus()


func _living_enemies() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in _enemies:
		if int(e["hp"]) > 0:
			out.append(e)
	return out


func _on_cmd_attack() -> void:
	var reach := str(_active_unit["reach"])
	var is_back := str(_active_unit["row"]) == "back"
	if reach == "S" and is_back:
		_banner_lbl.text = "%s has Short reach — move to Front Row or use a Tide-Seal!" % str(_active_unit["name"])
		AudioManager.play_sfx("ui_cancel")
		return
	var entries := []
	for e in _living_enemies():
		entries.append({
			"label": "%s  (HP %d/%d)" % [str(e["name"]), int(e["hp"]), int(e["max_hp"])],
			"cb": func(): _exec_hero_attack(_active_unit, e)
		})
	_open_submenu("CHOOSE TARGET", entries)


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
			"cb": func(): _exec_seal_skill(_active_unit, sk)
		})
	_open_submenu(str(sdef.get("name", "TIDE-SEAL")), entries)


func _on_cmd_pair() -> void:
	var arts := GameState.get_available_pair_arts(str(_active_unit["id"]))
	var entries := []
	for pa in arts:
		var cost := GameState.safe_int(pa.get("sp_cost", 10), 10)
		var can := int(_active_unit["sp"]) >= cost
		entries.append({
			"label": "%s (%d SP) — %s" % [str(pa.get("name", "")), cost, str(pa.get("desc", ""))],
			"disabled": not can,
			"cb": func(): _exec_pair_art(_active_unit, pa)
		})
	if entries.is_empty():
		_banner_lbl.text = "No bonded Pair Arts available for %s right now." % str(_active_unit["name"])
		return
	_open_submenu("PAIR ARTS", entries)


func _on_cmd_guard() -> void:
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
		entries.append({
			"label": "%s (x%d) — %s" % [str(idef.get("name", iid)), qty, str(idef.get("desc", ""))],
			"cb": func(): _exec_battle_item(_active_unit, iid, idef)
		})
	if entries.is_empty():
		_banner_lbl.text = "Your satchel is empty!"
		return
	_open_submenu("PROVISIONS", entries)


func _on_cmd_row() -> void:
	_awaiting_input = false
	_set_commands_enabled(false)
	_active_unit["row"] = "back" if str(_active_unit["row"]) == "front" else "front"
	GameState.hero_state[str(_active_unit["id"])]["row"] = str(_active_unit["row"])
	_layout_arena()
	_banner_lbl.text = "%s shifted to the %s Row." % [str(_active_unit["name"]), str(_active_unit["row"]).capitalize()]
	_advance_turn()


# ---------------------------------------------------------------------------
# Animated Combat Execution (Lunges, Hit-Stop, Shake, VFX, Floating Numbers!)
# ---------------------------------------------------------------------------
func _exec_hero_attack(actor: Dictionary, target: Dictionary) -> void:
	_awaiting_input = false
	_set_commands_enabled(false)
	_banner_lbl.text = "%s strikes %s!" % [str(actor["name"]), str(target["name"])]
	await _animate_lunge(actor, target, 2)
	var dmg := maxi(6, int(round(float(actor["atk"]) * 1.35 - float(target["def"]) * 0.55 + randf_range(-2.0, 3.0))))
	await _apply_damage(target, dmg, "slash")
	_advance_turn()


func _exec_seal_skill(actor: Dictionary, sk: Dictionary) -> void:
	_awaiting_input = false
	_set_commands_enabled(false)
	var cost := GameState.safe_int(sk.get("sp_cost", 8), 8)
	actor["sp"] = maxi(0, int(actor["sp"]) - cost)
	actor["pose"] = "cast"
	(actor["sprite"] as Sprite2D).frame = 3
	AudioManager.play_sfx("seal_cast")
	_banner_lbl.text = "%s invokes %s!" % [str(actor["name"]), str(sk.get("name", ""))]

	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(0.32).timeout

	var kind := str(sk.get("kind", "magic_damage"))
	var power := float(sk.get("power", 1.5))
	var vfx := str(sk.get("vfx", "water"))

	if kind == "heal":
		AudioManager.play_sfx("heal_chime")
		var targets := _heroes if str(sk.get("target", "")) == "all_allies" else [_lowest_hp_hero()]
		for h in targets:
			if int(h["hp"]) > 0:
				var amt := int(round(power + float(actor["mag"]) * 0.45))
				h["hp"] = mini(int(h["max_hp"]), int(h["hp"]) + amt)
				_spawn_floating_text((h["node"] as Node2D).position + Vector2(0, -140), "+%d" % amt, ThemeHelper.OLIVE_HP)
	elif kind == "buff_def":
		AudioManager.play_sfx("heal_chime")
		for h in _heroes:
			if int(h["hp"]) > 0:
				h["def_buff_turns"] = 3
				_spawn_floating_text((h["node"] as Node2D).position + Vector2(0, -140), "WARD+", ThemeHelper.AEGEAN_TEAL)
	else:
		var enemies := _living_enemies()
		var targets := enemies if str(sk.get("target", "")) == "all_enemies" else ([enemies[0]] if enemies.size() > 0 else [])
		for e in targets:
			var stat_val := float(actor["atk"]) if kind == "phys_skill" else float(actor["mag"])
			var dmg := maxi(10, int(round(stat_val * power * 1.25 - float(e["def"]) * 0.4)))
			await _apply_damage(e, dmg, vfx)

	actor["pose"] = "idle"
	_advance_turn()


func _exec_pair_art(actor: Dictionary, pa: Dictionary) -> void:
	_awaiting_input = false
	_set_commands_enabled(false)
	var cost := GameState.safe_int(pa.get("sp_cost", 10), 10)
	actor["sp"] = maxi(0, int(actor["sp"]) - cost)
	AudioManager.play_sfx("pair_art")

	var partners: Array = pa.get("partners", [str(actor["id"])])
	var p1 := str(partners[0])
	var p2 := str(partners[1]) if partners.size() > 1 else p1
	_show_pair_cutin(p1, p2, str(pa.get("name", "Pair Art")), str(pa.get("callout", "")))
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(1.05).timeout
	_cutin_overlay.visible = false

	var enemies := _living_enemies()
	var targets := enemies if str(pa.get("target", "")) == "all_enemies" else ([enemies[0]] if enemies.size() > 0 else [])
	var power := float(pa.get("power", 2.2))
	for e in targets:
		var dmg := maxi(18, int(round(float(actor["atk"]) * power * 1.25 - float(e["def"]) * 0.35)))
		await _apply_damage(e, dmg, str(pa.get("vfx", "pair_water")))
	_advance_turn()


func _exec_battle_item(actor: Dictionary, iid: String, idef: Dictionary) -> void:
	_awaiting_input = false
	_set_commands_enabled(false)
	if not GameState.consume_item(iid, 1):
		_advance_turn()
		return
	AudioManager.play_sfx("heal_chime")
	var kind := str(idef.get("kind", "heal_hp"))
	var power := GameState.safe_int(idef.get("power", 50), 50)
	var target := _lowest_hp_hero()
	if kind == "heal_party_hp":
		for h in _heroes:
			if int(h["hp"]) > 0:
				h["hp"] = mini(int(h["max_hp"]), int(h["hp"]) + power)
				_spawn_floating_text((h["node"] as Node2D).position + Vector2(0, -140), "+%d" % power, ThemeHelper.OLIVE_HP)
	elif kind == "heal_sp":
		actor["sp"] = mini(int(actor["max_sp"]), int(actor["sp"]) + power)
		_spawn_floating_text((actor["node"] as Node2D).position + Vector2(0, -140), "+%d SP" % power, ThemeHelper.AEGEAN_TEAL)
	else:
		target["hp"] = mini(int(target["max_hp"]), int(target["hp"]) + power)
		_spawn_floating_text((target["node"] as Node2D).position + Vector2(0, -140), "+%d" % power, ThemeHelper.OLIVE_HP)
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
	_banner_lbl.text = "%s lunges at %s!" % [str(enemy["name"]), str(target["name"])]
	await _animate_lunge(enemy, target, 2)
	var def_mult := 1.35 if int(target.get("def_buff_turns", 0)) > 0 else 1.0
	var dmg := maxi(4, int(round(float(enemy["atk"]) * 1.15 - float(target["def"]) * 0.55 * def_mult)))
	if bool(target.get("guarding", false)):
		dmg = maxi(2, int(round(dmg * 0.45)))
	await _apply_damage(target, dmg, "slash")
	_advance_turn()


func _animate_lunge(attacker: Dictionary, target: Dictionary, attack_frame: int) -> void:
	attacker["pose"] = "attack"
	var sp: Sprite2D = attacker["sprite"]
	sp.frame = attack_frame
	if DisplayServer.get_name() == "headless":
		attacker["pose"] = "idle"
		return
	var node: Node2D = attacker["node"]
	var home: Vector2 = attacker["home_pos"]
	var dest: Vector2 = (target["node"] as Node2D).position + Vector2(96.0 if bool(attacker["is_hero"]) else -96.0, 0.0)
	var tw := create_tween()
	tw.tween_property(node, "position", dest, 0.16).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	await get_tree().create_timer(0.08).timeout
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
	_shake_amp = 9.0 if "pair" in vfx_kind or "heavy" in vfx_kind else 5.0
	var tpos: Vector2 = (target["node"] as Node2D).position
	_spawn_vfx_burst(tpos + Vector2(0, -88), vfx_kind)
	_spawn_floating_text(tpos + Vector2(0, -148), "-%d" % dmg, ThemeHelper.TERRACOTTA)
	_refresh_hud()
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(0.24).timeout
	sp.modulate = Color(1, 1, 1, 1)
	target["pose"] = "idle"
	if int(target["hp"]) <= 0 and bool(target["is_hero"]):
		sp.modulate = Color(0.55, 0.50, 0.46, 0.7)


func _spawn_vfx_burst(pos: Vector2, kind: String) -> void:
	var col := Color(0.95, 0.86, 0.56, 0.92)
	if "water" in kind:
		col = Color(0.26, 0.68, 0.76, 0.92)
	elif "wind" in kind:
		col = Color(0.74, 0.90, 0.84, 0.92)
	elif "heavy" in kind:
		col = Color(0.86, 0.42, 0.24, 0.92)
	var slash := ColorRect.new()
	slash.size = Vector2(96, 14)
	slash.position = pos - Vector2(48, 7)
	slash.rotation = -0.55
	slash.color = col
	_vfx_layer.add_child(slash)
	if DisplayServer.get_name() != "headless":
		var tw := create_tween()
		tw.tween_property(slash, "modulate:a", 0.0, 0.26)
		tw.finished.connect(func(): slash.queue_free())
	else:
		slash.queue_free()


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


func _show_pair_cutin(p1_id: String, p2_id: String, title_txt: String, quote_txt: String) -> void:
	var d1 := DataRegistry.get_character(p1_id)
	var d2 := DataRegistry.get_character(p2_id)
	_cutin_left.texture = ThemeHelper.load_tex("%s_determined.png" % str(d1.get("portrait_prefix", "")))
	_cutin_right.texture = ThemeHelper.load_tex("%s_determined.png" % str(d2.get("portrait_prefix", "")))
	_cutin_title.text = title_txt.to_upper()
	_cutin_quote.text = "\"%s\"" % quote_txt
	_cutin_overlay.visible = true


func _lowest_hp_hero() -> Dictionary:
	var best: Dictionary = _heroes[0]
	for h in _heroes:
		if int(h["hp"]) > 0 and float(h["hp"]) / maxf(1.0, float(h["max_hp"])) < float(best["hp"]) / maxf(1.0, float(best["max_hp"])):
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
		var lines := ["Veren's toll-guard retreated from Oakhaven Pier.", "Gained %d EXP and %d Crowns." % [total_exp, total_crowns]]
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
		GameState.rest_party()
		SceneRouter.go_to_overworld("oakhaven_inn", "default")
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
	SceneRouter.go_to_overworld(SceneRouter.return_map_id, "after_battle", post_dlg)


# Deterministic visual-audit snapshot helpers
func debug_show_pair_art_cutin() -> void:
	_show_pair_cutin("tomas", "sera", "Hook & Sling", "Low hook, high stone!")
	_banner_lbl.text = "Tomas & Sera unleash Hook & Sling!"


func debug_show_combat_action() -> void:
	_cutin_overlay.visible = false
	if _heroes.size() > 0:
		_heroes[0]["pose"] = "attack"
		(_heroes[0]["sprite"] as Sprite2D).frame = 2
	_banner_lbl.text = "Tomas's Turn — Oakhaven Lock-Gate Skirmish"
	_refresh_hud()
