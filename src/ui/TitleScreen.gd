extends Control
## TitleScreen — Iconic minimal golden-hour Bellwater Keep vista + 4 clean menu items.
## Zero version numbers, zero engine branding, zero feature-checklist clutter.

var _bg_rect: TextureRect
var _motes_layer: Control
var _motes: Array[Dictionary] = []
var _menu_buttons: Array[Button] = []
var _btn_continue: Button
var _settings_overlay: Control
var _btn_fullscreen: Button
var _music_slider: HSlider
var _sfx_slider: HSlider
var _discard_bin: Node


func _ready() -> void:
	_discard_bin = Node.new()
	_discard_bin.name = "DiscardBin"
	add_child(_discard_bin)

	_build_ui()
	AudioManager.play_music("title_bellwater", true)
	get_viewport().size_changed.connect(_on_resized)
	_on_resized()


func _build_ui() -> void:
	# 1. Full-bleed golden-hour painted vista of Bellwater Keep
	_bg_rect = TextureRect.new()
	_bg_rect.name = "TitleVista"
	_bg_rect.texture = ThemeHelper.load_tex("res://assets/art/backdrops/title_bellwater_keep.png")
	_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg_rect)

	# Subtle warm left-side sunlit vignette so title & 4 buttons read effortlessly without dark navy boxes
	var shade := ColorRect.new()
	shade.name = "WarmAtmosphereVignette"
	shade.color = Color(0.14, 0.09, 0.06, 0.24)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	# 2. Gentle drifting golden sea-mist & lantern motes (soft radial texture, ZERO raw squares!)
	_motes_layer = Control.new()
	_motes_layer.name = "SeaMistMotes"
	_motes_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_motes_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_motes_layer)
	var mote_tex := ThemeHelper.load_tex("res://assets/ui/soft_mote.png")
	for i in range(16):
		var dot := TextureRect.new()
		dot.texture = mote_tex
		dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dot.stretch_mode = TextureRect.STRETCH_SCALE
		var sz := randf_range(10.0, 20.0)
		dot.size = Vector2(sz, sz)
		dot.modulate = Color(1.0, 0.94, 0.78, randf_range(0.14, 0.34))
		dot.position = Vector2(randf_range(80.0, 1220.0), randf_range(40.0, 680.0))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_motes_layer.add_child(dot)
		_motes.append({
			"node": dot,
			"vx": randf_range(6.0, 16.0),
			"vy": randf_range(-9.0, -3.0),
			"phase": randf_range(0.0, TAU)
		})

	# 3. Left-aligned Storybook Crest & 4-Item Menu Column (keeps Bellwater Keep tower completely clear!)
	var left_margin := MarginContainer.new()
	left_margin.name = "TitleColumn"
	left_margin.anchor_left = 0.0
	left_margin.anchor_top = 0.0
	left_margin.anchor_right = 0.44
	left_margin.anchor_bottom = 1.0
	left_margin.add_theme_constant_override("margin_left", 68)
	left_margin.add_theme_constant_override("margin_top", 72)
	left_margin.add_theme_constant_override("margin_bottom", 64)
	add_child(left_margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 26)
	left_margin.add_child(col)

	# Title Crest (Warm Parchment/Wood Medallion header — NO version or engine subtitle!)
	var crest_box := VBoxContainer.new()
	crest_box.name = "TitleCrest"
	crest_box.add_theme_constant_override("separation", 6)
	col.add_child(crest_box)

	var title_lbl := Label.new()
	title_lbl.name = "GameTitle"
	title_lbl.text = "BELLWATER"
	ThemeHelper.style_label(title_lbl, 66, Color(0.99, 0.96, 0.88, 1.0), "display")
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.14, 0.08, 0.04, 0.90))
	title_lbl.add_theme_constant_override("shadow_offset_x", 3)
	title_lbl.add_theme_constant_override("shadow_offset_y", 4)
	crest_box.add_child(title_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	# Clean warm cedar-and-parchment menu frame with ONLY 4 buttons
	var menu_panel := PanelContainer.new()
	menu_panel.name = "MenuPanel"
	menu_panel.custom_minimum_size = Vector2(310, 0)
	menu_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu_panel.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(18))
	col.add_child(menu_panel)

	var btn_box := VBoxContainer.new()
	btn_box.name = "MenuButtons"
	btn_box.add_theme_constant_override("separation", 12)
	menu_panel.add_child(btn_box)

	var btn_new := _add_menu_button(btn_box, "New Game", _on_new_game)
	_btn_continue = _add_menu_button(btn_box, "Continue", _on_continue)
	_btn_continue.disabled = not SaveManager.has_any_save()
	if _btn_continue.disabled:
		_btn_continue.modulate = Color(0.76, 0.72, 0.67, 0.88)
	var btn_settings := _add_menu_button(btn_box, "Settings", _on_open_settings)
	var btn_quit := _add_menu_button(btn_box, "Quit", _on_quit)

	_menu_buttons = [btn_new, _btn_continue, btn_settings, btn_quit]
	btn_new.grab_focus()
	_refresh_focus_labels(btn_new)

	_build_settings_overlay()


func _add_menu_button(parent: Node, label_text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label_text
	b.set_meta("base_label", label_text)
	b.custom_minimum_size = Vector2(270, 48)
	ThemeHelper.style_button(b, 22, true)
	b.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		cb.call()
	)
	b.focus_entered.connect(func():
		AudioManager.play_sfx("ui_move")
		_refresh_focus_labels(b)
	)
	parent.add_child(b)
	return b


