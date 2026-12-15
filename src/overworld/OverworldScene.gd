extends Node2D
## OverworldScene — Lush Hand-Painted Coastal Overworld with Y-Sorted Architecture & Occlusion Layers,
## Polygon Walkmeshes, Per-Map Actor Scale, Soft Elliptical Contact Shadows, Contextual-Only Interact Tag,
## Soft Radial Atmosphere Particles, and Screen-Projected Cutscene Emotes.

const CutscenePlayerScript = preload("res://src/cutscene/CutscenePlayer.gd")
const PauseMenuScene = preload("res://src/ui/PauseMenu.tscn")

var map_id: String = "oakhaven_pier"
var map_data: Dictionary = {}
var map_size: Vector2 = Vector2(2048, 1152)
var walk_bounds: Rect2 = Rect2(80, 320, 1888, 540)
var _walk_polygons: Array[PackedVector2Array] = []
var _actor_scale: float = 1.14
var _lighting_profile: Dictionary = {}

var _ground_sprite: Sprite2D
var _world_sort: Node2D
var _camera: Camera2D
var _player_node: Node2D
var _player_sprite: Sprite2D
var _player_facing: String = "right"
var _walk_anim_t: float = 0.0
var _player_speed: float = 220.0

var _colliders: Array[Rect2] = []
var _actors: Dictionary = {}       # id -> {root, sprite, facing, dialogue_id, name}
var _bobbing_props: Array[Dictionary] = []
var _exits: Array[Dictionary] = []
var _shimmer_nodes: Array[Dictionary] = []
var _mote_nodes: Array[Dictionary] = []

var _hud_layer: CanvasLayer
var _loc_panel: PanelContainer
var _menu_pill: PanelContainer
var _loc_label: Label
var _sub_label: Label
var _prompt_panel: PanelContainer
var _prompt_lbl: Label
var _emote_panel: PanelContainer
var _emote_lbl: Label
var _emote_actor_id: String = ""
var _cutscene: CanvasLayer
var _pause_menu: Control = null
var _camera_override: bool = false
var _shake_amp: float = 0.0
var _active_interact: Dictionary = {}


func _ready() -> void:
	map_id = SceneRouter.pending_map_id if SceneRouter.pending_map_id != "" else GameState.current_map_id
	_build_layers()
	load_map(map_id, SceneRouter.pending_spawn_id)

	var post_dlg := SceneRouter.pending_post_dialogue
	SceneRouter.pending_post_dialogue = ""
	if post_dlg != "":
		call_deferred("_start_cutscene", post_dlg)
	else:
		var oec: Dictionary = map_data.get("on_enter_cutscene", {})
		if not oec.is_empty():
			var flag_not := str(oec.get("flag_not_set", ""))
			if flag_not == "" or not GameState.has_flag(flag_not):
				call_deferred("_start_cutscene", str(oec.get("dialogue_id", "")))


