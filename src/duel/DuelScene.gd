extends Control
## DuelScene — Dramatic Suikoden-Spirited 1v1 Duels with Spoken Human Tells,
## Strike / Defend / Wild Break triangle, Tomas stat scaling, varied non-repetitive tells,
## Grounded Walkway Footing, Animated Clashes, Hit-Stop, and Retreat Option on Defeat.

var duel_id: String = "duel_henrik_bridge"
var duel_data: Dictionary = {}

var _backdrop: TextureRect
var _arena: Node2D
var _vfx_layer: Node2D
var _tomas_node: Node2D
var _tomas_sp: Sprite2D
var _rival_node: Node2D
var _rival_sp: Sprite2D
var _lighting_profile: Dictionary = {}

var _tomas_hp: int = 120
var _tomas_max_hp: int = 120
var _tomas_atk_bonus: int = 0
var _rival_hp: int = 135
var _rival_max_hp: int = 135
var _round_idx: int = 0
var _last_tell_idx: int = -1
var _last_intents: Array[String] = []
var _phase2_triggered: bool = false
var _current_intent: String = "strike"  # strike | guard | break
var _awaiting_choice: bool = false
var _finished: bool = false
var _anim_t: float = 0.0
var _shake_amp: float = 0.0

var _tomas_hp_bar: ProgressBar
var _tomas_hp_lbl: Label
var _rival_name_lbl: Label
var _rival_hp_bar: ProgressBar
var _rival_hp_lbl: Label
var _tell_portrait: TextureRect
var _tell_speaker: Label
var _tell_text: Label
var _clash_banner: Label
var _cmd_buttons: Array[Button] = []
var _result_overlay: Control
var _result_title: Label
var _result_body: Label
var _cont_btn: Button
var _retreat_btn: Button


