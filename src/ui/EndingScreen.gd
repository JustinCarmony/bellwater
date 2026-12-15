extends Control
## EndingScreen — Two Distinct Earned Endings ("The Free Coast Compact" vs "The Salt Truce")
## with Illustrated Companion Epilogues for the Eighteen of Bellwater.

const EPILOGUES := {
	"tomas": "Refused a seat on the harbor council; still oils the Oakhaven lock gears every morning at low tide.",
	"nadia": "Drafted the Free Coast Charter in plain harbor language — and left her father's wax seal on the dock wall.",
	"bram": "Rebuilt his old tugboat with Pietro's cedar planks and runs the weekly flour tow to Highbridge.",
	"sera": "Opened a seaside dispensary beside Maren's inn, though she still keeps her sling hanging by the door.",
	"maren": "Bakes thirty hearth-loaves every dawn; sailors from all three towns swear by her rosemary crust.",
	"pietro": "Expanded the Bellwater slipway into a cooperative boatyard that answers to no inland baron.",
	"clara": "Carved the tide-chart of the Brine Coast into Bellwater's strategy table for the next generation.",
	"dario": "Forged new brass lock-pins for every canal gate from Oakhaven to the Salt Pans.",
	"ines": "Mapped the flooded shoals of Mire so no winter grain barge ever runs aground again.",
	"matteo": "Repaired the crumbling sea-wall at Oakhaven with quarried limestone and refuses to bill the town.",
	"rosa": "Replanted the olive terraces above Highbridge; her first autumn press fed two harbors.",
	"lukas": "Serves as chief hydraulic keeper of the Twin Sluices, whistling the same brass tune at dusk.",
	"elena": "Trained six young apothecaries in Bellwater's cloister to travel with every coastal convoy.",
	"farid": "Runs the busiest chandlery on Highbridge Pier — still haggles ruthlessly, still slips salt to the poor.",
	"tessa": "Established a relay of coastal lantern runners carrying weather warnings across the entire cape.",
	"goran": "Returned to the deepwater trawlers, bringing fresh mackerel to Bellwater Keep every Friday.",
	"noemi": "Keeps the public harbor ledger in the Bellwater cloister where any captain can check the toll.",
	"henrik": "Resigned his Margrave commission to command the joint harbor watch — at two crowns a hull, no more."
}

var _epilogue_box: HBoxContainer
var _page_lbl: Label
var _page_idx: int = 0
var _discard_bin: Node