func _build_layers() -> void:
	_ground_sprite = Sprite2D.new()
	_ground_sprite.name = "GroundCanvas"
	_ground_sprite.centered = false
	_ground_sprite.z_index = -10
	add_child(_ground_sprite)

	_world_sort = Node2D.new()
	_world_sort.name = "WorldSort"
	_world_sort.y_sort_enabled = true
	add_child(_world_sort)

	_camera = Camera2D.new()
	_camera.name = "MainCamera"
	_camera.enabled = true
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 6.5
	add_child(_camera)

	ThemeHelper.add_paper_grain_overlay(self)

	# Minimalist Unobtrusive Overworld HUD (hidden cleanly during cutscenes!)
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "OverworldHUD"
	_hud_layer.layer = 10
	add_child(_hud_layer)

	# Compact top-left parchment location ribbon
	_loc_panel = PanelContainer.new()
	_loc_panel.name = "LocationPlate"
	_loc_panel.position = Vector2(22, 18)
	_loc_panel.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(12, 16))
	_hud_layer.add_child(_loc_panel)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 0)
	_loc_panel.add_child(lvb)
	_loc_label = Label.new()
	_loc_label.name = "LocationTitle"
	ThemeHelper.style_label(_loc_label, 21, ThemeHelper.INK_DARK, "display")
	lvb.add_child(_loc_label)
	_sub_label = Label.new()
	_sub_label.name = "LocationSubtitle"
	ThemeHelper.style_label(_sub_label, 14, ThemeHelper.INK_MUTED, "italic")
	lvb.add_child(_sub_label)

	# Tiny top-right ledger button/hint
	_menu_pill = PanelContainer.new()
	_menu_pill.name = "MenuPill"
	_menu_pill.anchor_left = 1.0
	_menu_pill.anchor_right = 1.0
	_menu_pill.offset_left = -168
	_menu_pill.offset_right = -20
	_menu_pill.offset_top = 18
	_menu_pill.offset_bottom = 58
	_menu_pill.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(8))
	_hud_layer.add_child(_menu_pill)

	var mp_lbl := Label.new()
	mp_lbl.text = "[M] Ledger"
	mp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(mp_lbl, 17, ThemeHelper.CREAM_TEXT, "semibold")
	_menu_pill.add_child(mp_lbl)

	# Contextual-Only Interact Tag (hidden unless Tomas stands right next to an NPC/door!)
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "ContextualPrompt"
	_prompt_panel.visible = false
	_prompt_panel.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(8))
	_hud_layer.add_child(_prompt_panel)

	_prompt_lbl = Label.new()
	_prompt_lbl.name = "ContextualPromptText"
	ThemeHelper.style_label(_prompt_lbl, 17, ThemeHelper.CREAM_TEXT, "semibold")
	_prompt_panel.add_child(_prompt_lbl)

	# Screen-Projected Cutscene Emote Bubble (lives on HUD CanvasLayer so box & glyph NEVER desync!)
	_emote_panel = PanelContainer.new()
	_emote_panel.name = "EmoteBubble"
	_emote_panel.visible = false
	_emote_panel.custom_minimum_size = Vector2(46, 40)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = ThemeHelper.PARCHMENT_BG
	bsb.border_color = ThemeHelper.BORDER_WOOD
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(12)
	bsb.set_content_margin_all(4)
	_emote_panel.add_theme_stylebox_override("panel", bsb)
	_hud_layer.add_child(_emote_panel)

	_emote_lbl = Label.new()
	_emote_lbl.name = "EmoteText"
	_emote_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_emote_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(_emote_lbl, 20, ThemeHelper.TERRACOTTA, "bold")
	_emote_panel.add_child(_emote_lbl)

	# Cutscene Choreographer
	_cutscene = CutscenePlayerScript.new()
	_cutscene.name = "CutscenePlayer"
	_cutscene.cutscene_finished.connect(_on_cutscene_finished)
	add_child(_cutscene)


