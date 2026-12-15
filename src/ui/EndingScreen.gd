extends Control
## EndingScreen — Two Distinct Earned Endings ("The Free Coast Compact" vs "The Salt Truce")
## with Profession-Accurate Illustrated Companion Epilogues for the Companions of Bellwater.

const EPILOGUES := {
	"tomas": "Refused a seat on the harbor council; still oils the Oakhaven lock gears every morning at low tide.",
	"nadia": "Drafted the Free Coast Charter in plain harbor language — and left her father's wax seal on the dock wall.",
	"bram": "Rebuilt his old tugboat with Pietro's cedar planks and runs the weekly flour tow to Highbridge.",
	"sera": "Opened a seaside dispensary beside Maren's inn, though she still keeps her braided sling hanging by the door.",
	"maren": "Bakes thirty hearth-loaves every dawn; sailors from all three towns swear by her rosemary crust and hot stew.",
	"pietro": "Expanded the Bellwater slipway into a cooperative boatyard that answers to no inland baron.",
	"clara": "Carved the tide-chart of the Brine Coast into Bellwater's oak strategy table for the next generation.",
	"dario": "Forged new brass lock-pins for every canal gate from Oakhaven to the Salt Pans.",
	"ines": "Mapped the flooded shoals of Mire so no winter grain barge ever runs aground in the reeds again.",
	"matteo": "Built a chain of coastal lantern towers from Bellwater to Highbridge, flashing tide warnings through thick fog.",
	"rosa": "Replanted the terraced olive groves above Highbridge; her first autumn press fed two harbors.",
	"lukas": "Serves as chief hydraulic keeper of the Twin Sluices, whistling the same brass tune at every dusk tide.",
	"elena": "Still pulls Bellwater's bronze tide-bell at dawn and dusk, welcoming coastal apprentices into the abbey cloister.",
	"farid": "Runs the busiest chandlery on Highbridge Pier — still haggles ruthlessly, still slips salt to the poor.",
	"tessa": "Trained six young apothecaries in Bellwater's herb terrace to travel with every winter supply convoy.",
	"goran": "Repaired the crumbling limestone sea-wall at Oakhaven with dry-fitted blocks and refused to bill the town.",
	"noemi": "Commands the fastest courier skiff fleet between Oakhaven, Mire, and Highbridge — fog or gale.",
	"henrik": "Resigned his Margrave commission to lead the three-harbor canal watch — at two crowns a hull, no more."
}

const EPILOGUES_JOINT_WATCH := {
	"nadia": "Co-chairs the Joint Watch tribunal at Highbridge, reading every two-crown toll entry aloud before both councils.",
	"henrik": "Trains Veren and Oakhaven lock-wardens side by side under the Joint Watch Clause — two crowns a hull, audited in public.",
	"clara": "Publishes the open tide-and-toll ledger each quarter so no upriver taxman can alter a single line unseen.",
	"farid": "Sits beside the Veren auditors at Highbridge Pier, catching every penny they try to round against coastal fishermen.",
	"bram": "Steers the first wheat-and-salt tow through the audited locks, waving cheerfully at every clerk on the catwalk.",
	"elena": "Keeps the duplicate coastal seal inside Bellwater Abbey so both councils share one unbroken record.",
	"lukas": "Built twin brass tally-wheels at the Citadel sluices that stamp every barge weight in plain sight of the docks.",
	"rosa": "Expanded Highbridge's quay granary under the open ledger, turning the bridge market back into a feast every Friday."
}

var _epilogue_box: HBoxContainer
var _page_lbl: Label
var _btn_prev: Button
var _btn_next: Button
var _page_idx: int = 0
var _discard_bin: Node