func _ready() -> void:
	_discard_bin = Node.new()
	_discard_bin.name = "DiscardBin"
	add_child(_discard_bin)

	AudioManager.play_music("ending_dawn", true)
	var is_true_ending := GameState.recruited_roster.size() >= 14 and GameState.has_flag("duel_nadia_won")

	var bg := TextureRect.new()
	bg.texture = ThemeHelper.load_tex("res://assets/art/backdrops/title_bellwater_keep.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var dim := ColorRect.new()
	dim.color = Color(0.10, 0.08, 0.06, 0.50)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var panel := PanelContainer.new()
	panel.name = "EndingFolio"
	panel.custom_minimum_size = Vector2(960, 560)
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(20, 26))
	cc.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var kicker := Label.new()
	kicker.text = "EPILOGUE  ·  THE BRINE COAST"
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(kicker, 16, ThemeHelper.TERRACOTTA, "display")
	vb.add_child(kicker)

	var title := Label.new()
	title.text = "THE FREE COAST COMPACT" if is_true_ending else "THE SALT TRUCE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(title, 36, ThemeHelper.INK_DARK, "display")
	vb.add_child(title)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if is_true_ending:
		body.text = (
			"At high tide, the bronze bell of Bellwater Keep rang across three open harbors. "
			+ "Standing beside Tomas and %d companions of the coast, Nadia carried the joint harbor charter back to the Margrave's table — not as a petition, but as an equal compact. "
			+ "Captain Henrik stood witness to the fair two-crown toll, and the winter flour barges moved under lanterns before dusk."
		) % GameState.recruited_roster.size()
	else:
		body.text = (
			"The iron chain on the Sluice Citadel was broken before dawn, and the grain barges cleared the channel. "
			+ "Yet with only %d companions gathered beneath the abbey bell, Veren's inland banners still line the upriver ridge. "
			+ "Nadia remains at Highbridge drafting an uneasy winter truce, while Tomas and Bram keep watch from the Bellwater pier."
		) % GameState.recruited_roster.size()
	ThemeHelper.style_label(body, 19, ThemeHelper.INK_DARK, "body")
	vb.add_child(body)

	# Companion Epilogue Cards (3 per page)
	var ep_hdr := Label.new()
	ep_hdr.text = "THE EIGHTEEN OF BELLWATER — WHERE THEY WENT"
	ep_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(ep_hdr, 15, ThemeHelper.AEGEAN_TEAL, "display")
	vb.add_child(ep_hdr)

	_epilogue_box = HBoxContainer.new()
	_epilogue_box.name = "CompanionEpilogues"
	_epilogue_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_epilogue_box.add_theme_constant_override("separation", 12)
	vb.add_child(_epilogue_box)

	var stats := Label.new()
	stats.text = "Companions Gathered: %d / 18    |    Bellwater Keep Tier %d    |    Time: %s" % [
		GameState.recruited_roster.size(), GameState.keep_tier, GameState.format_playtime()
	]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(stats, 16, ThemeHelper.INK_MUTED, "semibold")
	vb.add_child(stats)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vb.add_child(btn_row)

	var btn_prev := Button.new()
	btn_prev.text = "Prev Companions"
	btn_prev.custom_minimum_size = Vector2(168, 40)
	ThemeHelper.style_button(btn_prev, 16, false)
	btn_prev.pressed.connect(func():
		AudioManager.play_sfx("ui_move")
		_page_idx = maxi(0, _page_idx - 1)
		_refresh_epilogues()
	)
	btn_row.add_child(btn_prev)

	_page_lbl = Label.new()
	ThemeHelper.style_label(_page_lbl, 16, ThemeHelper.INK_DARK, "semibold")
	btn_row.add_child(_page_lbl)

	var btn_next := Button.new()
	btn_next.text = "Next Companions"
	btn_next.custom_minimum_size = Vector2(168, 40)
	ThemeHelper.style_button(btn_next, 16, false)
	btn_next.pressed.connect(func():
		AudioManager.play_sfx("ui_move")
		var max_p := maxi(0, int(ceil(float(GameState.recruited_roster.size()) / 3.0)) - 1)
		_page_idx = mini(max_p, _page_idx + 1)
		_refresh_epilogues()
	)
	btn_row.add_child(btn_next)

	var btn := Button.new()
	btn.text = "Return to Title"
	btn.custom_minimum_size = Vector2(200, 42)
	ThemeHelper.style_button(btn, 18, true)
	btn.pressed.connect(func():
		AudioManager.play_sfx("ui_confirm")
		SceneRouter.go_to_title()
	)
	btn_row.add_child(btn)
	_refresh_epilogues()
	btn.grab_focus()


func _refresh_epilogues() -> void:
	ThemeHelper.safe_clear_children(_epilogue_box, _discard_bin)
	var roster := GameState.recruited_roster
	var total_pages := maxi(1, int(ceil(float(roster.size()) / 3.0)))
	_page_idx = clampi(_page_idx, 0, total_pages - 1)
	_page_lbl.text = "Page %d / %d" % [_page_idx + 1, total_pages]

	var start := _page_idx * 3
	for i in range(start, mini(start + 3, roster.size())):
		var cid := roster[i]
		var cdef := DataRegistry.get_character(cid)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", ThemeHelper.make_card_box(false))
		_epilogue_box.add_child(card)

		var chb := HBoxContainer.new()
		chb.add_theme_constant_override("separation", 10)
		card.add_child(chb)

		var p_frame := PanelContainer.new()
		p_frame.custom_minimum_size = Vector2(88, 108)
		p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p_frame.add_theme_stylebox_override("panel", ThemeHelper.make_wood_box(3))
		chb.add_child(p_frame)

		var port := TextureRect.new()
		port.texture = ThemeHelper.load_tex("%s_neutral.png" % str(cdef.get("portrait_prefix", "")))
		port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		port.custom_minimum_size = Vector2(82, 102)
		p_frame.add_child(port)

		var cvb := VBoxContainer.new()
		cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cvb.add_theme_constant_override("separation", 4)
		chb.add_child(cvb)

		var nl := Label.new()
		nl.text = str(cdef.get("name", cid))
		ThemeHelper.style_label(nl, 19, ThemeHelper.INK_DARK, "bold")
		cvb.add_child(nl)

		var rl := Label.new()
		rl.text = str(cdef.get("title", str(cdef.get("role", ""))))
		ThemeHelper.style_label(rl, 14, ThemeHelper.TERRACOTTA, "italic")
		cvb.add_child(rl)

		var el := Label.new()
		el.text = str(EPILOGUES.get(cid, "Returned to the Brine Coast under open harbor bells."))
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ThemeHelper.style_label(el, 15, ThemeHelper.INK_DARK, "body")
		cvb.add_child(el)