func load_map(mid: String, spawn_id: String = "default") -> void:
	map_id = mid
	GameState.current_map_id = mid
	map_data = DataRegistry.get_map(mid)
	if map_data.is_empty():
		push_error("OverworldScene: unknown map %s" % mid)
		return

	for ch in _world_sort.get_children():
		ch.queue_free()
	for s in _shimmer_nodes:
		if is_instance_valid(s["node"]):
			(s["node"] as Node).queue_free()
	for m in _mote_nodes:
		if is_instance_valid(m["node"]):
			(m["node"] as Node).queue_free()

	_actors.clear()
	_bobbing_props.clear()
	_colliders.clear()
	_walk_polygons.clear()
	_exits.clear()
	_shimmer_nodes.clear()
	_mote_nodes.clear()
	_emote_panel.visible = false
	_emote_actor_id = ""

	_actor_scale = float(map_data.get("actor_scale", 1.14))
	var msz: Array = map_data.get("map_size", [2048, 1152])
	map_size = Vector2(float(msz[0]), float(msz[1]))
	var wb: Array = map_data.get("walk_bounds", [80, 300, 1968, 860])
	walk_bounds = Rect2(float(wb[0]), float(wb[1]), float(wb[2]) - float(wb[0]), float(wb[3]) - float(wb[1]))

	for poly_raw in map_data.get("walk_polygons", []):
		var pv := PackedVector2Array()
		for pt in poly_raw:
			pv.append(Vector2(float(pt[0]), float(pt[1])))
		if pv.size() >= 3:
			_walk_polygons.append(pv)

	_ground_sprite.texture = ThemeHelper.load_tex(str(map_data.get("ground_texture", "")))
	if _ground_sprite.texture != null:
		var ts := _ground_sprite.texture.get_size()
		if ts.x > 0 and ts.y > 0:
			_ground_sprite.scale = Vector2(map_size.x / ts.x, map_size.y / ts.y)

	_loc_label.text = str(map_data.get("name", mid))
	_sub_label.text = str(map_data.get("subtitle", ""))

	var music_id := str(map_data.get("music", ""))
	if music_id != "":
		AudioManager.play_music(music_id, true)

	for col in map_data.get("colliders", []):
		var r: Array = col.get("rect", [0, 0, 10, 10])
		_colliders.append(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3])))

	# Soft painterly water ripples & radial sunlit motes (ZERO hard rectangles or squares!)
	var amb: Dictionary = map_data.get("ambient", {})
	var rip_tex := ThemeHelper.load_tex("res://assets/ui/water_ripple.png")
	if amb.has("water_y") and rip_tex != null:
		var wy := float(amb["water_y"])
		var ripple_spots := [
			Vector2(280, wy + 75), Vector2(490, wy + 130), Vector2(760, wy + 95),
			Vector2(880, wy + 195), Vector2(1520, wy + 40), Vector2(1690, wy + 125),
			Vector2(1860, wy + 70), Vector2(1590, wy + 225)
		]
		for i in range(ripple_spots.size()):
			var rsp := Sprite2D.new()
			rsp.name = "WaterRipple_%d" % i
			rsp.texture = rip_tex
			rsp.position = ripple_spots[i]
			rsp.scale = Vector2(randf_range(0.65, 1.05), randf_range(0.55, 0.85))
			rsp.modulate = Color(1.0, 0.99, 0.92, 0.28)
			rsp.z_index = -5
			add_child(rsp)
			_shimmer_nodes.append({"node": rsp, "phase": randf_range(0.0, TAU), "base_x": rsp.position.x})

	var mote_tex := ThemeHelper.load_tex("res://assets/ui/soft_mote.png")
	var pkind := str(amb.get("particles", "sunlit_sea_mist"))
	if mote_tex != null:
		for i in range(10):
			var msp := Sprite2D.new()
			msp.name = "AmbientMote_%d" % i
			msp.texture = mote_tex
			msp.position = Vector2(randf_range(120.0, map_size.x - 120.0), randf_range(120.0, map_size.y - 120.0))
			var ms := randf_range(0.35, 0.60)
			msp.scale = Vector2(ms, ms)
			msp.modulate = Color(1.0, 0.68, 0.28, 0.34) if pkind == "hearth_embers" else Color(1.0, 0.96, 0.84, 0.22)
			msp.z_index = 5
			add_child(msp)
			_mote_nodes.append({"node": msp, "vx": randf_range(5.0, 12.0), "vy": randf_range(-8.0, -3.0), "phase": randf_range(0.0, TAU)})

	# Y-Sorted Buildings, Occlusion Masks & Dynamic Bellwater Keep Tier Props!
	_lighting_profile = ThemeHelper.get_scene_lighting_profile(map_id)
	var shadow_tex := ThemeHelper.load_tex("res://assets/ui/shadow_ellipse.png")
	for prop in map_data.get("props", []):
		if not _passes_visibility_rules(prop):
			continue
		var pnode := Node2D.new()
		pnode.name = "Prop_" + str(prop.get("id", "prop"))
		var pos_arr: Array = prop.get("pos", [0, 0])
		pnode.position = Vector2(float(pos_arr[0]), float(pos_arr[1]))
		_world_sort.add_child(pnode)

		var no_shadow := GameState.is_truthy(prop.get("no_shadow", false))
		var is_bob := GameState.is_truthy(prop.get("bob", false))
		var no_cast := no_shadow or is_bob or GameState.is_truthy(prop.get("no_cast_shadow", false))
		if shadow_tex != null and not no_shadow:
			var sh := Sprite2D.new()
			sh.name = "Shadow"
			sh.texture = shadow_tex
			var ss: Array = prop.get("shadow_scale", [1.4, 0.7])
			sh.scale = Vector2(float(ss[0]), float(ss[1]))
			sh.position = Vector2(0, -2)
			sh.z_index = -1
			var smat := CanvasItemMaterial.new()
			smat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
			sh.material = smat
			sh.modulate = Color(1.0, 1.0, 1.0, 0.88)
			pnode.add_child(sh)

		var sp := Sprite2D.new()
		sp.name = "PropSprite"
		sp.texture = ThemeHelper.load_tex(str(prop.get("texture", "")))
		var sc := float(prop.get("scale", 1.0))
		sp.scale = Vector2(sc, sc)
		sp.flip_h = GameState.is_truthy(prop.get("flip_h", false))
		if sp.texture != null:
			var exact_b := GameState.is_truthy(prop.get("exact_bottom", false))
			sp.offset = Vector2(0, -sp.texture.get_height() * 0.5 + (0.0 if exact_b else 8.0))
		if not no_shadow:
			var gmat := ThemeHelper.make_ground_material(_lighting_profile, 1.0)
			if gmat != null:
				sp.material = gmat
		if sp.texture != null and not no_cast:
			var cs := ThemeHelper.make_cast_shadow_sprite(sp, _lighting_profile)
			pnode.add_child(cs)
		pnode.add_child(sp)

		if is_bob:
			_bobbing_props.append({"node": sp, "base_y": sp.position.y, "phase": randf_range(0.0, TAU)})

	# Spawn Player (Tomas) — supports "__saved__" exact coordinate restore from SaveManager!
	var spawns: Dictionary = map_data.get("spawns", {})
	var sp_info: Array = spawns.get(spawn_id, spawns.get("default", [530, 555, "down"]))
	var start_pos := Vector2(float(sp_info[0]), float(sp_info[1]))
	_player_facing = str(sp_info[2]) if sp_info.size() >= 3 else "down"
	if spawn_id == "__saved__" and not _is_blocked(GameState.player_pos):
		start_pos = GameState.player_pos
		_player_facing = GameState.player_facing
	elif spawn_id == "__return__" and SceneRouter.return_pos != Vector2.ZERO and not _is_blocked(SceneRouter.return_pos):
		start_pos = SceneRouter.return_pos
	GameState.player_pos = start_pos
	GameState.player_facing = _player_facing
	_spawn_actor("player", "Tomas", "res://assets/art/sprites/tomas_overworld.png", start_pos, _player_facing, "")
	_player_node = _actors["player"]["root"]
	_player_sprite = _actors["player"]["sprite"]

	# Spawn NPCs (with dynamic Keep Tier & recruitment visibility rules!)
	for npc in map_data.get("npcs", []):
		if not _passes_visibility_rules(npc):
			continue
		var npos: Array = npc.get("pos", [0, 0])
		_spawn_actor(
			str(npc.get("id", "npc")),
			str(npc.get("name", "Townsfolk")),
			str(npc.get("sprite", "")),
			Vector2(float(npos[0]), float(npos[1])),
			str(npc.get("facing", "down")),
			str(npc.get("dialogue_id", "")),
			GameState.safe_int(npc.get("hframes", 3), 3),
			GameState.safe_int(npc.get("vframes", 4), 4),
			GameState.is_truthy(npc.get("no_cast_shadow", false))
		)

	for ex in map_data.get("exits", []):
		var unlocked := _passes_visibility_rules(ex)
		if not unlocked and str(ex.get("locked_text", "")) == "":
			continue
		var ex_copy: Dictionary = ex.duplicate(true)
		ex_copy["_locked"] = not unlocked
		_exits.append(ex_copy)

	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = int(map_size.x)
	_camera.limit_bottom = int(map_size.y)
	_camera.position = _player_node.position
	_camera.reset_smoothing()
	_update_contextual_prompt()


