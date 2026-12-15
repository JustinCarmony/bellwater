extends Node
## ThemeHelper — Storybook Parchment, Cedar-Wood & Brass UI Styling (Zero Dark-Mode SaaS!).
## Enforces real Google serif fonts, 9-slice StyleBoxTexture panels, WCAG AA contrast,
## and safe dynamic UI cleanup without same-frame double-press or orphan leaks.

const INK_DARK := Color(0.16, 0.11, 0.08, 1.0)
const INK_MUTED := Color(0.34, 0.25, 0.18, 1.0)
const INK_DISABLED := Color(0.36, 0.30, 0.24, 1.0) # WCAG AA >= 5.0:1 on disabled parchment
const CREAM_TEXT := Color(0.97, 0.94, 0.87, 1.0)
const CREAM_MUTED := Color(0.84, 0.78, 0.67, 1.0)
const BRASS_GOLD := Color(0.76, 0.56, 0.24, 1.0)
const AEGEAN_TEAL := Color(0.15, 0.44, 0.48, 1.0)
const TERRACOTTA := Color(0.68, 0.28, 0.18, 1.0)
const OLIVE_HP := Color(0.28, 0.54, 0.26, 1.0)
const PARCHMENT_BG := Color(0.94, 0.90, 0.81, 1.0)
const PARCHMENT_CARD := Color(0.91, 0.85, 0.74, 1.0)
const CEDAR_BG := Color(0.26, 0.18, 0.12, 0.96)
const BORDER_WOOD := Color(0.45, 0.31, 0.19, 1.0)

var font_display: Font
var font_title: Font
var font_body: Font
var font_body_semibold: Font
var font_body_bold: Font
var font_body_italic: Font

var _tex_cache: Dictionary = {}


func _ready() -> void:
	font_display = _load_font("res://assets/fonts/Cinzel-Variable.ttf")
	font_title = _load_font("res://assets/fonts/CinzelDecorative-Bold.ttf")
	font_body = _load_font("res://assets/fonts/CrimsonText-Regular.ttf")
	font_body_semibold = _load_font("res://assets/fonts/CrimsonText-SemiBold.ttf")
	font_body_bold = _load_font("res://assets/fonts/CrimsonText-Bold.ttf")
	font_body_italic = _load_font("res://assets/fonts/CrimsonText-Italic.ttf")


func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var f := ResourceLoader.load(path) as Font
		if f != null:
			return f
	return ThemeDB.fallback_font


func load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if ResourceLoader.exists(path):
		var t := ResourceLoader.load(path) as Texture2D
		if t != null:
			_tex_cache[path] = t
			return t
	# Fallback direct Image load for freshly generated files before full editor import
	var abs_p := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			var it := ImageTexture.create_from_image(img)
			_tex_cache[path] = it
			return it
	return null


func make_parchment_box(margin: int = 18, content_pad: int = 18) -> StyleBox:
	var tex := load_tex("res://assets/ui/panel_parchment.png")
	if tex != null:
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		sb.texture_margin_left = 28
		sb.texture_margin_right = 28
		sb.texture_margin_top = 24
		sb.texture_margin_bottom = 24
		sb.content_margin_left = maxi(22, content_pad)
		sb.content_margin_right = maxi(22, content_pad)
		sb.content_margin_top = maxi(14, content_pad - 2)
		sb.content_margin_bottom = maxi(14, content_pad - 2)
		return sb
	var flat := StyleBoxFlat.new()
	flat.bg_color = PARCHMENT_BG
	flat.border_color = BORDER_WOOD
	flat.set_border_width_all(3)
	flat.set_corner_radius_all(8)
	flat.set_content_margin_all(margin)
	return flat


func make_wood_box(content_pad: int = 12) -> StyleBox:
	var tex := load_tex("res://assets/ui/panel_wood.png")
	if tex != null:
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		sb.texture_margin_left = 24
		sb.texture_margin_right = 24
		sb.texture_margin_top = 20
		sb.texture_margin_bottom = 20
		sb.content_margin_left = content_pad
		sb.content_margin_right = content_pad
		sb.content_margin_top = content_pad
		sb.content_margin_bottom = content_pad
		return sb
	var flat := StyleBoxFlat.new()
	flat.bg_color = CEDAR_BG
	flat.border_color = BRASS_GOLD
	flat.set_border_width_all(2)
	flat.set_corner_radius_all(6)
	flat.set_content_margin_all(content_pad)
	return flat