func _ready() -> void:
	if SceneRouter.pending_duel_id != "":
		duel_id = SceneRouter.pending_duel_id
	duel_data = DataRegistry.get_duel(duel_id)
	if duel_data.is_empty():
		push_error("DuelScene: unknown duel_id %s" % duel_id)
		return

	# Scale Tomas meaningfully from GameState (leveling & Dario's forge genuinely carry into duels!)
	var ths := GameState.get_hero("tomas")
	var base_p_hp := GameState.safe_int(duel_data.get("player_hp", 120), 120)
	_tomas_max_hp = maxi(base_p_hp, GameState.safe_int(ths.get("max_hp", base_p_hp), base_p_hp))
	_tomas_hp = _tomas_max_hp
	_tomas_atk_bonus = maxi(0, (GameState.safe_int(ths.get("atk", 22), 22) - 22) / 3)
	_rival_max_hp = GameState.safe_int(duel_data.get("rival_hp", 135), 135)
	_rival_hp = _rival_max_hp

	_build_arena()
	_build_hud()
	get_viewport().size_changed.connect(_layout_fighters)
	_layout_fighters()

	var m := str(duel_data.get("music", "duel_honor"))
	if m != "":
		AudioManager.play_music(m, true)
	AudioManager.play_sfx("steel_draw")
	_prepare_round()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _build_arena() -> void:
	var bpath := str(duel_data.get("backdrop", "res://assets/art/backdrops/duel_highbridge.png"))
	_lighting_profile = ThemeHelper.get_scene_lighting_profile(bpath)

	_backdrop = TextureRect.new()
	_backdrop.name = "DuelBackdrop"
	_backdrop.z_index = -10
	_backdrop.texture = ThemeHelper.load_tex(bpath)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	_arena = Node2D.new()
	_arena.name = "DuelArena"
	add_child(_arena)

	ThemeHelper.add_paper_grain_overlay(self)

	var shadow_tex := ThemeHelper.load_tex("res://assets/ui/shadow_ellipse.png")

	# Tomas (Right side on open walkway flagstones, facing left)
	_tomas_node = Node2D.new()
	_tomas_node.name = "DuelistTomas"
	_arena.add_child(_tomas_node)
	if shadow_tex != null:
		var sh1 := Sprite2D.new()
		sh1.name = "Shadow"
		sh1.texture = shadow_tex
		sh1.scale = Vector2(1.36, 0.62)
		sh1.position = Vector2(0, 0)
		sh1.z_index = -1
		var sm1 := CanvasItemMaterial.new()
		sm1.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		sh1.material = sm1
		sh1.modulate = Color(1.0, 1.0, 1.0, 0.92)
		_tomas_node.add_child(sh1)
	_tomas_sp = Sprite2D.new()
	_tomas_sp.name = "TomasSprite"
	_tomas_sp.texture = ThemeHelper.load_tex("res://assets/art/sprites/tomas_battle.png")
	_tomas_sp.hframes = 3
	_tomas_sp.vframes = 2
	_tomas_sp.frame = 0
	_tomas_sp.scale = Vector2(1.24, 1.24)
	_tomas_sp.offset = Vector2(0, -101)
	var gm1 := ThemeHelper.make_ground_material(_lighting_profile, 2.0)
	if gm1 != null:
		_tomas_sp.material = gm1
	if _tomas_sp.texture != null:
		_tomas_node.add_child(ThemeHelper.make_cast_shadow_sprite(_tomas_sp, _lighting_profile))
	_tomas_node.add_child(_tomas_sp)

	# Rival (Left side on open walkway flagstones, facing right)
	_rival_node = Node2D.new()
	_rival_node.name = "DuelistRival"
	_arena.add_child(_rival_node)
	if shadow_tex != null:
		var sh2 := Sprite2D.new()
		sh2.name = "Shadow"
		sh2.texture = shadow_tex
		sh2.scale = Vector2(1.36, 0.62)
		sh2.position = Vector2(0, 0)
		sh2.z_index = -1
		var sm2 := CanvasItemMaterial.new()
		sm2.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		sh2.material = sm2
		sh2.modulate = Color(1.0, 1.0, 1.0, 0.92)
		_rival_node.add_child(sh2)
	_rival_sp = Sprite2D.new()
	_rival_sp.name = "RivalSprite"
	_rival_sp.texture = ThemeHelper.load_tex(str(duel_data.get("rival_sprite", "res://assets/art/sprites/henrik_battle.png")))
	_rival_sp.hframes = 3
	_rival_sp.vframes = 2
	_rival_sp.frame = 0
	_rival_sp.flip_h = true
	_rival_sp.scale = Vector2(1.24, 1.24)
	_rival_sp.offset = Vector2(0, -101)
	var gm2 := ThemeHelper.make_ground_material(_lighting_profile, 2.0)
	if gm2 != null:
		_rival_sp.material = gm2
	if _rival_sp.texture != null:
		_rival_node.add_child(ThemeHelper.make_cast_shadow_sprite(_rival_sp, _lighting_profile))
	_rival_node.add_child(_rival_sp)

	_vfx_layer = Node2D.new()
	_vfx_layer.name = "DuelVFX"
	_vfx_layer.z_index = 40
	add_child(_vfx_layer)