func _spawn_actor(aid: String, display_name: String, sprite_path: String, pos: Vector2, facing: String, dialogue_id: String, hf: int = 3, vf: int = 4, no_cast_shadow: bool = false) -> void:
	var root := Node2D.new()
	root.name = "Actor_" + aid
	root.position = pos
	_world_sort.add_child(root)

	var shadow_tex := ThemeHelper.load_tex("res://assets/ui/shadow_ellipse.png")
	if shadow_tex != null and not no_cast_shadow:
		var sh := Sprite2D.new()
		sh.name = "Shadow"
		sh.texture = shadow_tex
		sh.scale = Vector2(0.58 * _actor_scale, 0.32 * _actor_scale)
		sh.position = Vector2(0, 0)
		sh.z_index = -1
		var smat := CanvasItemMaterial.new()
		smat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		sh.material = smat
		sh.modulate = Color(1.0, 1.0, 1.0, 0.90)
		root.add_child(sh)

	var sp := Sprite2D.new()
	sp.name = "Sprite"
	sp.texture = ThemeHelper.load_tex(sprite_path)
	sp.hframes = hf
	sp.vframes = vf
	sp.scale = Vector2(_actor_scale, _actor_scale) if vf == 4 else Vector2(0.42 * _actor_scale, 0.42 * _actor_scale)
	sp.offset = Vector2(0, -57 if vf == 4 else -117)
	var gmat := ThemeHelper.make_ground_material(_lighting_profile, float(vf))
	if gmat != null:
		sp.material = gmat
	if vf == 4:
		_apply_actor_frame(sp, facing, 1)
	else:
		sp.frame = 0
	if sp.texture != null and not no_cast_shadow:
		var cs := ThemeHelper.make_cast_shadow_sprite(sp, _lighting_profile)
		root.add_child(cs)
	root.add_child(sp)

	_actors[aid] = {
		"id": aid,
		"name": display_name,
		"root": root,
		"sprite": sp,
		"facing": facing,
		"dialogue_id": dialogue_id
	}