func make_card_box(highlight: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.92, 0.83, 0.98) if highlight else PARCHMENT_CARD
	sb.border_color = Color(0.68, 0.44, 0.16, 1.0) if highlight else Color(0.58, 0.44, 0.30, 0.85)
	sb.set_border_width_all(3 if highlight else 2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	return sb


func make_bar_style(fill_col: Color, is_bg: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.24, 0.18, 0.13, 0.90) if is_bg else fill_col
	sb.set_corner_radius_all(3)
	sb.border_color = Color(0.28, 0.19, 0.12, 0.95) if is_bg else Color(0.18, 0.12, 0.08, 0.85)
	sb.set_border_width_all(1)
	return sb


func _make_btn_tex_box(path: String, fallback_bg: Color, fallback_border: Color) -> StyleBox:
	var tex := load_tex(path)
	if tex != null:
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		sb.texture_margin_left = 14
		sb.texture_margin_right = 14
		sb.texture_margin_top = 10
		sb.texture_margin_bottom = 10
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		return sb
	var f := StyleBoxFlat.new()
	f.bg_color = fallback_bg
	f.border_color = fallback_border
	f.set_border_width_all(2)
	f.set_corner_radius_all(6)
	f.set_content_margin_all(10)
	return f


func style_button(btn: Button, font_size: int = 20, use_display: bool = false) -> void:
	btn.add_theme_stylebox_override("normal", _make_btn_tex_box("res://assets/ui/btn_normal.png", PARCHMENT_BG, BORDER_WOOD))
	btn.add_theme_stylebox_override("hover", _make_btn_tex_box("res://assets/ui/btn_hover.png", Color(0.98, 0.94, 0.84), BRASS_GOLD))
	btn.add_theme_stylebox_override("focus", _make_btn_tex_box("res://assets/ui/btn_hover.png", Color(0.98, 0.94, 0.84), BRASS_GOLD))
	btn.add_theme_stylebox_override("pressed", _make_btn_tex_box("res://assets/ui/btn_pressed.png", Color(0.84, 0.77, 0.65), BORDER_WOOD))
	btn.add_theme_stylebox_override("disabled", _make_btn_tex_box("res://assets/ui/btn_disabled.png", Color(0.83, 0.80, 0.74), Color(0.55, 0.50, 0.44)))

	btn.add_theme_color_override("font_color", INK_DARK)
	btn.add_theme_color_override("font_hover_color", Color(0.32, 0.15, 0.05, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(0.32, 0.15, 0.05, 1.0))
	btn.add_theme_color_override("font_pressed_color", INK_DARK)
	btn.add_theme_color_override("font_disabled_color", INK_DISABLED)
	btn.add_theme_font_override("font", font_display if use_display else font_body_semibold)
	# Always set font_size LAST so theme overrides never clobber it
	btn.add_theme_font_size_override("font_size", font_size)


func style_label(lbl: Label, font_size: int = 20, color: Color = INK_DARK, style: String = "body") -> void:
	var f := font_body
	match style:
		"title":
			f = font_title
		"display":
			f = font_display
		"semibold":
			f = font_body_semibold
		"bold":
			f = font_body_bold
		"italic":
			f = font_body_italic
	lbl.add_theme_font_override("font", f)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", font_size)


func _disable_subtree(node: Node) -> void:
	if node is BaseButton:
		var bb := node as BaseButton
		bb.disabled = true
		bb.focus_mode = Control.FOCUS_NONE
		bb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if node is Control:
		(node as Control).hide()
	for ch in node.get_children():
		_disable_subtree(ch)


func safe_clear_children(container: Node, discard_bin: Node = null) -> void:
	## Prevents same-frame double-press re-entrancy AND zero orphan node leaks!
	var children := container.get_children()
	for ch in children:
		_disable_subtree(ch)
		if discard_bin != null and is_instance_valid(discard_bin):
			ch.reparent(discard_bin, false)
		ch.queue_free()


var _ground_shader: Shader = null
var _cast_shadow_shader: Shader = null


func get_scene_lighting_profile(scene_key: String) -> Dictionary:
	## Per-map / per-backdrop lighting, ground bounce, and sun shadow angle matched to the painted art!
	if "inn" in scene_key or "hall" in scene_key:
		return {
			"ambient": Color(1.03, 0.90, 0.76, 1.0),
			"bounce": Color(0.92, 0.74, 0.54, 1.0),
			"bounce_strength": 0.24,
			"ink_lift": 0.17,
			"sun_skew": -0.46,
			"shadow_y": 0.40,
			"shadow_color": Color(0.10, 0.05, 0.02, 0.52)
		}
	if "salt" in scene_key:
		return {
			"ambient": Color(0.97, 0.98, 0.99, 1.0),
			"bounce": Color(0.92, 0.93, 0.90, 1.0),
			"bounce_strength": 0.17,
			"ink_lift": 0.13,
			"sun_skew": -0.48,
			"shadow_y": 0.38,
			"shadow_color": Color(0.10, 0.13, 0.18, 0.46)
		}
	if "citadel" in scene_key or "duel" in scene_key:
		return {
			"ambient": Color(1.04, 0.92, 0.82, 1.0),
			"bounce": Color(0.95, 0.79, 0.64, 1.0),
			"bounce_strength": 0.22,
			"ink_lift": 0.16,
			"sun_skew": 0.58,
			"shadow_y": 0.40,
			"shadow_color": Color(0.13, 0.08, 0.07, 0.52)
		}
	return {
		"ambient": Color(1.01, 0.96, 0.89, 1.0),
		"bounce": Color(0.95, 0.86, 0.72, 1.0),
		"bounce_strength": 0.18,
		"ink_lift": 0.15,
		"sun_skew": 0.54,
		"shadow_y": 0.40,
		"shadow_color": Color(0.12, 0.08, 0.05, 0.50)
	}


func make_ground_material(profile: Dictionary, frame_v_count: float = 4.0) -> ShaderMaterial:
	if _ground_shader == null:
		_ground_shader = load("res://assets/shaders/watercolor_ground_integrate.gdshader") as Shader
	if _ground_shader == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = _ground_shader
	var amb: Color = profile.get("ambient", Color(1.01, 0.96, 0.89, 1.0))
	var bnc: Color = profile.get("bounce", Color(0.95, 0.86, 0.72, 1.0))
	mat.set_shader_parameter("ambient_tint", Vector3(amb.r, amb.g, amb.b))
	mat.set_shader_parameter("ground_bounce_color", Vector3(bnc.r, bnc.g, bnc.b))
	mat.set_shader_parameter("ground_bounce_strength", float(profile.get("bounce_strength", 0.16)))
	mat.set_shader_parameter("ink_lift_strength", float(profile.get("ink_lift", 0.14)))
	mat.set_shader_parameter("frame_v_count", frame_v_count)
	return mat


func make_cast_shadow_sprite(src: Sprite2D, profile: Dictionary) -> Sprite2D:
	## Creates a flattened, sun-skewed silhouette shadow Sprite2D anchored at the exact boot plane!
	var cs := Sprite2D.new()
	cs.name = "CastShadow"
	cs.texture = src.texture
	cs.hframes = src.hframes
	cs.vframes = src.vframes
	cs.frame = src.frame
	cs.flip_h = src.flip_h
	cs.offset = src.offset
	var sy_mult := float(profile.get("shadow_y", 0.38))
	cs.scale = Vector2(src.scale.x, src.scale.y * sy_mult)
	cs.skew = float(profile.get("sun_skew", 0.52))
	cs.position = Vector2(0, 1)
	cs.z_index = -1
	var scol: Color = profile.get("shadow_color", Color(0.12, 0.08, 0.05, 0.44))
	if _cast_shadow_shader == null:
		_cast_shadow_shader = load("res://assets/shaders/cast_shadow.gdshader") as Shader
	if _cast_shadow_shader != null:
		var cmat := ShaderMaterial.new()
		cmat.shader = _cast_shadow_shader
		cmat.set_shader_parameter("shadow_color", scol)
		cmat.set_shader_parameter("frame_v_count", float(maxi(1, src.vframes)))
		cs.material = cmat
	else:
		cs.modulate = Color(scol.r * 0.25, scol.g * 0.22, scol.b * 0.20, scol.a)
	cs.set_meta("is_cast_shadow", true)
	cs.set_meta("shadow_tint", [scol.r, scol.g, scol.b, scol.a])
	return cs


func add_paper_grain_overlay(parent: Node) -> CanvasLayer:
	## Subtle unified cold-press watercolor paper grain over BOTH background and sprites!
	var cl := CanvasLayer.new()
	cl.name = "PaperGrainOverlay"
	cl.layer = 5
	parent.add_child(cl)
	var tr := TextureRect.new()
	tr.name = "PaperGrainTex"
	tr.texture = load_tex("res://assets/ui/watercolor_paper_grain.png")
	tr.stretch_mode = TextureRect.STRETCH_TILE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	tr.material = mat
	tr.modulate = Color(1.0, 1.0, 1.0, 1.0)
	tr.set_meta("is_paper_grain", true)
	cl.add_child(tr)
	return cl