func _build_hud() -> void:
	var hud_layer := CanvasLayer.new()
	hud_layer.name = "DuelHUDLayer"
	hud_layer.layer = 10
	add_child(hud_layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_layer.add_child(root)

	# Top Twin Vitality Bars + Clash Banner
	var top_m := MarginContainer.new()
	top_m.anchor_left = 0.0
	top_m.anchor_right = 1.0
	top_m.offset_top = 14
	top_m.offset_bottom = 86
	top_m.add_theme_constant_override("margin_left", 28)
	top_m.add_theme_constant_override("margin_right", 28)
	root.add_child(top_m)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 18)
	top_m.add_child(top_hb)

	var rp := PanelContainer.new()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(10, 14))
	top_hb.add_child(rp)
	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 4)
	rp.add_child(rvb)
	var rh := HBoxContainer.new()
	rvb.add_child(rh)
	_rival_name_lbl = Label.new()
	_rival_name_lbl.text = str(duel_data.get("rival_name", "Rival"))
	_rival_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeHelper.style_label(_rival_name_lbl, 20, ThemeHelper.INK_DARK, "display")
	rh.add_child(_rival_name_lbl)
	_rival_hp_lbl = Label.new()
	ThemeHelper.style_label(_rival_hp_lbl, 17, ThemeHelper.TERRACOTTA, "bold")
	rh.add_child(_rival_hp_lbl)
	_rival_hp_bar = _make_hp_bar(ThemeHelper.TERRACOTTA, _rival_max_hp)
	rvb.add_child(_rival_hp_bar)

	var cp := PanelContainer.new()
	cp.custom_minimum_size = Vector2(280, 0)
	cp.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(10))
	top_hb.add_child(cp)
	_clash_banner = Label.new()
	_clash_banner.text = str(duel_data.get("title", "1v1 Duel"))
	_clash_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clash_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_clash_banner, 18, ThemeHelper.CREAM_TEXT, "display")
	cp.add_child(_clash_banner)

	var tp := PanelContainer.new()
	tp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tp.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(10, 14))
	top_hb.add_child(tp)
	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 4)
	tp.add_child(tvb)
	var th := HBoxContainer.new()
	tvb.add_child(th)
	var tnl := Label.new()
	tnl.text = "Tomas"
	tnl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeHelper.style_label(tnl, 20, ThemeHelper.INK_DARK, "display")
	th.add_child(tnl)
	_tomas_hp_lbl = Label.new()
	ThemeHelper.style_label(_tomas_hp_lbl, 17, ThemeHelper.OLIVE_HP, "bold")
	th.add_child(_tomas_hp_lbl)
	_tomas_hp_bar = _make_hp_bar(ThemeHelper.OLIVE_HP, _tomas_max_hp)
	tvb.add_child(_tomas_hp_bar)

	# Bottom Tray: Left = Rival Spoken Tell, Right = 3 Stance Buttons
	var bot_p := PanelContainer.new()
	bot_p.name = "DuelBottomTray"
	bot_p.anchor_left = 0.03
	bot_p.anchor_right = 0.97
	bot_p.anchor_top = 1.0
	bot_p.anchor_bottom = 1.0
	bot_p.offset_top = -192
	bot_p.offset_bottom = -16
	bot_p.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(12))
	root.add_child(bot_p)

	var bhb := HBoxContainer.new()
	bhb.add_theme_constant_override("separation", 14)
	bot_p.add_child(bhb)

	var tell_card := PanelContainer.new()
	tell_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tell_card.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(12, 16))
	bhb.add_child(tell_card)

	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 14)
	tell_card.add_child(thb)

	_tell_portrait = TextureRect.new()
	_tell_portrait.custom_minimum_size = Vector2(110, 110)
	_tell_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tell_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thb.add_child(_tell_portrait)

	var tell_vb := VBoxContainer.new()
	tell_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tell_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	tell_vb.add_theme_constant_override("separation", 4)
	thb.add_child(tell_vb)

	_tell_speaker = Label.new()
	ThemeHelper.style_label(_tell_speaker, 17, ThemeHelper.TERRACOTTA, "display")
	tell_vb.add_child(_tell_speaker)

	_tell_text = Label.new()
	_tell_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(_tell_text, 21, ThemeHelper.INK_DARK, "italic")
	tell_vb.add_child(_tell_text)

	var cmd_wrap := PanelContainer.new()
	cmd_wrap.custom_minimum_size = Vector2(360, 0)
	cmd_wrap.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(10, 14))
	bhb.add_child(cmd_wrap)

	var cmd_vb := VBoxContainer.new()
	cmd_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	cmd_vb.add_theme_constant_override("separation", 4)
	cmd_wrap.add_child(cmd_vb)

	var tri_hint := Label.new()
	tri_hint.text = "Strike > Break > Defend > Strike"
	tri_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(tri_hint, 13, ThemeHelper.INK_MUTED, "italic")
	cmd_vb.add_child(tri_hint)

	_cmd_buttons.clear()
	for spec in [
		["strike", "Strike"],
		["guard", "Defend"],
		["break", "Wild Break"]
	]:
		var act_id: String = spec[0]
		var b := Button.new()
		b.name = "DuelBtn_" + act_id
		b.text = spec[1]
		b.custom_minimum_size = Vector2(300, 28)
		ThemeHelper.style_button(b, 16, true)
		b.pressed.connect(func(): _on_pick_stance(act_id))
		cmd_vb.add_child(b)
		_cmd_buttons.append(b)

	# End Result Overlay (with proper focus + Retreat option on defeat!)
	var res_layer := CanvasLayer.new()
	res_layer.layer = 20
	add_child(res_layer)
	_result_overlay = Control.new()
	_result_overlay.visible = false
	_result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	res_layer.add_child(_result_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.10, 0.07, 0.05, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result_overlay.add_child(cc)
	var rp_box := PanelContainer.new()
	rp_box.custom_minimum_size = Vector2(520, 260)
	rp_box.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(20, 24))
	cc.add_child(rp_box)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 16)
	rp_box.add_child(rv)
	_result_title = Label.new()
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_result_title, 34, ThemeHelper.INK_DARK, "display")
	rv.add_child(_result_title)
	_result_body = Label.new()
	_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeHelper.style_label(_result_body, 19, ThemeHelper.INK_DARK, "body")
	rv.add_child(_result_body)
	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 14)
	rv.add_child(brow)
	_cont_btn = Button.new()
	_cont_btn.text = "Continue"
	_cont_btn.custom_minimum_size = Vector2(200, 44)
	ThemeHelper.style_button(_cont_btn, 19, true)
	_cont_btn.pressed.connect(_on_finish_duel)
	brow.add_child(_cont_btn)
	_retreat_btn = Button.new()
	_retreat_btn.text = "Step Back & Prepare"
	_retreat_btn.custom_minimum_size = Vector2(210, 44)
	_retreat_btn.visible = false
	ThemeHelper.style_button(_retreat_btn, 18, false)
	_retreat_btn.pressed.connect(_on_retreat_duel)
	brow.add_child(_retreat_btn)

	_refresh_bars()