func _dir_to_row(facing: String) -> int:
	match facing:
		"down":
			return 0
		"up":
			return 1
		"left":
			return 2
		"right":
			return 3
	return 0


func _apply_actor_frame(sp: Sprite2D, facing: String, col: int) -> void:
	var row := _dir_to_row(facing)
	sp.frame = row * 3 + clampi(col, 0, 2)
	var p := sp.get_parent()
	if p != null:
		var cs := p.get_node_or_null("CastShadow") as Sprite2D
		if cs != null:
			cs.frame = sp.frame
			cs.flip_h = sp.flip_h


func _world_to_screen(world_pos: Vector2) -> Vector2:
	var vp_size := get_viewport_rect().size
	if vp_size.x < 100.0:
		vp_size = Vector2(1280, 720)
	var cp := _camera.global_position
	var half_w := vp_size.x * 0.5
	var half_h := vp_size.y * 0.5
	if _camera.limit_right > _camera.limit_left:
		var max_x := maxf(float(_camera.limit_left) + half_w, float(_camera.limit_right) - half_w)
		cp.x = clampf(cp.x, float(_camera.limit_left) + half_w, max_x)
	if _camera.limit_bottom > _camera.limit_top:
		var max_y := maxf(float(_camera.limit_top) + half_h, float(_camera.limit_bottom) - half_h)
		cp.y = clampf(cp.y, float(_camera.limit_top) + half_h, max_y)
	return (world_pos - cp) + vp_size * 0.5


func _process(delta: float) -> void:
	for b in _bobbing_props:
		b["phase"] = float(b["phase"]) + delta * 1.8
		(b["node"] as Sprite2D).position.y = float(b["base_y"]) + sin(float(b["phase"])) * 3.2

	for sh in _shimmer_nodes:
		sh["phase"] = float(sh["phase"]) + delta * 1.2
		var rsp: Sprite2D = sh["node"]
		rsp.position.x = float(sh["base_x"]) + sin(float(sh["phase"])) * 8.0
		rsp.modulate.a = 0.16 + 0.14 * (0.5 + 0.5 * sin(float(sh["phase"]) * 1.4))

	for m in _mote_nodes:
		var msp: Sprite2D = m["node"]
		msp.position.x += float(m["vx"]) * delta
		msp.position.y += float(m["vy"]) * delta
		if msp.position.x > map_size.x:
			msp.position.x = 20.0
		if msp.position.y < 20.0:
			msp.position.y = map_size.y - 40.0

	if _shake_amp > 0.1:
		_camera.offset = Vector2(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp))
		_shake_amp = maxf(0.0, _shake_amp - delta * 24.0)
	else:
		_camera.offset = Vector2.ZERO

	# Keep HUD chrome cleanly hidden while a cutscene plays OR Pause Ledger is open!
	var in_cutscene: bool = _cutscene.is_running()
	var hud_visible: bool = (not in_cutscene) and (_pause_menu == null)
	_loc_panel.visible = hud_visible
	_menu_pill.visible = hud_visible

	if _emote_panel.visible and _emote_actor_id != "" and _actors.has(_emote_actor_id):
		var ap: Vector2 = (_actors[_emote_actor_id]["root"] as Node2D).global_position
		var scr := _world_to_screen(ap + Vector2(0, -118.0 * _actor_scale))
		_emote_panel.position = scr - Vector2(23, 38)

	if _pause_menu != null or in_cutscene:
		_prompt_panel.visible = false
		return

	_handle_player_movement(delta)
	if not _camera_override and _player_node != null:
		_camera.position = _player_node.position
	_update_contextual_prompt()


