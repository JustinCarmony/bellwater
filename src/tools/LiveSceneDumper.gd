extends Node
## LiveSceneDumper — Headless Godot 4.7.2 Live SceneTree + Control DOM Exporter.
## Mounts live scenes at 1280x720 and 1280x800 (MacBook Pro 16:10), settles layout,
## and exports full 2D world sprites (with Camera2D & Y-sort) + Control DOM for Pillow compositing.

var _out_dir: String = ""


func _ready() -> void:
	_out_dir = ProjectSettings.globalize_path("res://").path_join("screenshots/dom")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run_all")


func _run_all() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	var shots := [
		{"name": "01_title_720p", "vp": Vector2i(1280, 720), "kind": "title"},
		{"name": "01_title_16x10", "vp": Vector2i(1280, 800), "kind": "title"},
		{"name": "02_oakhaven_pier_720p", "vp": Vector2i(1280, 720), "kind": "pier"},
		{"name": "02_oakhaven_pier_16x10", "vp": Vector2i(1280, 800), "kind": "pier"},
		{"name": "03_oakhaven_inn_720p", "vp": Vector2i(1280, 720), "kind": "inn"},
		{"name": "03_oakhaven_inn_16x10", "vp": Vector2i(1280, 800), "kind": "inn"},
		{"name": "04_opening_cutscene_720p", "vp": Vector2i(1280, 720), "kind": "cutscene"},
		{"name": "04_opening_cutscene_16x10", "vp": Vector2i(1280, 800), "kind": "cutscene"},
		{"name": "05_battle_active_720p", "vp": Vector2i(1280, 720), "kind": "battle"},
		{"name": "05_battle_active_16x10", "vp": Vector2i(1280, 800), "kind": "battle"},
		{"name": "06_battle_pair_art_720p", "vp": Vector2i(1280, 720), "kind": "pair_art"},
		{"name": "06_battle_pair_art_16x10", "vp": Vector2i(1280, 800), "kind": "pair_art"},
		{"name": "07_pause_party_720p", "vp": Vector2i(1280, 720), "kind": "pause_party"},
		{"name": "07_pause_party_16x10", "vp": Vector2i(1280, 800), "kind": "pause_party"},
		{"name": "07b_pause_6hero_720p", "vp": Vector2i(1280, 720), "kind": "pause_6hero"},
		{"name": "08_bellwater_keep_tier3_720p", "vp": Vector2i(1280, 720), "kind": "keep_tier3"},
		{"name": "09_bellwater_hall_720p", "vp": Vector2i(1280, 720), "kind": "bellwater_hall"},
		{"name": "10_salt_pans_720p", "vp": Vector2i(1280, 720), "kind": "salt_pans"},
		{"name": "11_boss_matriarch_6hero_720p", "vp": Vector2i(1280, 720), "kind": "boss_matriarch"},
		{"name": "11_boss_matriarch_6hero_16x10", "vp": Vector2i(1280, 800), "kind": "boss_matriarch"},
		{"name": "11b_boss_matriarch_3f3b_720p", "vp": Vector2i(1280, 720), "kind": "boss_matriarch_3f3b"},
		{"name": "11c_boss_matriarch_6f0b_720p", "vp": Vector2i(1280, 720), "kind": "boss_matriarch_6f0b"},
		{"name": "11d_boss_matriarch_0f6b_720p", "vp": Vector2i(1280, 720), "kind": "boss_matriarch_0f6b"},
		{"name": "11d_boss_matriarch_0f6b_16x10", "vp": Vector2i(1280, 800), "kind": "boss_matriarch_0f6b"},
		{"name": "12_duel_nadia_720p", "vp": Vector2i(1280, 720), "kind": "duel_nadia"},
		{"name": "12_duel_nadia_16x10", "vp": Vector2i(1280, 800), "kind": "duel_nadia"},
		{"name": "13_warroom_table_720p", "vp": Vector2i(1280, 720), "kind": "warroom"},
		{"name": "13_warroom_table_16x10", "vp": Vector2i(1280, 800), "kind": "warroom"},
		{"name": "14_highbridge_market_720p", "vp": Vector2i(1280, 720), "kind": "highbridge"},
		{"name": "15_sluice_citadel_720p", "vp": Vector2i(1280, 720), "kind": "citadel"},
		{"name": "16_ending_compact_720p", "vp": Vector2i(1280, 720), "kind": "ending"},
		{"name": "16_ending_compact_16x10", "vp": Vector2i(1280, 800), "kind": "ending"},
		# True canvas_items + expand shipping parity captures (1080p = 1280x720 scaled 1.5x; MacBook Pro 16" = 1280x827 scaled 1.35x -> 1728x1117!)
		{"name": "01_title_1080p", "vp": Vector2i(1280, 720), "out_vp": Vector2i(1920, 1080), "kind": "title"},
		{"name": "02_oakhaven_pier_1080p", "vp": Vector2i(1280, 720), "out_vp": Vector2i(1920, 1080), "kind": "pier"},
		{"name": "07b_pause_6hero_1080p", "vp": Vector2i(1280, 720), "out_vp": Vector2i(1920, 1080), "kind": "pause_6hero"},
		{"name": "08_bellwater_keep_tier3_1080p", "vp": Vector2i(1280, 720), "out_vp": Vector2i(1920, 1080), "kind": "keep_tier3"},
		{"name": "11_boss_matriarch_6hero_1080p", "vp": Vector2i(1280, 720), "out_vp": Vector2i(1920, 1080), "kind": "boss_matriarch"},
		{"name": "12_duel_nadia_1080p", "vp": Vector2i(1280, 720), "out_vp": Vector2i(1920, 1080), "kind": "duel_nadia"},
		{"name": "13_warroom_table_1080p", "vp": Vector2i(1280, 720), "out_vp": Vector2i(1920, 1080), "kind": "warroom"},
		{"name": "16_ending_compact_1080p", "vp": Vector2i(1280, 720), "out_vp": Vector2i(1920, 1080), "kind": "ending"},
		{"name": "11_boss_matriarch_mbp16", "vp": Vector2i(1280, 827), "out_vp": Vector2i(1728, 1117), "kind": "boss_matriarch"},
		{"name": "13_warroom_table_mbp16", "vp": Vector2i(1280, 827), "out_vp": Vector2i(1728, 1117), "kind": "warroom"},
	]

	for s in shots:
		await _capture_shot(s)

	print("DOM_DUMP_COMPLETE: %d shots" % shots.size())
	get_tree().quit(0)


