extends CanvasLayer
## CutscenePlayer — Executes choreographed RPG cutscenes (walk_to, face, emote, camera_pan, shake)
## + warm parchment dialogue box with expressive hand-painted watercolor portrait busts.

signal cutscene_finished(next_action: Dictionary)

var _host: Node = null
var _root: Control
var _portrait_left: TextureRect
var _portrait_right: TextureRect
var _dialogue_panel: PanelContainer
var _speaker_panel: PanelContainer
var _speaker_lbl: Label
var _body_lbl: Label
var _continue_lbl: Label
var _choice_box: VBoxContainer
var _discard_bin: Node

var _steps: Array = []
var _step_idx: int = 0
var _waiting_advance: bool = false
var _waiting_choice: bool = false
var _running: bool = false
var _pending_action: Dictionary = {}


func _ready() -> void:
	layer = 30
	_discard_bin = Node.new()
	_discard_bin.name = "DiscardBin"
	add_child(_discard_bin)
	_build_ui()
	_root.visible = false


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "CutsceneRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	# Subtle warm backing halo behind portraits so characters separate crisply from sunlit stone
	var back_left := PanelContainer.new()
	back_left.name = "PortraitBackLeft"
	back_left.anchor_left = 0.0
	back_left.anchor_right = 0.0
	back_left.anchor_top = 1.0
	back_left.anchor_bottom = 1.0
	back_left.offset_left = 54
	back_left.offset_right = 310
	back_left.offset_top = -414
	back_left.offset_bottom = -146
	var halo_sb := StyleBoxFlat.new()
	halo_sb.bg_color = Color(0.95, 0.90, 0.80, 0.56)
	halo_sb.border_color = Color(0.45, 0.31, 0.19, 0.45)
	halo_sb.set_border_width_all(2)
	halo_sb.set_corner_radius_all(12)
	back_left.add_theme_stylebox_override("panel", halo_sb)
	back_left.visible = false
	_root.add_child(back_left)

	var back_right := PanelContainer.new()
	back_right.name = "PortraitBackRight"
	back_right.anchor_left = 1.0
	back_right.anchor_right = 1.0
	back_right.anchor_top = 1.0
	back_right.anchor_bottom = 1.0
	back_right.offset_left = -310
	back_right.offset_right = -54
	back_right.offset_top = -414
	back_right.offset_bottom = -146
	back_right.add_theme_stylebox_override("panel", halo_sb)
	back_right.visible = false
	_root.add_child(back_right)

	# Expressive Hand-Painted Watercolor Portrait Busts (positioned cleanly above dialogue tray!)
	_portrait_left = TextureRect.new()
	_portrait_left.name = "PortraitLeft"
	_portrait_left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_left.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_left.anchor_left = 0.0
	_portrait_left.anchor_right = 0.0
	_portrait_left.anchor_top = 1.0
	_portrait_left.anchor_bottom = 1.0
	_portrait_left.offset_left = 48
	_portrait_left.offset_right = 316
	_portrait_left.offset_top = -420
	_portrait_left.offset_bottom = -148
	_portrait_left.visible = false
	_root.add_child(_portrait_left)

	_portrait_right = TextureRect.new()
	_portrait_right.name = "PortraitRight"
	_portrait_right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_right.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_right.anchor_left = 1.0
	_portrait_right.anchor_right = 1.0
	_portrait_right.anchor_top = 1.0
	_portrait_right.anchor_bottom = 1.0
	_portrait_right.offset_left = -316
	_portrait_right.offset_right = -48
	_portrait_right.offset_top = -420
	_portrait_right.offset_bottom = -148
	_portrait_right.flip_h = true
	_portrait_right.visible = false
	_root.add_child(_portrait_right)

	# Bottom Warm Parchment Dialogue Box (intimate proportions, crisp reading measure!)
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.name = "DialoguePanel"
	_dialogue_panel.anchor_left = 0.08
	_dialogue_panel.anchor_right = 0.92
	_dialogue_panel.anchor_top = 1.0
	_dialogue_panel.anchor_bottom = 1.0
	_dialogue_panel.offset_top = -152
	_dialogue_panel.offset_bottom = -18
	_dialogue_panel.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(18, 26))
	_root.add_child(_dialogue_panel)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 6)
	_dialogue_panel.add_child(dvb)

	_body_lbl = Label.new()
	_body_lbl.name = "DialogueText"
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ThemeHelper.style_label(_body_lbl, 24, ThemeHelper.INK_DARK, "body")
	dvb.add_child(_body_lbl)

	_continue_lbl = Label.new()
	_continue_lbl.name = "AdvanceHint"
	_continue_lbl.text = "Press [E] or Space"
	_continue_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ThemeHelper.style_label(_continue_lbl, 16, ThemeHelper.INK_MUTED, "italic")
	dvb.add_child(_continue_lbl)

	# Cedar-Wood & Brass Speaker Nameplate resting cleanly on top-left edge of dialogue box
	_speaker_panel = PanelContainer.new()
	_speaker_panel.name = "SpeakerPlate"
	_speaker_panel.anchor_left = 0.10
	_speaker_panel.anchor_right = 0.10
	_speaker_panel.anchor_top = 1.0
	_speaker_panel.anchor_bottom = 1.0
	_speaker_panel.offset_left = 0
	_speaker_panel.offset_right = 240
	_speaker_panel.offset_top = -182
	_speaker_panel.offset_bottom = -142
	_speaker_panel.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(8))
	_root.add_child(_speaker_panel)

	_speaker_lbl = Label.new()
	_speaker_lbl.name = "SpeakerName"
	_speaker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_speaker_lbl, 20, ThemeHelper.CREAM_TEXT, "display")
	_speaker_panel.add_child(_speaker_lbl)

	# Choice Box (floating cleanly above right side of dialogue panel)
	_choice_box = VBoxContainer.new()
	_choice_box.name = "ChoiceBox"
	_choice_box.anchor_left = 0.50
	_choice_box.anchor_right = 0.92
	_choice_box.anchor_top = 1.0
	_choice_box.anchor_bottom = 1.0
	_choice_box.offset_top = -360
	_choice_box.offset_bottom = -190
	_choice_box.add_theme_constant_override("separation", 8)
	_choice_box.visible = false
	_root.add_child(_choice_box)