func _handle_player_movement(delta: float) -> void:
	var dir := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down")
	)
	if dir.length() > 0.1:
		dir = dir.normalized()
		if absf(dir.x) >= absf(dir.y):
			_player_facing = "right" if dir.x > 0 else "left"
		else:
			_player_facing = "down" if dir.y > 0 else "up"

		var next_pos := _player_node.position + dir * _player_speed * delta
		next_pos.x = clampf(next_pos.x, walk_bounds.position.x, walk_bounds.end.x)
		next_pos.y = clampf(next_pos.y, walk_bounds.position.y, walk_bounds.end.y)

		if not _is_blocked(next_pos):
			_player_node.position = next_pos
		elif not _is_blocked(Vector2(next_pos.x, _player_node.position.y)):
			_player_node.position.x = next_pos.x
		elif not _is_blocked(Vector2(_player_node.position.x, next_pos.y)):
			_player_node.position.y = next_pos.y

		GameState.player_pos = _player_node.position
		GameState.player_facing = _player_facing
		_walk_anim_t += delta * 7.5
		var cycle: Array[int] = [0, 1, 2, 1]
		_apply_actor_frame(_player_sprite, _player_facing, cycle[int(_walk_anim_t) % 4])
	else:
		_apply_actor_frame(_player_sprite, _player_facing, 1)


func _is_blocked(pt: Vector2) -> bool:
	# If polygon walkmesh is defined, player MUST stay inside at least one walkable polygon!
	if not _walk_polygons.is_empty():
		var inside := false
		for poly in _walk_polygons:
			if Geometry2D.is_point_in_polygon(pt, poly):
				inside = true
				break
		if not inside:
			return true
	var footprint := Rect2(pt - Vector2(18, 12), Vector2(36, 20))
	for c in _colliders:
		if c.intersects(footprint):
			return true
	return false


func _update_contextual_prompt() -> void:
	_active_interact = {}
	if _player_node == null or _cutscene.is_running() or _pause_menu != null:
		_prompt_panel.visible = false
		return

	var best_dist := 105.0
	var target_world_pos := Vector2.ZERO

	for aid in _actors.keys():
		if aid == "player":
			continue
		var a: Dictionary = _actors[aid]
		var d := _player_node.position.distance_to((a["root"] as Node2D).position)
		if d < best_dist and str(a.get("dialogue_id", "")) != "":
			best_dist = d
			_active_interact = {"kind": "npc", "id": aid, "label": "[E] Talk — %s" % str(a["name"]), "dialogue_id": str(a["dialogue_id"])}
			target_world_pos = (a["root"] as Node2D).position + Vector2(0, -118.0 * _actor_scale)

	for ex in _exits:
		var ep_arr: Array = ex.get("pos", [0, 0])
		var ep := Vector2(float(ep_arr[0]), float(ep_arr[1]))
		var rad := float(ex.get("radius", 68.0))
		var d := _player_node.position.distance_to(ep)
		if d < rad and d < best_dist:
			best_dist = d
			var elbl := str(ex.get("label", "Interact"))
			if bool(ex.get("_locked", false)):
				_active_interact = {"kind": "locked_exit", "data": ex, "label": "[E] Inspect — %s (Barred)" % elbl}
			else:
				var ex_id := str(ex.get("id", ""))
				if ex_id == "valve_a_trig" and GameState.has_flag("valve_a_open"):
					elbl += " [OPEN]"
				elif ex_id == "valve_b_trig" and GameState.has_flag("valve_b_open"):
					elbl += " [OPEN]"
				elif ex_id == "valve_c_trig" and GameState.has_flag("valve_c_open"):
					elbl += " [OPEN]"
				_active_interact = {"kind": "exit", "data": ex, "label": "[E] %s" % elbl}
			target_world_pos = ep + Vector2(0, -84)

	if _active_interact.is_empty():
		_prompt_panel.visible = false
	else:
		_prompt_lbl.text = str(_active_interact["label"])
		_prompt_panel.visible = true
		var vp_size := get_viewport_rect().size
		if vp_size.x < 100.0:
			vp_size = Vector2(1280, 720)
		var screen_pos := _world_to_screen(target_world_pos)
		_prompt_panel.position = Vector2(
			clampf(screen_pos.x - 100.0, 16.0, vp_size.x - 240.0),
			clampf(screen_pos.y - 24.0, 64.0, vp_size.y - 72.0)
		)