func _make_hp_bar(col: Color, max_v: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 14)
	b.show_percentage = false
	b.max_value = float(max_v)
	b.value = float(max_v)
	b.add_theme_stylebox_override("background", ThemeHelper.make_bar_style(col, true))
	b.add_theme_stylebox_override("fill", ThemeHelper.make_bar_style(col, false))
	return b


func _layout_fighters() -> void:
	var vp := get_viewport_rect().size
	if vp.x < 100.0:
		vp = Vector2(1280, 720)
	# Both duelists planted solidly on the flat stone bridge flagstones (cleanly clear of balustrade & winches!)
	var ground_y := vp.y - 210.0
	_rival_node.position = Vector2(vp.x * 0.41, ground_y)
	_tomas_node.position = Vector2(vp.x * 0.56, ground_y)


func _refresh_bars() -> void:
	_tomas_hp_bar.value = float(_tomas_hp)
	_tomas_hp_lbl.text = "%d / %d" % [_tomas_hp, _tomas_max_hp]
	_rival_hp_bar.value = float(_rival_hp)
	_rival_hp_lbl.text = "%d / %d" % [_rival_hp, _rival_max_hp]


func _prepare_round() -> void:
	var tells: Array = duel_data.get("tells", [])
	var phase2_tells: Array = duel_data.get("phase2_tells", [])
	if tells.is_empty():
		return
	var in_phase2 := _rival_hp <= int(ceil(float(_rival_max_hp) * 0.55)) and not phase2_tells.is_empty()
	var attempt_flag := "%s_attempted" % duel_id
	var is_rematch := GameState.has_flag(attempt_flag)

	var forbid_intent := ""
	if _last_intents.size() >= 2 and _last_intents[_last_intents.size() - 1] == _last_intents[_last_intents.size() - 2]:
		forbid_intent = _last_intents[_last_intents.size() - 1]

	var tell: Dictionary = {}
	if _round_idx == 0:
		if is_rematch and duel_data.has("rematch_tell"):
			tell = duel_data["rematch_tell"]
			_last_tell_idx = -1
		else:
			tell = tells[0]
			_last_tell_idx = 0
	elif in_phase2 and not _phase2_triggered:
		_phase2_triggered = true
		_clash_banner.text = str(duel_data.get("phase2_banner", "The tempo sharpens!"))
		AudioManager.play_sfx("steel_draw")
		# Respect repetition guard even on Phase 2 opening tell!
		var p2_pick := 0
		for i in range(phase2_tells.size()):
			if forbid_intent == "" or str(phase2_tells[i].get("intent", "")) != forbid_intent:
				p2_pick = i
				break
		tell = phase2_tells[p2_pick]
		_last_tell_idx = 100 + p2_pick
	else:
		# Combine Phase 1 + Phase 2 tells once momentum shifts; never repeat same line or 3 identical intents in a row!
		var active_pool: Array = tells.duplicate()
		if in_phase2:
			active_pool.append_array(phase2_tells)
		var candidates: Array[int] = []
		for i in range(active_pool.size()):
			if i == _last_tell_idx:
				continue
			if forbid_intent != "" and str(active_pool[i].get("intent", "")) == forbid_intent:
				continue
			candidates.append(i)
		if candidates.is_empty():
			for i in range(active_pool.size()):
				if i != _last_tell_idx:
					candidates.append(i)
		var pick := candidates[randi() % candidates.size()] if not candidates.is_empty() else 0
		_last_tell_idx = pick
		tell = active_pool[pick]

	_current_intent = str(tell.get("intent", "strike"))
	_last_intents.append(_current_intent)
	var expr := str(tell.get("expr", "neutral"))
	var pref := str(duel_data.get("rival_portrait_prefix", "res://assets/art/portraits/%s" % "henrik"))
	_tell_portrait.texture = ThemeHelper.load_tex("%s_%s.png" % [pref, expr])
	_tell_speaker.text = str(duel_data.get("rival_name", "Rival")).to_upper()
	_tell_text.text = "\"%s\"" % str(tell.get("line", ""))

	# Subtle ready combat stance (never uses magic-cast orb frame 3 or spoils the tell!)
	_rival_sp.frame = 0
	_tomas_sp.frame = 0

	_awaiting_choice = true
	for b in _cmd_buttons:
		b.disabled = false
	if _cmd_buttons.size() > 0:
		_cmd_buttons[0].grab_focus()