func is_running() -> bool:
	return _running


func start_scene(scene_id: String, host: Node) -> void:
	var sc := DataRegistry.get_dialogue(scene_id)
	if sc.is_empty():
		return
	_host = host
	_steps = sc.get("steps", []).duplicate(true)
	_step_idx = 0
	_running = true
	_pending_action = {}
	_waiting_advance = false
	_waiting_choice = false
	_root.visible = true
	_dialogue_panel.visible = false
	_speaker_panel.visible = false
	_portrait_left.visible = false
	_portrait_right.visible = false
	_choice_box.visible = false
	_run_next_step()


func show_snapshot_line(speaker: String, portrait_id: String, side: String, line_text: String) -> void:
	## Deterministic helper for live visual rendering & tests
	_running = true
	_root.visible = true
	_dialogue_panel.visible = true
	_speaker_panel.visible = true
	_speaker_lbl.text = speaker
	_body_lbl.text = line_text
	_choice_box.visible = false
	_set_portrait(portrait_id, side)


func _set_portrait(portrait_id: String, side: String) -> void:
	var tex := ThemeHelper.load_tex("res://assets/art/portraits/%s.png" % portrait_id) if portrait_id != "" else null
	var bl := _root.get_node_or_null("PortraitBackLeft") as Control
	var br := _root.get_node_or_null("PortraitBackRight") as Control
	if side == "right":
		_portrait_right.texture = tex
		_portrait_right.visible = tex != null
		_portrait_right.modulate = Color(1, 1, 1, 1)
		_portrait_left.modulate = Color(0.75, 0.70, 0.65, 0.85)
		if br: br.visible = tex != null
	else:
		_portrait_left.texture = tex
		_portrait_left.visible = tex != null
		_portrait_left.modulate = Color(1, 1, 1, 1)
		_portrait_right.modulate = Color(0.75, 0.70, 0.65, 0.85)
		if bl: bl.visible = tex != null