func _unhandled_input(event: InputEvent) -> void:
	if _pause_menu != null or _cutscene.is_running():
		return
	if event.is_action_pressed("pause_menu"):
		_open_pause_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and not _active_interact.is_empty():
		_trigger_interact()
		get_viewport().set_input_as_handled()


func _trigger_interact() -> void:
	AudioManager.play_sfx("ui_confirm")
	if _active_interact["kind"] == "npc":
		_start_cutscene(str(_active_interact["dialogue_id"]))
	elif _active_interact["kind"] == "locked_exit":
		var ex: Dictionary = _active_interact["data"]
		_prompt_panel.visible = false
		_loc_panel.visible = false
		_menu_pill.visible = false
		_cutscene.start_inline_bark("Tomas", str(ex.get("locked_text", "That path is barred for now.")), "tomas_determined", self)
	elif _active_interact["kind"] == "exit":
		var ex: Dictionary = _active_interact["data"]
		if str(ex.get("dialogue_id", "")) != "":
			_start_cutscene(str(ex["dialogue_id"]))
		elif str(ex.get("target_map", "")) != "":
			SceneRouter.go_to_overworld(str(ex["target_map"]), str(ex.get("target_spawn", "default")))


func _open_pause_menu() -> void:
	AudioManager.play_sfx("ui_confirm")
	_menu_pill.visible = false
	_prompt_panel.visible = false
	_pause_menu = PauseMenuScene.instantiate()
	_pause_menu.closed.connect(func():
		_pause_menu = null
		_menu_pill.visible = true
	)
	_hud_layer.add_child(_pause_menu)


func _start_cutscene(scene_id: String) -> void:
	if scene_id == "":
		return
	_prompt_panel.visible = false
	_loc_panel.visible = false
	_menu_pill.visible = false
	_cutscene.start_scene(scene_id, self)


func _passes_visibility_rules(entry: Dictionary) -> bool:
	var hflag := str(entry.get("hide_if_flag", ""))
	if hflag != "" and GameState.has_flag(hflag):
		return false
	var rflag := str(entry.get("require_flag", ""))
	if rflag != "" and not GameState.has_flag(rflag):
		return false
	for raf in entry.get("require_all_flags", []):
		if not GameState.has_flag(str(raf)):
			return false
	var min_tier := GameState.safe_int(entry.get("min_tier", 0), 0)
	if min_tier > 0 and GameState.keep_tier < min_tier:
		return false
	var req_rec := str(entry.get("require_recruited", ""))
	if req_rec != "" and not GameState.is_recruited(req_rec):
		return false
	var hide_rec := str(entry.get("hide_if_recruited", ""))
	if hide_rec != "" and GameState.is_recruited(hide_rec):
		return false
	return true