func _on_pick_stance(player_choice: String) -> void:
	if not _awaiting_choice or _finished:
		return
	_awaiting_choice = false
	for b in _cmd_buttons:
		b.disabled = true
	AudioManager.play_sfx("ui_confirm")

	var p_dmg := 0
	var r_dmg := 0
	var verdict := ""
	if player_choice == "strike" and _current_intent == "break":
		r_dmg = 34 + _tomas_atk_bonus
		verdict = "Tomas interrupts the wild lunge!"
	elif player_choice == "guard" and _current_intent == "strike":
		r_dmg = 28 + _tomas_atk_bonus
		verdict = "Clean parry — Tomas counters!"
	elif player_choice == "break" and _current_intent == "guard":
		r_dmg = 38 + _tomas_atk_bonus
		verdict = "Tomas shatters the guard!"
	elif player_choice == _current_intent:
		p_dmg = 22 if _phase2_triggered else 16
		r_dmg = 16 + (_tomas_atk_bonus / 2)
		verdict = "Steel rings against steel!"
	else:
		p_dmg = 44 if _phase2_triggered else 36
		verdict = "%s reads Tomas's stance!" % str(duel_data.get("rival_name", "Rival"))

	_clash_banner.text = verdict
	await _animate_clash(p_dmg, r_dmg)

	_tomas_hp = maxi(0, _tomas_hp - p_dmg)
	_rival_hp = maxi(0, _rival_hp - r_dmg)
	_refresh_bars()

	if _rival_hp <= 0:
		_finished = true
		var vflag := str(duel_data.get("victory_flag", ""))
		if vflag != "":
			GameState.set_flag(vflag, true)
		AudioManager.play_sfx("victory_chime")
		_tomas_sp.frame = 5
		_result_title.text = "DUEL WON"
		_result_body.text = str(duel_data.get("victory_summary", "Tomas held his ground and won respect."))
		_cont_btn.text = "Continue"
		_retreat_btn.visible = false
		_result_overlay.visible = true
		_cont_btn.grab_focus()
	elif _tomas_hp <= 0:
		_finished = true
		AudioManager.play_sfx("ui_cancel")
		_result_title.text = "STANCE BROKEN"
		_result_body.text = "Tomas was driven back. Steady your breath and face the span again, or step back to prepare."
		_cont_btn.text = "Face the Span Again"
		_retreat_btn.visible = true
		_result_overlay.visible = true
		_cont_btn.grab_focus()
	else:
		_round_idx += 1
		_prepare_round()