func _run_next_step() -> void:
	while _step_idx < _steps.size():
		var step: Dictionary = _steps[_step_idx]
		_step_idx += 1
		var stype := str(step.get("type", ""))
		match stype:
			"say":
				_dialogue_panel.visible = true
				_speaker_panel.visible = true
				_speaker_lbl.text = str(step.get("speaker", ""))
				_body_lbl.text = str(step.get("text", ""))
				_set_portrait(str(step.get("portrait", "")), str(step.get("side", "left")))
				_waiting_advance = true
				AudioManager.play_sfx("ui_move")
				return
			"choice":
				_show_choices(step)
				return
			"walk_to":
				if _host and _host.has_method("choreo_walk_to"):
					var pos_arr: Array = step.get("pos", [0, 0])
					await _host.choreo_walk_to(str(step.get("actor", "player")), Vector2(float(pos_arr[0]), float(pos_arr[1])), float(step.get("speed", 180.0)))
			"face":
				if _host and _host.has_method("choreo_face"):
					_host.choreo_face(str(step.get("actor", "player")), str(step.get("dir", "down")))
			"emote":
				if _host and _host.has_method("choreo_emote"):
					await _host.choreo_emote(str(step.get("actor", "player")), str(step.get("icon", "!")))
			"camera_pan":
				if _host and _host.has_method("choreo_camera_pan"):
					var p_arr: Array = step.get("pos", [640, 360])
					await _host.choreo_camera_pan(Vector2(float(p_arr[0]), float(p_arr[1])), float(step.get("duration", 0.7)))
			"camera_return":
				if _host and _host.has_method("choreo_camera_return"):
					await _host.choreo_camera_return(float(step.get("duration", 0.6)))
			"shake":
				if _host and _host.has_method("choreo_shake"):
					await _host.choreo_shake(float(step.get("intensity", 5.0)), float(step.get("duration", 0.25)))
			"pause":
				if DisplayServer.get_name() != "headless":
					await get_tree().create_timer(float(step.get("duration", 0.4))).timeout
			"play_sfx":
				AudioManager.play_sfx(str(step.get("sfx", "")))
			"play_music":
				AudioManager.play_music(str(step.get("music", "")), true)
			"set_flag":
				GameState.set_flag(str(step.get("flag", "")), step.get("value", true))
			"set_objective":
				GameState.objective_text = str(step.get("text", ""))
				GameState.add_journal(GameState.objective_text)
			"jump_scene":
				var next_id := str(step.get("scene", ""))
				var next_sc := DataRegistry.get_dialogue(next_id)
				if not next_sc.is_empty():
					_steps = next_sc.get("steps", []).duplicate(true)
					_step_idx = 0
			"start_battle":
				_pending_action = {"type": "battle", "encounter_id": str(step.get("encounter_id", ""))}
				_finish()
				return
			"transition_map":
				_pending_action = {
					"type": "map",
					"map_id": str(step.get("map_id", "")),
					"spawn_id": str(step.get("spawn_id", "default"))
				}
				_finish()
				return
	_finish()


func _show_choices(step: Dictionary) -> void:
	_waiting_choice = true
	_dialogue_panel.visible = true
	_body_lbl.text = str(step.get("prompt", "Choose:"))
	_choice_box.visible = true
	ThemeHelper.safe_clear_children(_choice_box, _discard_bin)
	var first_btn: Button = null
	for opt in step.get("options", []):
		var b := Button.new()
		b.text = str(opt.get("label", "..."))
		b.custom_minimum_size = Vector2(0, 44)
		ThemeHelper.style_button(b, 19, false)
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_confirm")
			_on_choice_picked(opt)
		)
		_choice_box.add_child(b)
		if first_btn == null:
			first_btn = b
	if first_btn != null:
		first_btn.grab_focus()


func _on_choice_picked(opt: Dictionary) -> void:
	_waiting_choice = false
	ThemeHelper.safe_clear_children(_choice_box, _discard_bin)
	_choice_box.visible = false
	var act := str(opt.get("action", ""))
	if act == "rest_inn":
		GameState.rest_party()
		AudioManager.play_sfx("heal_chime")
		_steps = [{
			"type": "say",
			"speaker": "Maren",
			"portrait": "maren_neutral",
			"side": "right",
			"text": "Fresh bread and warm cider. Everyone's back on their feet — mind the wet stones out there."
		}]
		_step_idx = 0
		_run_next_step()
		return
	elif act == "close":
		_finish()
		return
	var next_id := str(opt.get("next_scene", ""))
	if next_id != "":
		var sc := DataRegistry.get_dialogue(next_id)
		if not sc.is_empty():
			_steps = sc.get("steps", []).duplicate(true)
			_step_idx = 0
			_run_next_step()
			return
	_run_next_step()


func _finish() -> void:
	_running = false
	_waiting_advance = false
	_waiting_choice = false
	_root.visible = false
	cutscene_finished.emit(_pending_action)


func _unhandled_input(event: InputEvent) -> void:
	if not _running or not _waiting_advance or _waiting_choice:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		_waiting_advance = false
		get_viewport().set_input_as_handled()
		_run_next_step()