func _on_cutscene_finished(action: Dictionary) -> void:
	_emote_panel.visible = false
	_emote_actor_id = ""
	if action.is_empty():
		# Refresh dynamic props/NPCs in case a companion was recruited or a sluice valve turned!
		if _player_node != null:
			var cur_p := _player_node.position
			var cur_f := _player_facing
			load_map(map_id, "default")
			move_player_to(cur_p, cur_f)
		return
	var atype := str(action.get("type", ""))
	if atype == "battle":
		SceneRouter.go_to_battle(str(action.get("encounter_id", "")), map_id, _player_node.position)
	elif atype == "duel":
		SceneRouter.go_to_duel(str(action.get("duel_id", "")), map_id)
	elif atype == "warroom":
		SceneRouter.go_to_warroom(str(action.get("war_id", "")))
	elif atype == "ending":
		SceneRouter.go_to_ending()
	elif atype == "map":
		SceneRouter.go_to_overworld(str(action.get("map_id", "oakhaven_pier")), str(action.get("spawn_id", "default")))


# ---------------------------------------------------------------------------
# Cutscene Choreographer Hooks (Real Sprite Acting + Screen-Projected Emotes!)
# ---------------------------------------------------------------------------
func choreo_walk_to(actor_id: String, target: Vector2, speed: float = 180.0) -> void:
	if not _actors.has(actor_id):
		return
	var a: Dictionary = _actors[actor_id]
	var root: Node2D = a["root"]
	var sp: Sprite2D = a["sprite"]
	var delta_v := target - root.position
	if absf(delta_v.x) >= absf(delta_v.y):
		a["facing"] = "right" if delta_v.x >= 0 else "left"
	else:
		a["facing"] = "down" if delta_v.y >= 0 else "up"
	var dur := maxf(0.15, delta_v.length() / maxf(40.0, speed))
	if DisplayServer.get_name() == "headless":
		root.position = target
		_apply_actor_frame(sp, str(a["facing"]), 1)
		return
	var elapsed := 0.0
	var start_p := root.position
	while elapsed < dur:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		var t := clampf(elapsed / dur, 0.0, 1.0)
		root.position = start_p.lerp(target, t)
		var step_cycle: Array[int] = [0, 1, 2, 1]
		var step_col: int = step_cycle[int(elapsed * 8.0) % 4]
		_apply_actor_frame(sp, str(a["facing"]), step_col)
	root.position = target
	_apply_actor_frame(sp, str(a["facing"]), 1)


func choreo_face(actor_id: String, dir: String) -> void:
	if not _actors.has(actor_id):
		return
	var a: Dictionary = _actors[actor_id]
	a["facing"] = dir
	_apply_actor_frame(a["sprite"], dir, 1)


func choreo_emote(actor_id: String, icon_text: String) -> void:
	if not _actors.has(actor_id):
		return
	_emote_actor_id = actor_id
	_emote_lbl.text = icon_text
	var ap: Vector2 = (_actors[actor_id]["root"] as Node2D).global_position
	var scr := _world_to_screen(ap + Vector2(0, -118.0 * _actor_scale))
	_emote_panel.position = scr - Vector2(23, 38)
	_emote_panel.visible = true
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(0.65).timeout
		_emote_panel.visible = false
		_emote_actor_id = ""


func choreo_camera_pan(target: Vector2, duration: float = 0.7) -> void:
	_camera_override = true
	if DisplayServer.get_name() == "headless":
		_camera.position = target
		_camera.reset_smoothing()
		return
	var tw := create_tween()
	tw.tween_property(_camera, "position", target, duration).set_trans(Tween.TRANS_SINE)
	await tw.finished


func choreo_camera_return(duration: float = 0.6) -> void:
	_camera_override = false
	if DisplayServer.get_name() == "headless" or _player_node == null:
		return
	var tw := create_tween()
	tw.tween_property(_camera, "position", _player_node.position, duration).set_trans(Tween.TRANS_SINE)
	await tw.finished


func choreo_shake(intensity: float = 6.0, duration: float = 0.25) -> void:
	_shake_amp = intensity
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(duration).timeout
	_shake_amp = 0.0


func move_player_to(pos: Vector2, facing: String) -> void:
	## Clean live movement helper for gameplay verification captures
	if _player_node == null:
		return
	_player_node.position = pos
	_player_facing = facing
	_apply_actor_frame(_player_sprite, facing, 1)
	_camera.position = pos
	_camera.reset_smoothing()
	_update_contextual_prompt()