func _capture_shot(spec: Dictionary) -> void:
	var vp: Vector2i = spec["vp"]
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_tree().root.content_scale_size = vp
	get_tree().root.size = vp
	GameState.new_game()
	var kind := str(spec["kind"])
	# Only skip opening cutscene on non-cutscene exploration captures; let cutscene run REAL opening_oakhaven!
	if kind != "cutscene":
		GameState.set_flag("opening_pier_seen", true)

	var scene_node: Node = null
	match kind:
		"title":
			scene_node = (load("res://src/ui/TitleScreen.tscn") as PackedScene).instantiate()
		"pier":
			SceneRouter.pending_map_id = "oakhaven_pier"
			SceneRouter.pending_spawn_id = "default"
			scene_node = (load("res://src/overworld/OverworldScene.tscn") as PackedScene).instantiate()
		"inn":
			SceneRouter.pending_map_id = "oakhaven_inn"
			SceneRouter.pending_spawn_id = "default"
			scene_node = (load("res://src/overworld/OverworldScene.tscn") as PackedScene).instantiate()
		"cutscene":
			SceneRouter.pending_map_id = "oakhaven_pier"
			SceneRouter.pending_spawn_id = "default"
			scene_node = (load("res://src/overworld/OverworldScene.tscn") as PackedScene).instantiate()
		"battle", "pair_art":
			SceneRouter.pending_encounter_id = "oakhaven_lock_skirmish"
			scene_node = (load("res://src/battle/BattleScene.tscn") as PackedScene).instantiate()
		"pause_party":
			SceneRouter.pending_map_id = "oakhaven_pier"
			SceneRouter.pending_spawn_id = "default"
			scene_node = (load("res://src/overworld/OverworldScene.tscn") as PackedScene).instantiate()
		"pause_6hero":
			GameState.story_lock_hero("nadia")
			for cid in ["maren", "pietro", "clara", "dario", "ines", "matteo", "rosa", "lukas", "elena", "farid", "tessa", "goran", "noemi", "henrik"]:
				GameState.recruit_hero(cid, true)
			GameState.playtime_seconds = 4815.0
			SceneRouter.pending_map_id = "bellwater_keep"
			SceneRouter.pending_spawn_id = "default"
			GameState.set_flag("bellwater_keep_arrived", true)
			scene_node = (load("res://src/overworld/OverworldScene.tscn") as PackedScene).instantiate()
		"keep_tier3":
			for cid in ["maren", "pietro", "clara", "dario", "ines", "matteo", "rosa", "lukas", "elena", "farid", "tessa", "goran", "noemi"]:
				GameState.recruit_hero(cid, false)
			GameState.set_flag("bellwater_keep_arrived", true)
			SceneRouter.pending_map_id = "bellwater_keep"
			SceneRouter.pending_spawn_id = "default"
			scene_node = (load("res://src/overworld/OverworldScene.tscn") as PackedScene).instantiate()
		"bellwater_hall":
			for cid in ["maren", "clara", "lukas", "elena", "noemi"]:
				GameState.recruit_hero(cid, false)
			SceneRouter.pending_map_id = "bellwater_hall"
			SceneRouter.pending_spawn_id = "default"
			scene_node = (load("res://src/overworld/OverworldScene.tscn") as PackedScene).instantiate()
		"salt_pans":
			GameState.set_flag("salt_pans_intro_seen", true)
			SceneRouter.pending_map_id = "salt_pans"
			SceneRouter.pending_spawn_id = "after_battle"
			scene_node = (load("res://src/overworld/OverworldScene.tscn") as PackedScene).instantiate()
		"boss_matriarch", "boss_matriarch_3f3b", "boss_matriarch_6f0b", "boss_matriarch_0f6b":
			GameState.story_lock_hero("nadia")
			GameState.recruit_hero("dario", true)
			GameState.recruit_hero("clara", true)
			GameState.recruit_hero("pietro", true)
			if kind == "boss_matriarch_3f3b":
				for i in range(6):
					GameState.get_hero(GameState.active_party[i])["row"] = "front" if i < 3 else "back"
			elif kind == "boss_matriarch_6f0b":
				for i in range(6):
					GameState.get_hero(GameState.active_party[i])["row"] = "front"
			elif kind == "boss_matriarch_0f6b":
				for i in range(6):
					GameState.get_hero(GameState.active_party[i])["row"] = "back"
			SceneRouter.pending_encounter_id = "salt_pans_boss"
			scene_node = (load("res://src/battle/BattleScene.tscn") as PackedScene).instantiate()
		"duel_nadia":
			SceneRouter.pending_duel_id = "duel_nadia_walkway"
			scene_node = (load("res://src/duel/DuelScene.tscn") as PackedScene).instantiate()
		"warroom":
			SceneRouter.pending_war_id = "war_causeway_defense"
			scene_node = (load("res://src/warroom/WarRoomScene.tscn") as PackedScene).instantiate()
		"highbridge":
			GameState.set_flag("highbridge_intro_seen", true)
			SceneRouter.pending_map_id = "highbridge_market"
			SceneRouter.pending_spawn_id = "after_duel"
			scene_node = (load("res://src/overworld/OverworldScene.tscn") as PackedScene).instantiate()
		"citadel":
			GameState.set_flag("citadel_intro_seen", true)
			GameState.set_flag("citadel_outer_gate_won", true)
			SceneRouter.pending_map_id = "sluice_citadel"
			SceneRouter.pending_spawn_id = "after_battle"
			scene_node = (load("res://src/overworld/OverworldScene.tscn") as PackedScene).instantiate()
		"ending":
			for cid in ["maren", "pietro", "clara", "dario", "ines", "matteo", "rosa", "lukas", "elena", "farid", "tessa", "goran", "noemi", "henrik"]:
				GameState.recruit_hero(cid, false)
			GameState.set_flag("duel_nadia_won", true)
			GameState.playtime_seconds = 11472.0
			scene_node = (load("res://src/ui/EndingScreen.tscn") as PackedScene).instantiate()

	get_tree().root.add_child(scene_node)
	for _i in range(5):
		await get_tree().process_frame

	if kind == "pier":
		# Walk Tomas near Nadia on open sunlit pier flagstones (real exploration state!)
		scene_node.move_player_to(Vector2(1095, 565), "right")
	elif kind == "battle":
		# Real untouched first turn state (Sera's real live turn, full arena + active brass ring + enemy plaques!)
		pass
	elif kind == "pair_art":
		scene_node.show_live_pair_art_preview()
	elif kind == "pause_party" or kind == "pause_6hero":
		if kind == "pause_party":
			scene_node.move_player_to(Vector2(1140, 560), "right")
		scene_node._open_pause_menu()

	for _i in range(4):
		await get_tree().process_frame

	var dump := _serialize_tree(scene_node, vp)
	dump["shot_name"] = str(spec["name"])
	dump["viewport"] = [vp.x, vp.y]
	if spec.has("out_vp"):
		var ovp: Vector2i = spec["out_vp"]
		dump["output_viewport"] = [ovp.x, ovp.y]

	var out_path := "%s/%s.json" % [_out_dir, str(spec["name"])]
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(dump, "  "))
	f.close()
	print("DUMPED: %s (%d items)" % [str(spec["name"]), (dump["items"] as Array).size()])

	scene_node.queue_free()
	for _i in range(3):
		await get_tree().process_frame