func _ready() -> void:
	_discard_bin = Node.new()
	_discard_bin.name = "DiscardBin"
	add_child(_discard_bin)

	AudioManager.play_music("ending_dawn", true)
	var rec_count := GameState.recruited_roster.size()
	var is_true_ending := rec_count >= 14 and GameState.has_flag("duel_nadia_won")
	var others_count := maxi(0, rec_count - (2 if GameState.is_recruited("nadia") else 1))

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

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 96)
	margin.add_theme_constant_override("margin_right", 96)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 56)
	add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "EndingFolio"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", ThemeHelper.make_parchment_box(22, 28))
	margin.add_child(panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 16)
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
	var policy := str(GameState.flags.get("compact_policy", "salt_convoy"))
	var policy_clause := (
		"Under the Salt-for-Wheat Clause, fixed-rate Mire salt and smoked fish sail upriver each autumn while Veren wheat feeds the coast."
		if policy == "salt_convoy"
		else "Under the Joint Watch Clause, two Veren auditors sit beside Bellwater's lock-keepers at every tide, keeping the two-crown ledger open to all."
	)
	if is_true_ending:
		var henrik_clause := (
			"Captain Henrik stood witness to the fair two-crown toll, and the winter flour barges moved under lanterns before dusk."
			if GameState.is_recruited("henrik")
			else "Three harbor elders witnessed the fair two-crown toll, and the winter flour barges moved under lanterns before dusk."
		)
		body.text = (
			"At high tide, the bronze bell of Bellwater Keep rang across three open harbors. "
			+ "Standing beside Tomas and %d other companions of the coast, Nadia carried the joint harbor charter to the Margrave's table — not as a petition, but as an equal compact. "
			+ henrik_clause + "\n\n" + policy_clause
		) % others_count
	else:
		body.text = (
			"The iron chain on the Sluice Citadel broke before dawn, and the grain barges cleared the channel. "
			+ "Yet with only %d of the coast's craftspeople gathered beneath the abbey bell, Veren's inland banners still line the upriver ridge. "
			+ "Nadia and Tomas hold an uneasy winter truce between Highbridge and Oakhaven. " + policy_clause
		) % rec_count
	ThemeHelper.style_label(body, 19, ThemeHelper.INK_DARK, "body")
	vb.add_child(body)

	var ep_hdr := Label.new()
	ep_hdr.text = "THE EIGHTEEN OF BELLWATER — WHERE THEY WENT" if rec_count == 18 else ("COMPANIONS OF BELLWATER (%d / 18) — WHERE THEY WENT" % rec_count)
	ep_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(ep_hdr, 15, ThemeHelper.AEGEAN_TEAL, "display")
	vb.add_child(ep_hdr)

	_epilogue_box = HBoxContainer.new()
	_epilogue_box.name = "CompanionEpilogues"
	_epilogue_box.custom_minimum_size = Vector2(0, 175)
	_epilogue_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_epilogue_box.add_theme_constant_override("separation", 12)
	vb.add_child(_epilogue_box)

	var stats := Label.new()
	stats.text = "Companions Gathered: %d / 18    |    Bellwater Keep Tier %d    |    Time: %s" % [
		rec_count, GameState.keep_tier, GameState.format_playtime()
	]
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeHelper.style_label(stats, 16, ThemeHelper.INK_MUTED, "semibold")
	vb.add_child(stats)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	vb.add_child(btn_row)

	_btn_prev = Button.new()
	_btn_prev.text = "Prev Companions"
	_btn_prev.custom_minimum_size = Vector2(168, 40)
	ThemeHelper.style_button(_btn_prev, 16, false)
	_btn_prev.pressed.connect(func():
		AudioManager.play_sfx("ui_move")
		_page_idx = maxi(0, _page_idx - 1)
		_refresh_epilogues()
	)
	btn_row.add_child(_btn_prev)

	_page_lbl = Label.new()
	ThemeHelper.style_label(_page_lbl, 16, ThemeHelper.INK_DARK, "semibold")
	btn_row.add_child(_page_lbl)

	_btn_next = Button.new()
	_btn_next.text = "Next Companions"
	_btn_next.custom_minimum_size = Vector2(168, 40)
	ThemeHelper.style_button(_btn_next, 16, false)
	_btn_next.pressed.connect(func():
		AudioManager.play_sfx("ui_move")
		var max_p := maxi(0, int(ceil(float(GameState.recruited_roster.size()) / 3.0)) - 1)
		_page_idx = mini(max_p, _page_idx + 1)
		_refresh_epilogues()
	)
	btn_row.add_child(_btn_next)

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
	_btn_prev.disabled = (_page_idx <= 0)
	_btn_next.disabled = (_page_idx >= total_pages - 1)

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
		var policy := str(GameState.flags.get("compact_policy", "salt_convoy"))
		var ep_text := str(EPILOGUES.get(cid, "Returned to the Brine Coast under open harbor bells."))
		if policy == "joint_watch" and EPILOGUES_JOINT_WATCH.has(cid):
			ep_text = str(EPILOGUES_JOINT_WATCH[cid])
		el.text = ep_text
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ThemeHelper.style_label(el, 15, ThemeHelper.INK_DARK, "body")
		cvb.add_child(el)