func _animate_clash(p_dmg: int, r_dmg: int) -> void:
	_tomas_sp.frame = 2
	_rival_sp.frame = 2
	if DisplayServer.get_name() == "headless":
		return
	var mid_x := get_viewport_rect().size.x * 0.5
	var t_home := _tomas_node.position
	var r_home := _rival_node.position
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_tomas_node, "position:x", mid_x + 48.0, 0.14).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_rival_node, "position:x", mid_x - 48.0, 0.14).set_trans(Tween.TRANS_QUAD)
	await tw.finished

	AudioManager.play_sfx("hit_heavy" if (r_dmg >= 30 or p_dmg >= 30) else "hit_slash")
	_shake_amp = 10.0
	var vfx := Sprite2D.new()
	vfx.texture = ThemeHelper.load_tex("res://assets/art/vfx/vfx_slash.png")
	vfx.position = Vector2(mid_x, t_home.y - 104.0)
	vfx.scale = Vector2(0.92, 0.92)
	_vfx_layer.add_child(vfx)
	if r_dmg > 0:
		_rival_sp.frame = 4
	if p_dmg > 0:
		_tomas_sp.frame = 4

	Engine.time_scale = 0.08
	await get_tree().create_timer(0.06, true, false, true).timeout
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.22).timeout
	vfx.queue_free()

	var tw2 := create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(_tomas_node, "position", t_home, 0.18).set_trans(Tween.TRANS_QUAD)
	tw2.tween_property(_rival_node, "position", r_home, 0.18).set_trans(Tween.TRANS_QUAD)
	await tw2.finished
	_tomas_sp.frame = 0
	_rival_sp.frame = 0


func _on_finish_duel() -> void:
	AudioManager.play_sfx("ui_confirm")
	if _rival_hp <= 0:
		var post := str(duel_data.get("post_dialogue", ""))
		var ret_map := str(duel_data.get("return_map", SceneRouter.return_map_id))
		SceneRouter.go_to_overworld(ret_map, "after_duel", post)
	else:
		SceneRouter.go_to_duel(duel_id, SceneRouter.return_map_id)


func _on_retreat_duel() -> void:
	AudioManager.play_sfx("ui_cancel")
	GameState.set_flag("%s_attempted" % duel_id, true)
	var ret_map := str(duel_data.get("return_map", SceneRouter.return_map_id))
	SceneRouter.go_to_overworld(ret_map, "default")


func _process(delta: float) -> void:
	_anim_t += delta
	if _awaiting_choice:
		var f := int(_anim_t * 2.0) % 2
		_tomas_sp.frame = f
		_rival_sp.frame = f
	var tcs := _tomas_node.get_node_or_null("CastShadow") as Sprite2D
	if tcs != null:
		tcs.frame = _tomas_sp.frame
		tcs.flip_h = _tomas_sp.flip_h
	var rcs := _rival_node.get_node_or_null("CastShadow") as Sprite2D
	if rcs != null:
		rcs.frame = _rival_sp.frame
		rcs.flip_h = _rival_sp.flip_h
	if _shake_amp > 0.1:
		_arena.position = Vector2(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp))
		_shake_amp = maxf(0.0, _shake_amp - delta * 28.0)
	else:
		_arena.position = Vector2.ZERO