func _serialize_tree(scene_root: Node, vp: Vector2i) -> Dictionary:
	# Find active Camera2D if present
	var cam_center := Vector2(vp.x * 0.5, vp.y * 0.5)
	var has_cam := false
	var cam := _find_camera(scene_root)
	if cam != null:
		has_cam = true
		var cp := cam.global_position
		# Clamp camera to limits just like Godot 2D renderer
		var half_w := vp.x * 0.5
		var half_h := vp.y * 0.5
		if cam.limit_right > cam.limit_left:
			var max_x := maxf(float(cam.limit_left) + half_w, float(cam.limit_right) - half_w)
			cp.x = clampf(cp.x, float(cam.limit_left) + half_w, max_x)
		if cam.limit_bottom > cam.limit_top:
			var max_y := maxf(float(cam.limit_top) + half_h, float(cam.limit_bottom) - half_h)
			cp.y = clampf(cp.y, float(cam.limit_top) + half_h, max_y)
		cam_center = cp

	var items: Array = []
	var order_counter := [0]
	_walk_node(scene_root, items, order_counter, 0, 0, false, false, cam_center, vp, has_cam)
	return {
		"has_camera": has_cam,
		"camera_center": [cam_center.x, cam_center.y],
		"items": items
	}


func _find_camera(node: Node) -> Camera2D:
	if node is Camera2D and (node as Camera2D).enabled:
		return node as Camera2D
	for ch in node.get_children():
		var found := _find_camera(ch)
		if found != null:
			return found
	return null