func _refresh_focus_labels(active_btn: Button) -> void:
	for b in _menu_buttons:
		var base := str(b.get_meta("base_label", b.text))
		if b == active_btn and not b.disabled:
			b.text = ">  %s  <" % base
			b.modulate = Color(1.06, 1.02, 0.90, 1.0)
		else:
			b.text = base
			b.modulate = Color(0.76, 0.72, 0.67, 0.88) if b.disabled else Color(0.94, 0.92, 0.88, 1.0)


func _build_settings_overlay() -> void:
	_settings_overlay = Control.new()
	_settings_overlay.name = "SettingsOverlay"
	_settings_overlay.visible = false
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_settings_overlay)

	var dimmer := ColorRect.new()
	dimmer.color = Color(0.10, 0.07, 0.05, 0.58)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "SettingsPanel"
	panel.custom_minimum_size = Vector2(460, 340)
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(20, 24))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "SETTINGS"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(hdr, 28, ThemeHelper.INK_DARK, "display")
	vb.add_child(hdr)

	# Windowed / Fullscreen toggle
	var row_win := HBoxContainer.new()
	row_win.add_theme_constant_override("separation", 14)
	vb.add_child(row_win)
	var lbl_win := Label.new()
	lbl_win.text = "Display Mode"
	lbl_win.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeHelper.style_label(lbl_win, 21, ThemeHelper.INK_DARK, "semibold")
	row_win.add_child(lbl_win)

	_btn_fullscreen = Button.new()
	_btn_fullscreen.custom_minimum_size = Vector2(160, 40)
	ThemeHelper.style_button(_btn_fullscreen, 18, false)
	_btn_fullscreen.pressed.connect(_on_toggle_fullscreen)
	row_win.add_child(_btn_fullscreen)
	_refresh_settings_labels()

	# Music volume
	var lbl_m := Label.new()
	lbl_m.text = "Music Volume"
	ThemeHelper.style_label(lbl_m, 20, ThemeHelper.INK_DARK, "semibold")
	vb.add_child(lbl_m)
	_music_slider = HSlider.new()
	_music_slider.min_value = 0.0
	_music_slider.max_value = 1.0
	_music_slider.step = 0.05
	_music_slider.value = float(GameState.settings.get("music_volume", 0.85))
	_music_slider.value_changed.connect(func(v: float):
		GameState.settings["music_volume"] = v
		AudioManager.apply_volumes()
	)
	vb.add_child(_music_slider)

	# SFX volume
	var lbl_s := Label.new()
	lbl_s.text = "Effects Volume"
	ThemeHelper.style_label(lbl_s, 20, ThemeHelper.INK_DARK, "semibold")
	vb.add_child(lbl_s)
	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 1.0
	_sfx_slider.step = 0.05
	_sfx_slider.value = float(GameState.settings.get("sfx_volume", 0.90))
	_sfx_slider.value_changed.connect(func(v: float):
		GameState.settings["sfx_volume"] = v
		AudioManager.apply_volumes()
	)
	vb.add_child(_sfx_slider)

	var btn_close := Button.new()
	btn_close.text = "Close"
	btn_close.custom_minimum_size = Vector2(180, 44)
	btn_close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ThemeHelper.style_button(btn_close, 20, true)
	btn_close.pressed.connect(_on_close_settings)
	vb.add_child(btn_close)


func _refresh_settings_labels() -> void:
	if _btn_fullscreen:
		var fs := GameState.is_truthy(GameState.settings.get("fullscreen", false))
		_btn_fullscreen.text = "Fullscreen" if fs else "Windowed"


func _on_toggle_fullscreen() -> void:
	AudioManager.play_sfx("ui_confirm")
	var fs := not GameState.is_truthy(GameState.settings.get("fullscreen", false))
	GameState.settings["fullscreen"] = fs
	GameState.apply_window_mode()
	_refresh_settings_labels()


func _on_new_game() -> void:
	GameState.new_game()
	SceneRouter.go_to_overworld("oakhaven_pier", "default")


func _on_continue() -> void:
	var best_slot := -1
	var best_ts := ""
	for s in [1, 2, 3]:
		var sum := SaveManager.get_slot_summary(s)
		if not sum.is_empty():
			var ts := str(sum.get("saved_at", ""))
			if best_slot == -1 or ts > best_ts:
				best_slot = s
				best_ts = ts
	if best_slot != -1 and SaveManager.load_slot(best_slot):
		SceneRouter.go_to_overworld(GameState.current_map_id, "__saved__")


func _on_open_settings() -> void:
	_settings_overlay.visible = true
	_btn_fullscreen.grab_focus()


func _on_close_settings() -> void:
	AudioManager.play_sfx("ui_cancel")
	_settings_overlay.visible = false
	if _menu_buttons.size() > 0:
		_menu_buttons[0].grab_focus()


func _on_quit() -> void:
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if _settings_overlay.visible and event.is_action_pressed("ui_cancel"):
		_on_close_settings()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var vp := get_viewport_rect().size
	for m in _motes:
		var dot: Control = m["node"]
		dot.position.x += float(m["vx"]) * delta
		dot.position.y += float(m["vy"]) * delta
		m["phase"] = float(m["phase"]) + delta * 1.4
		dot.modulate.a = 0.16 + 0.14 * sin(float(m["phase"]))
		if dot.position.x > vp.x + 20.0:
			dot.position.x = -16.0
		if dot.position.y < -20.0:
			dot.position.y = vp.y + 16.0


func _on_resized() -> void:
	pass
