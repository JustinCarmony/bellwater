extends Node
## SceneRouter — Clean fade transitions between Title, Overworld, Battle, Duel, and War-Room scenes.

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _transitioning: bool = false

var pending_map_id: String = "oakhaven_pier"
var pending_spawn_id: String = "default"
var pending_encounter_id: String = ""
var pending_duel_id: String = ""
var pending_war_id: String = ""
var pending_post_dialogue: String = ""
var return_map_id: String = "oakhaven_pier"
var return_pos: Vector2 = Vector2(520, 620)


func _ready() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.11, 0.08, 0.06, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade_rect)


func go_to_title() -> void:
	if _transitioning:
		return
	_transition("res://src/ui/TitleScreen.tscn")


func go_to_overworld(map_id: String, spawn_id: String = "default", post_dialogue: String = "") -> void:
	if _transitioning:
		return
	pending_map_id = map_id
	pending_spawn_id = spawn_id
	pending_post_dialogue = post_dialogue
	GameState.current_map_id = map_id
	_transition("res://src/overworld/OverworldScene.tscn")


func go_to_battle(encounter_id: String, ret_map: String, ret_pos: Vector2) -> void:
	if _transitioning:
		return
	pending_encounter_id = encounter_id
	return_map_id = ret_map
	return_pos = ret_pos
	_transition("res://src/battle/BattleScene.tscn")


func go_to_duel(duel_id: String, ret_map: String) -> void:
	if _transitioning:
		return
	pending_duel_id = duel_id
	return_map_id = ret_map
	_transition("res://src/duel/DuelScene.tscn")


func go_to_warroom(war_id: String) -> void:
	if _transitioning:
		return
	pending_war_id = war_id
	_transition("res://src/warroom/WarRoomScene.tscn")


func go_to_ending() -> void:
	if _transitioning:
		return
	_transition("res://src/ui/EndingScreen.tscn")


func _transition(scene_path: String) -> void:
	if _transitioning:
		return
	if DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file(scene_path)
		return
	_transitioning = true
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.28)
	await tw.finished
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	var tw2 := create_tween()
	tw2.tween_property(_fade_rect, "color:a", 0.0, 0.30)
	await tw2.finished
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transitioning = false