func _col_to_arr(c: Color) -> Array:
	return [c.r, c.g, c.b, c.a]


func _tex_path(tex: Texture2D) -> String:
	if tex == null:
		return ""
	if tex.resource_path != "":
		return tex.resource_path
	return ""


func _font_path(f: Font) -> String:
	if f == null:
		return ""
	if f.resource_path != "":
		return f.resource_path
	return ""


func _serialize_stylebox(sb: StyleBox) -> Dictionary:
	if sb == null:
		return {}
	if sb is StyleBoxTexture:
		var st := sb as StyleBoxTexture
		return {
			"kind": "texture",
			"texture": _tex_path(st.texture),
			"margins": [st.texture_margin_left, st.texture_margin_top, st.texture_margin_right, st.texture_margin_bottom],
			"modulate": _col_to_arr(st.modulate_color)
		}
	elif sb is StyleBoxFlat:
		var sf := sb as StyleBoxFlat
		return {
			"kind": "flat",
			"bg_color": _col_to_arr(sf.bg_color),
			"border_color": _col_to_arr(sf.border_color),
			"border_width": [sf.border_width_left, sf.border_width_top, sf.border_width_right, sf.border_width_bottom],
			"corner_radius": sf.corner_radius_top_left
		}
	return {}


func _walk_node(node: Node, items: Array, order: Array, canvas_layer: int, parent_z: int, in_ysort: bool, ysort_root_y: Variant, cam_center: Vector2, vp: Vector2i, has_cam: bool) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is CanvasLayer:
		if not (node as CanvasLayer).visible:
			return
		canvas_layer = (node as CanvasLayer).layer
		parent_z = 0

	var eff_z := parent_z
	if node is CanvasItem:
		var ci := node as CanvasItem
		eff_z = (parent_z + ci.z_index) if ci.z_as_relative else ci.z_index

	var next_ysort := in_ysort
	var next_sort_y: Variant = ysort_root_y
	if node is Node2D:
		var n2 := node as Node2D
		if n2.y_sort_enabled:
			next_ysort = true
		elif in_ysort and typeof(ysort_root_y) == TYPE_BOOL:
			# Direct child of WorldSort: its Y governs all its children (sprite + shadow)!
			next_sort_y = n2.global_position.y

	var is_screen_space := (canvas_layer > 0) or (not has_cam)
	var cam_off := Vector2.ZERO if is_screen_space else (Vector2(vp.x * 0.5, vp.y * 0.5) - cam_center)

	if node is Line2D:
		var ln := node as Line2D
		var pts: Array = []
		for pt in ln.points:
			var gp := ln.to_global(pt) + cam_off
			pts.append([gp.x, gp.y])
		if pts.size() >= 2:
			items.append({
				"type": "line2d",
				"name": ln.name,
				"order": order[0],
				"layer": canvas_layer,
				"z": eff_z,
				"in_ysort": false,
				"sort_y": 0.0,
				"points": pts,
				"width": ln.width,
				"color": _col_to_arr(ln.default_color),
				"modulate": _col_to_arr(ln.modulate)
			})
			order[0] += 1
	elif node is Sprite2D:
		var sp := node as Sprite2D
		var tp := _tex_path(sp.texture)
		if tp != "":
			var sz := sp.texture.get_size()
			var gp := sp.global_position + cam_off
			var sc := sp.global_scale
			var sp_item := {
				"type": "sprite2d",
				"name": sp.name,
				"order": order[0],
				"layer": canvas_layer,
				"z": eff_z,
				"in_ysort": in_ysort,
				"sort_y": float(next_sort_y) if typeof(next_sort_y) != TYPE_BOOL else sp.global_position.y,
				"texture": tp,
				"tex_size": [sz.x, sz.y],
				"hframes": sp.hframes,
				"vframes": sp.vframes,
				"frame": sp.frame,
				"centered": sp.centered,
				"offset": [sp.offset.x, sp.offset.y],
				"pos": [gp.x, gp.y],
				"scale": [sc.x, sc.y],
				"skew": sp.skew,
				"flip_h": sp.flip_h,
				"modulate": _col_to_arr(sp.modulate)
			}
			if sp.has_meta("is_cast_shadow"):
				sp_item["is_cast_shadow"] = true
				sp_item["shadow_tint"] = sp.get_meta("shadow_tint")
			if sp.material is CanvasItemMaterial:
				var cim := sp.material as CanvasItemMaterial
				if cim.blend_mode == CanvasItemMaterial.BLEND_MODE_MUL:
					sp_item["blend_mul"] = true
			elif sp.material is ShaderMaterial:
				var sm := sp.material as ShaderMaterial
				var amb = sm.get_shader_parameter("ambient_tint")
				var bnc = sm.get_shader_parameter("ground_bounce_color")
				if amb is Vector3 and bnc is Vector3:
					sp_item["ground_shader"] = {
						"ambient": [amb.x, amb.y, amb.z],
						"bounce": [bnc.x, bnc.y, bnc.z],
						"bounce_strength": float(sm.get_shader_parameter("ground_bounce_strength")),
						"ink_lift": float(sm.get_shader_parameter("ink_lift_strength"))
					}
			items.append(sp_item)
			order[0] += 1
	elif node is Control:
		var c := node as Control
		var r := c.get_global_rect()
		if not is_screen_space and (c.get_parent() is Node2D):
			r.position += cam_off
		var base := {
			"name": c.name,
			"order": order[0],
			"layer": canvas_layer,
			"z": eff_z,
			"in_ysort": false,
			"sort_y": 0.0,
			"rect": [r.position.x, r.position.y, r.size.x, r.size.y],
			"modulate": _col_to_arr(c.modulate)
		}
		if c is TextureRect:
			var tr := c as TextureRect
			var tp := _tex_path(tr.texture)
			if tp != "":
				base["type"] = "texture_rect"
				base["texture"] = tp
				base["stretch_mode"] = tr.stretch_mode
				base["flip_h"] = tr.flip_h
				if tr.has_meta("is_paper_grain"):
					base["is_paper_grain"] = true
				if tr.material is CanvasItemMaterial and (tr.material as CanvasItemMaterial).blend_mode == CanvasItemMaterial.BLEND_MODE_MUL:
					base["blend_mul"] = true
				items.append(base)
				order[0] += 1
		elif c is ColorRect:
			var cr := c as ColorRect
			base["type"] = "color_rect"
			base["color"] = _col_to_arr(cr.color)
			items.append(base)
			order[0] += 1
		elif c is PanelContainer or c is Panel:
			var sb := c.get_theme_stylebox("panel")
			base["type"] = "panel"
			base["stylebox"] = _serialize_stylebox(sb)
			items.append(base)
			order[0] += 1
		elif c is ProgressBar:
			var pb := c as ProgressBar
			base["type"] = "progress_bar"
			base["ratio"] = clampf((pb.value - pb.min_value) / maxf(0.001, pb.max_value - pb.min_value), 0.0, 1.0)
			base["bg_style"] = _serialize_stylebox(pb.get_theme_stylebox("background"))
			base["fill_style"] = _serialize_stylebox(pb.get_theme_stylebox("fill"))
			items.append(base)
			order[0] += 1
		elif c is Button:
			var b := c as Button
			var st_name := "disabled" if b.disabled else "normal"
			base["type"] = "button"
			base["text"] = b.text
			base["disabled"] = b.disabled
			base["stylebox"] = _serialize_stylebox(b.get_theme_stylebox(st_name))
			base["font"] = _font_path(b.get_theme_font("font"))
			base["font_size"] = b.get_theme_font_size("font_size")
			base["font_color"] = _col_to_arr(b.get_theme_color("font_disabled_color" if b.disabled else "font_color"))
			items.append(base)
			order[0] += 1
		elif c is Label:
			var l := c as Label
			if l.text.strip_edges() != "":
				base["type"] = "label"
				base["text"] = l.text
				base["font"] = _font_path(l.get_theme_font("font"))
				base["font_size"] = l.get_theme_font_size("font_size")
				base["font_color"] = _col_to_arr(l.get_theme_color("font_color"))
				base["h_align"] = l.horizontal_alignment
				base["autowrap"] = l.autowrap_mode != TextServer.AUTOWRAP_OFF
				base["shadow_color"] = _col_to_arr(l.get_theme_color("font_shadow_color")) if l.has_theme_color_override("font_shadow_color") else []
				items.append(base)
				order[0] += 1

	for ch in node.get_children():
		_walk_node(ch, items, order, canvas_layer, eff_z, next_ysort, next_sort_y, cam_center, vp, has_cam)
